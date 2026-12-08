//
//  NFCViewModelSaveTests.swift
//  RAZN NFCTests
//
//  End-to-end "save" behavior of the quick buttons through the view model.
//

import XCTest

@testable import RAZN_NFC

final class NFCViewModelSaveTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.razn.vm.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.set("IT", forKey: PhoneNumberService.lastCountryDefaultsKey)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func icon(_ vm: NFCViewModel, _ type: NFCIconType) -> NFCIcon {
        vm.icons.first { $0.type == type }!
    }

    func testEverySlotUsesSmartField() {
        let vm = NFCViewModel(defaults: defaults)
        for type in NFCIconType.allCases {
            vm.longPress(icon: icon(vm, type))
            XCTAssertNotNil(vm.messageInput, "\(type)")
            XCTAssertEqual(vm.messageInput?.mode, .link, "Starts neutral")
        }
    }

    func testSavingPhoneNumberStoresWhatsAppLinkAndBrandsSlot() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .social))
        XCTAssertFalse(vm.isSheetSaveEnabled)

        vm.messageInput?.updateLinkText("3")
        vm.messageInput?.updatePhoneText("366 676 0704")
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_social"), "https://wa.me/393666760704")
        let saved = icon(vm, .social)
        XCTAssertEqual(saved.displayLabel, "WhatsApp")
        XCTAssertEqual(saved.displayIcon, .asset("brand_whatsapp"))
    }

    func testShortPhoneNumberIsSavedWithoutValidation() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        vm.messageInput?.updatePhoneText("12")
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()
        XCTAssertNotNil(defaults.string(forKey: "nfc_link_chat"))
    }

    func testSavedTelLinksAreMigratedToWhatsAppOnce() {
        defaults.set("tel:+393666760704", forKey: "nfc_link_chat")
        defaults.set("https://t.me/razn", forKey: "nfc_link_review")
        let vm = NFCViewModel(defaults: defaults)

        XCTAssertEqual(defaults.string(forKey: "nfc_link_chat"), "https://wa.me/393666760704")
        XCTAssertEqual(defaults.string(forKey: "nfc_link_review"), "https://t.me/razn")
        XCTAssertEqual(icon(vm, .chat).displayLabel, "WhatsApp")

        // Later tel: links (the one-time pass is over) are not touched.
        defaults.set("tel:+393666760704", forKey: "nfc_link_pay")
        _ = NFCViewModel(defaults: defaults)
        XCTAssertEqual(defaults.string(forKey: "nfc_link_pay"), "tel:+393666760704")
    }

    func testPastedTelegramLinkIsSavedUnchanged() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        vm.messageInput?.paste("https://t.me/razn")
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_chat"), "https://t.me/razn")
        XCTAssertEqual(icon(vm, .chat).displayLabel, "Telegram")
    }

    func testSavingLinkInRegularButtonBrandsIt() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .social))
        vm.messageInput?.paste("https://www.instagram.com/razn.it")
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_social"), "https://www.instagram.com/razn.it")
        XCTAssertEqual(icon(vm, .social).displayLabel, "Instagram")
    }

    func testClearingLinkEmptiesTheSlot() {
        defaults.set("https://open.spotify.com/artist/1", forKey: "nfc_link_custom")
        let vm = NFCViewModel(defaults: defaults)
        XCTAssertEqual(icon(vm, .custom).displayLabel, "Spotify", "Existing saved links are branded on launch")

        vm.longPress(icon: icon(vm, .custom))
        vm.messageInput?.clear()
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()

        XCTAssertNil(defaults.string(forKey: "nfc_link_custom"))
        XCTAssertEqual(icon(vm, .custom).displayLabel, "")
        XCTAssertFalse(icon(vm, .custom).hasLink)
    }

    func testTapRecallsAppSchemeLinkWithoutBreakingIt() {
        defaults.set("tg://resolve?domain=razn", forKey: "nfc_link_review")
        let vm = NFCViewModel(defaults: defaults)
        vm.tap(icon: icon(vm, .review))
        XCTAssertEqual(vm.mainInputText, "tg://resolve?domain=razn")
        XCTAssertEqual(vm.selectedIconType, .review)
    }
}
