//
//  MessageInputModelTests.swift
//  RAZN NFCTests
//
//  Smart field: neutral until a digit is typed, then phone → WhatsApp link.
//

import XCTest

@testable import RAZN_NFC

final class MessageInputModelTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.razn.message.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        // Deterministic starting country regardless of the simulator's region.
        defaults.set("IT", forKey: PhoneNumberService.lastCountryDefaultsKey)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func makeSUT(savedLink: String? = nil) -> MessageInputModel {
        MessageInputModel(savedLink: savedLink, defaults: defaults, locale: Locale(identifier: "en_US"))
    }

    // MARK: - Classification

    func testClassify() {
        XCTAssertEqual(MessageInputModel.classify(""), .empty)
        XCTAssertEqual(MessageInputModel.classify("+39 366 676 0704"), .phone)
        XCTAssertEqual(MessageInputModel.classify("366-676-0704"), .phone)
        XCTAssertEqual(MessageInputModel.classify("+"), .phone)
        XCTAssertEqual(MessageInputModel.classify("https://t.me/razn"), .link)
        XCTAssertEqual(MessageInputModel.classify("wa.me/393666760704"), .link)
        XCTAssertEqual(MessageInputModel.classify("sgnl://signal.me/#p/+39366"), .link)
        XCTAssertEqual(MessageInputModel.classify("@razn"), .text)
    }

    // MARK: - Default state

    func testStartsNeutralWithDefaultCountry() {
        let sut = makeSUT()
        XCTAssertEqual(sut.mode, .link, "Neutral field: no country selector until a digit is typed")
        XCTAssertEqual(sut.country?.iso, "IT")
        XCTAssertTrue(sut.isEmpty)
        XCTAssertEqual(sut.phonePlaceholder, "312 345 6789")
    }

    // MARK: - First digit starts the phone flow

    func testFirstDigitTypedInNeutralFieldSwitchesToPhoneMode() {
        let sut = makeSUT()
        sut.updateLinkText("3")
        XCTAssertEqual(sut.mode, .phone)
        XCTAssertEqual(sut.country?.iso, "IT")
        XCTAssertEqual(sut.phoneText, "3")
    }

    func testPlusTypedInNeutralFieldSwitchesToPhoneMode() {
        let sut = makeSUT()
        sut.updateLinkText("+")
        XCTAssertEqual(sut.mode, .phone)
    }

    func testLettersOrURLInNeutralFieldStayInLinkMode() {
        for text in ["h", "@", "instagram.com/razn", "https://t.me/razn"] {
            let sut = makeSUT()
            sut.updateLinkText(text)
            XCTAssertEqual(sut.mode, .link, text)
            XCTAssertEqual(sut.linkText, text)
        }
    }

    func testDeletingAllDigitsReturnsToNeutralField() {
        let sut = makeSUT()
        sut.updateLinkText("3")
        sut.updatePhoneText("")
        XCTAssertEqual(sut.mode, .link)
        XCTAssertTrue(sut.isEmpty)
    }

    func testInternationalNumberTypedFirstPicksCountry() {
        let sut = makeSUT()
        sut.updateLinkText("+")
        sut.updatePhoneText("+44 7911 123456")
        XCTAssertEqual(sut.country?.iso, "GB")
        XCTAssertEqual(sut.outputLink, "https://wa.me/447911123456")
    }

    // MARK: - Phone number → WhatsApp link (the example from the brief)

    func testTypedNumberBecomesWhatsAppLink() {
        let sut = makeSUT()
        sut.updatePhoneText("3666760704")

        XCTAssertEqual(sut.phoneText, "366 676 0704")
        XCTAssertEqual(sut.e164, "+393666760704")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
        XCTAssertTrue(sut.canSave(hasExistingLink: false))
    }

    func testFormatsWhileTyping() {
        let sut = makeSUT()
        var typed = ""
        let expected = ["3", "36", "366", "366 6", "366 67", "366 676", "366 676 0", "366 676 07", "366 676 070", "366 676 0704"]
        for (index, digit) in "3666760704".enumerated() {
            typed = sut.phoneText + String(digit)
            sut.updatePhoneText(typed)
            XCTAssertEqual(sut.phoneText, expected[index])
        }
    }

    func testPastedSpacesAndDashesAreCleaned() {
        let sut = makeSUT()
        sut.paste(" 366-676-0704 ")
        XCTAssertEqual(sut.mode, .phone)
        XCTAssertEqual(sut.e164, "+393666760704")
    }

    func testUserDoesNotNeedToTypeCallingCodeButCan() {
        let sut = makeSUT()
        sut.selectCountry(PhoneNumberService.shared.country(iso: "DE")!)

        sut.paste("+39 366 676 0704")
        XCTAssertEqual(sut.country?.iso, "IT", "International number selects the right country")
        XCTAssertEqual(sut.phoneText, "366 676 0704", "Calling code moves into the selector")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
    }

    func testTypingPlusCodeMovesIntoSelector() {
        let sut = makeSUT()
        sut.selectCountry(PhoneNumberService.shared.country(iso: "DE")!)

        sut.updatePhoneText("+")
        XCTAssertEqual(sut.phoneText, "+")
        sut.updatePhoneText("+3")
        XCTAssertEqual(sut.phoneText, "+3")
        XCTAssertEqual(sut.country?.iso, "DE")
        sut.updatePhoneText("+39")
        XCTAssertEqual(sut.country?.iso, "IT")
        XCTAssertEqual(sut.phoneText, "")
        sut.updatePhoneText("3")
        XCTAssertEqual(sut.phoneText, "3")
    }

    func testAnyNumberCanBeSavedWithoutValidation() {
        let sut = makeSUT()
        sut.updatePhoneText("12345")
        XCTAssertEqual(sut.outputLink, "https://wa.me/3912345")
        XCTAssertTrue(sut.canSave(hasExistingLink: false))
    }

    func testChangingCountryUpdatesNumber() {
        let sut = makeSUT()
        sut.updatePhoneText("7911123456")
        XCTAssertEqual(sut.e164, "+397911123456")

        sut.selectCountry(PhoneNumberService.shared.country(iso: "GB")!)
        XCTAssertEqual(sut.e164, "+447911123456")
        XCTAssertEqual(defaults.string(forKey: PhoneNumberService.lastCountryDefaultsKey), "GB", "Last country is remembered")
    }

    func testNationalPrefixIsRemovedForWhatsApp() {
        let sut = makeSUT()
        sut.selectCountry(PhoneNumberService.shared.country(iso: "GB")!)
        sut.paste("07911 123456")
        XCTAssertEqual(sut.outputLink, "https://wa.me/447911123456")
    }

    func testBackspaceOverFormattingCharacterDeletesADigit() {
        // Caret right after the space in "366 |676": backspace removes the space → also the 6 before it.
        XCTAssertEqual(
            MessageInputModel.applyingEdit(to: "366 676", range: NSRange(location: 3, length: 1), replacement: ""),
            "36676"
        )
        // A normal backspace on a digit only removes that digit.
        let sut = makeSUT()
        sut.updatePhoneText("366676")
        XCTAssertEqual(sut.phoneText, "366 676")
        sut.updatePhoneText(
            MessageInputModel.applyingEdit(to: sut.phoneText, range: NSRange(location: 6, length: 1), replacement: "")
        )
        XCTAssertEqual(sut.phoneText, "366 67")
    }

    /// Regression (feedback 7.0 #1): the field re-sending the number without its spaces
    /// (e.g. when it loses focus on Save) used to look like a backspace and drop the last digit.
    func testResendingSameDigitsWithoutSpacesKeepsAllDigits() {
        let sut = makeSUT()
        sut.paste("3666760704")
        XCTAssertEqual(sut.phoneText, "366 676 0704")
        sut.updatePhoneText("3666760704")
        XCTAssertEqual(sut.phoneText, "366 676 0704")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
    }

    func testTypingTenDigitItalianNumberSavesAllDigits() {
        let sut = makeSUT()
        for digit in "3666760704" {
            let current = sut.mode == .phone ? sut.phoneText : sut.linkText
            let edited = MessageInputModel.applyingEdit(
                to: current,
                range: NSRange(location: (current as NSString).length, length: 0),
                replacement: String(digit)
            )
            if sut.mode == .phone { sut.updatePhoneText(edited) } else { sut.updateLinkText(edited) }
        }
        XCTAssertEqual(sut.phoneText, "366 676 0704")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
    }

    // MARK: - URLs are saved unchanged

    func testPastedURLSwitchesToLinkModeAndIsNotChanged() {
        let links = [
            "https://t.me/razn",
            "https://wa.me/393666760704",
            "https://wa.me/393666760704?text=Ciao",
            "https://signal.me/#p/+393666760704",
            "sgnl://signal.me/#p/+393666760704",
            "tg://resolve?domain=razn",
            "https://www.instagram.com/razn.it",
        ]
        for link in links {
            let sut = makeSUT()
            sut.paste(link)
            XCTAssertEqual(sut.mode, .link, link)
            XCTAssertEqual(sut.linkText, link, link)
            XCTAssertEqual(sut.outputLink, link, link)
        }
    }

    func testURLTypedIntoPhoneFieldSwitchesToLinkMode() {
        let sut = makeSUT()
        sut.updatePhoneText("https://t.me/razn")
        XCTAssertEqual(sut.mode, .link)
        XCTAssertEqual(sut.linkText, "https://t.me/razn")
    }

    func testPhonePastedIntoLinkFieldSwitchesToPhoneMode() {
        let sut = makeSUT()
        sut.paste("https://t.me/razn")
        XCTAssertEqual(sut.mode, .link)
        sut.updateLinkText("")
        sut.updateLinkText("+39 366 676 0704")
        XCTAssertEqual(sut.mode, .phone)
        XCTAssertEqual(sut.e164, "+393666760704")
    }

    func testTypingDigitsInLinkModeStaysInLinkMode() {
        let sut = makeSUT()
        sut.paste("https://t.me/razn")
        sut.updateLinkText("3")
        XCTAssertEqual(sut.mode, .link)
        XCTAssertEqual(sut.linkText, "3")
    }

    // MARK: - Reopening a saved button

    func testReopensGeneratedWhatsAppLinkAsNumber() {
        let sut = makeSUT(savedLink: "https://wa.me/393666760704")
        XCTAssertEqual(sut.mode, .phone)
        XCTAssertEqual(sut.country?.iso, "IT")
        XCTAssertEqual(sut.phoneText, "366 676 0704")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
    }

    func testReopensTelLinkAsNumber() {
        let sut = makeSUT(savedLink: "tel:+393666760704")
        XCTAssertEqual(sut.mode, .phone)
        XCTAssertEqual(sut.country?.iso, "IT")
        XCTAssertEqual(sut.phoneText, "366 676 0704")
        XCTAssertEqual(sut.outputLink, "https://wa.me/393666760704")
    }

    func testReopensOtherLinksUnchanged() {
        let sut = makeSUT(savedLink: "https://t.me/razn")
        XCTAssertEqual(sut.mode, .link)
        XCTAssertEqual(sut.linkText, "https://t.me/razn")
        XCTAssertEqual(sut.outputLink, "https://t.me/razn")
    }

    // MARK: - Clearing

    func testEmptyFieldClearsOnlyAnExistingLink() {
        let sut = makeSUT()
        XCTAssertEqual(sut.outputLink, "")
        XCTAssertFalse(sut.canSave(hasExistingLink: false))
        XCTAssertTrue(sut.canSave(hasExistingLink: true))
    }

    func testClearReturnsToNeutralMode() {
        let sut = makeSUT(savedLink: "https://wa.me/393666760704")
        sut.clear()
        XCTAssertEqual(sut.mode, .link)
        XCTAssertTrue(sut.isEmpty)
        XCTAssertEqual(sut.linkText, "")
    }
}
