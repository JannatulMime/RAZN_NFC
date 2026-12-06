//
//  QuickButtonTests.swift
//  RAZN NFCTests
//
//  Button names/icons: renamed Custom buttons (feature 3) and automatic
//  service name + icon after saving a link (feature 2).
//

import XCTest
import UIKit

@testable import RAZN_NFC

final class QuickButtonTests: XCTestCase {

    override func tearDown() {
        ServiceBranding.mode = .iconAndName
        super.tearDown()
    }

    // MARK: - Feature 3: Media / Other

    func testCustomButtonsAreRenamedToMediaAndOther() {
        XCTAssertEqual(NFCIconType.custom.label, "Media")
        XCTAssertEqual(NFCIconType.custom.iconSymbolName, "play.circle")
        XCTAssertEqual(NFCIconType.link.label, "Other")
        XCTAssertEqual(NFCIconType.link.iconSymbolName, "link")
    }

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
        XCTAssertEqual(Set(NFCIconType.displayOrder.map(\.label)).count, 8, "Every button has a distinct name")
    }

    func testDefaultSymbolsExist() {
        for type in NFCIconType.allCases {
            XCTAssertNotNil(UIImage(systemName: type.iconSymbolName), type.iconSymbolName)
        }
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

    func testUnknownLinkKeepsGenericNameAndIcon() {
        let icon = NFCIcon(type: .website, savedLink: "https://razn.it")
        XCTAssertEqual(icon.displayLabel, "Website")
        XCTAssertEqual(icon.displayIcon, .symbol("globe"))
    }

    func testEmptyButtonKeepsGenericNameAndIcon() {
        let icon = NFCIcon(type: .custom, savedLink: nil)
        XCTAssertEqual(icon.displayLabel, "Media")
        XCTAssertEqual(icon.displayIcon, .symbol("play.circle"))

        let blank = NFCIcon(type: .custom, savedLink: "   ")
        XCTAssertEqual(blank.displayLabel, "Media")
    }

    func testIconOnlyModeKeepsCategoryName() {
        ServiceBranding.mode = .iconOnly
        let icon = NFCIcon(type: .social, savedLink: "https://wa.me/393666760704")
        XCTAssertEqual(icon.displayLabel, "Social")
        XCTAssertEqual(icon.displayIcon, .asset("brand_whatsapp"))
    }

    func testPhoneButtonAlwaysKeepsDialerIconAndName() {
        for link in [nil, "https://wa.me/393666760704", "https://t.me/razn", "https://razn.it"] {
            let icon = NFCIcon(type: .chat, savedLink: link)
            XCTAssertEqual(icon.displayLabel, "Phone")
            XCTAssertEqual(icon.displayIcon, .symbol("phone.fill"))
        }
    }

    func testRemovingLinkRestoresDefaults() {
        var icon = NFCIcon(type: .business, savedLink: "https://linkedin.com/in/razn")
        XCTAssertEqual(icon.displayLabel, "LinkedIn")
        icon.savedLink = nil
        XCTAssertEqual(icon.displayLabel, "Business")
        XCTAssertEqual(icon.displayIcon, .symbol("briefcase"))
    }
}
