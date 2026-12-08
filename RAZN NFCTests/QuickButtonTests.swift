//
//  QuickButtonTests.swift
//  RAZN NFCTests
//
//  Neutral "+" slots and automatic service name + icon after saving a link.
//

import XCTest
import UIKit

@testable import RAZN_NFC

final class QuickButtonTests: XCTestCase {

    override func tearDown() {
        ServiceBranding.mode = .iconAndName
        super.tearDown()
    }

    // MARK: - Neutral slots

    /// Storage keys must not change, otherwise users lose links saved in the old "Custom" buttons.
    func testStorageKeysAreUnchanged() {
        XCTAssertEqual(NFCIconType.custom.rawValue, "custom")
        XCTAssertEqual(NFCIconType.link.rawValue, "link")
        XCTAssertEqual(NFCViewModel.storageKey(for: .custom), "nfc_link_custom")
        XCTAssertEqual(NFCViewModel.storageKey(for: .link), "nfc_link_link")
        XCTAssertEqual(NFCViewModel.storageKey(for: .chat), "nfc_link_chat")
    }

    func testGridKeepsEightButtonsInOrder() {
        XCTAssertEqual(NFCIconType.displayOrder, [.social, .chat, .business, .review, .custom, .pay, .website, .link])
    }

    // MARK: - Feature 2: automatic name + icon

    func testRecognizedLinkChangesNameAndIcon() {
        let icon = NFCIcon(type: .social, savedLink: "https://www.instagram.com/razn.it")
        XCTAssertEqual(icon.displayLabel, "Instagram")
        XCTAssertEqual(icon.displayIcon, .asset("brand_instagram"))
    }

    func testAnyButtonAcceptsAnyService() {
        // Names are a guide, not a restriction: Spotify saved in "Pay" still shows Spotify.
        let icon = NFCIcon(type: .pay, savedLink: "https://open.spotify.com/artist/1")
        XCTAssertEqual(icon.displayLabel, "Spotify")
        XCTAssertEqual(icon.displayIcon, .asset("brand_spotify"))
    }

    func testUnknownLinkShowsLinkIconAndDomain() {
        let icon = NFCIcon(type: .website, savedLink: "https://www.razn.it/menu")
        XCTAssertEqual(icon.displayLabel, "razn.it")
        XCTAssertEqual(icon.displayIcon, .symbol("link"))
    }

    func testEmptySlotShowsOnlyPlus() {
        for type in NFCIconType.allCases {
            let icon = NFCIcon(type: type, savedLink: nil)
            XCTAssertFalse(icon.hasLink)
            XCTAssertEqual(icon.displayLabel, "")
            XCTAssertEqual(icon.displayIcon, .symbol("plus"))
        }
        let blank = NFCIcon(type: .custom, savedLink: "   ")
        XCTAssertEqual(blank.displayIcon, .symbol("plus"))
    }

    func testIconOnlyModeHidesName() {
        ServiceBranding.mode = .iconOnly
        let icon = NFCIcon(type: .social, savedLink: "https://wa.me/393666760704")
        XCTAssertEqual(icon.displayLabel, "")
        XCTAssertEqual(icon.displayIcon, .asset("brand_whatsapp"))
    }

    func testWhatsAppLinkInAnySlotBrandsAsWhatsApp() {
        for type in NFCIconType.allCases {
            let icon = NFCIcon(type: type, savedLink: "https://wa.me/393666760704")
            XCTAssertEqual(icon.displayLabel, "WhatsApp")
            XCTAssertEqual(icon.displayIcon, .asset("brand_whatsapp"))
        }
    }

    func testRemovingLinkRestoresEmptySlot() {
        var icon = NFCIcon(type: .business, savedLink: "https://linkedin.com/in/razn")
        XCTAssertEqual(icon.displayLabel, "LinkedIn")
        icon.savedLink = nil
        XCTAssertEqual(icon.displayLabel, "")
        XCTAssertEqual(icon.displayIcon, .symbol("plus"))
    }
}
