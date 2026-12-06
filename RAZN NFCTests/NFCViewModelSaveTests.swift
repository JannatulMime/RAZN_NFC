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

    func testMessagesButtonUsesSmartField() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        XCTAssertNotNil(vm.messageInput)

        vm.longPress(icon: icon(vm, .social))
        XCTAssertNil(vm.messageInput, "Other buttons keep the plain link field")
    }

    func testSavingPhoneNumberStoresTelLinkAndKeepsPhoneButton() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        XCTAssertFalse(vm.isSheetSaveEnabled)

        vm.messageInput?.updatePhoneText("366 676 0704")
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_chat"), "tel:+393666760704")
        let saved = icon(vm, .chat)
        XCTAssertEqual(saved.displayLabel, "Phone", "Phone button never re-brands")
        XCTAssertEqual(saved.displayIcon, .symbol("phone.fill"))
    }

    func testShortPhoneNumberIsSavedWithoutValidation() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        vm.messageInput?.updatePhoneText("12")
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()
        XCTAssertNotNil(defaults.string(forKey: "nfc_link_chat"))
    }

    func testPastedTelegramLinkInMessagesIsSavedUnchanged() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .chat))
        vm.messageInput?.paste("https://t.me/razn")
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_chat"), "https://t.me/razn")
        XCTAssertEqual(icon(vm, .chat).displayLabel, "Phone")
    }

    func testSavingLinkInRegularButtonBrandsIt() {
        let vm = NFCViewModel(defaults: defaults)
        vm.longPress(icon: icon(vm, .social))
        vm.sheetInputText = "https://www.instagram.com/razn.it"
        vm.saveLink()

        XCTAssertEqual(defaults.string(forKey: "nfc_link_social"), "https://www.instagram.com/razn.it")
        XCTAssertEqual(icon(vm, .social).displayLabel, "Instagram")
    }

    func testClearingLinkRestoresGenericButton() {
        defaults.set("https://open.spotify.com/artist/1", forKey: "nfc_link_custom")
        let vm = NFCViewModel(defaults: defaults)
        XCTAssertEqual(icon(vm, .custom).displayLabel, "Spotify", "Existing saved links are branded on launch")

        vm.longPress(icon: icon(vm, .custom))
        vm.sheetInputText = ""
        XCTAssertTrue(vm.isSheetSaveEnabled)
        vm.saveLink()

        XCTAssertNil(defaults.string(forKey: "nfc_link_custom"))
        XCTAssertEqual(icon(vm, .custom).displayLabel, "Media")
    }

    func testTapRecallsAppSchemeLinkWithoutBreakingIt() {
        defaults.set("tg://resolve?domain=razn", forKey: "nfc_link_review")
        let vm = NFCViewModel(defaults: defaults)
        vm.tap(icon: icon(vm, .review))
        XCTAssertEqual(vm.mainInputText, "tg://resolve?domain=razn")
        XCTAssertEqual(vm.selectedIconType, .review)
    }
}
