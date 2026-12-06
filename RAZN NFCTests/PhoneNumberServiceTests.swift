//
//  PhoneNumberServiceTests.swift
//  RAZN NFCTests
//

import XCTest

@testable import RAZN_NFC

final class PhoneNumberServiceTests: XCTestCase {

    private var service: PhoneNumberService { .shared }
    private let english = Locale(identifier: "en_US")

    private func country(_ iso: String, file: StaticString = #filePath, line: UInt = #line) -> PhoneCountry {
        guard let c = service.country(iso: iso) else {
            XCTFail("Missing country \(iso)", file: file, line: line)
            fatalError()
        }
        return c
    }

    // MARK: - Metadata

    func testMetadataLoadsFromBundle() {
        XCTAssertNotNil(PhoneNumberService.loadFromBundle())
        XCTAssertGreaterThan(service.countries.count, 200)
    }

    func testItalyBasics() {
        let italy = country("IT")
        XCTAssertEqual(italy.dialCode, "39")
        XCTAssertEqual(italy.displayDialCode, "+39")
        XCTAssertEqual(italy.flag, "🇮🇹")
        XCTAssertEqual(italy.name(locale: english), "Italy")
    }

    func testSharedCallingCodeListsMainCountryFirst() {
        XCTAssertEqual(service.countries(forDialCode: "39").first?.iso, "IT")
        XCTAssertEqual(service.countries(forDialCode: "1").first?.iso, "US")
        XCTAssertEqual(service.countries(forDialCode: "44").first?.iso, "GB")
    }

    // MARK: - Search

    func testSearchByName() {
        XCTAssertEqual(service.search("Ita", locale: english).first?.iso, "IT")
        XCTAssertEqual(service.search("ita", locale: english).first?.iso, "IT")
        XCTAssertEqual(service.search("germ", locale: english).first?.iso, "DE")
        XCTAssertEqual(service.search("Kingdom", locale: english).first?.iso, "GB")
    }

    func testSearchByLocalizedName() {
        XCTAssertEqual(service.search("Germania", locale: Locale(identifier: "it_IT")).first?.iso, "DE")
        // English names keep working on a non-English device.
        XCTAssertEqual(service.search("Germany", locale: Locale(identifier: "it_IT")).first?.iso, "DE")
    }

    func testSearchByCallingCode() {
        XCTAssertEqual(service.search("39", locale: english).first?.iso, "IT")
        XCTAssertEqual(service.search("+39", locale: english).first?.iso, "IT")
        XCTAssertTrue(service.search("39", locale: english).contains { $0.iso == "VA" })
        XCTAssertEqual(service.search("1", locale: english).first?.iso, "US")
        XCTAssertEqual(service.search("44", locale: english).first?.iso, "GB")
    }

    func testSearchByISOCode() {
        XCTAssertTrue(service.search("it", locale: english).prefix(3).contains { $0.iso == "IT" })
    }

    func testEmptySearchReturnsAllCountries() {
        XCTAssertEqual(service.search("", locale: english).count, service.countries.count)
    }

    func testSearchWithNoMatch() {
        XCTAssertTrue(service.search("zzzzqq", locale: english).isEmpty)
    }

    // MARK: - Parsing

    func testParseNationalNumberForSelectedCountry() {
        let parsed = service.parse("366 676 0704", defaultCountry: country("IT"))
        XCTAssertEqual(parsed.country.iso, "IT")
        XCTAssertEqual(parsed.nationalNumber, "3666760704")
        XCTAssertEqual(parsed.e164, "+393666760704")
        XCTAssertTrue(service.isValid(parsed))
    }

    func testParseCleansSpacesDashesAndBrackets() {
        XCTAssertEqual(service.parse("366-676-0704", defaultCountry: country("IT")).nationalNumber, "3666760704")
        XCTAssertEqual(service.parse("(366) 676.0704", defaultCountry: country("IT")).nationalNumber, "3666760704")
        XCTAssertEqual(service.parse("366\u{00A0}676\u{00A0}0704", defaultCountry: country("IT")).nationalNumber, "3666760704")
    }

    func testParseInternationalInputSwitchesCountry() {
        let plus = service.parse("+39 366-676-0704", defaultCountry: country("DE"))
        XCTAssertEqual(plus.country.iso, "IT")
        XCTAssertEqual(plus.e164, "+393666760704")

        let doubleZero = service.parse("0039 366 676 0704", defaultCountry: country("US"))
        XCTAssertEqual(doubleZero.country.iso, "IT")
        XCTAssertEqual(doubleZero.e164, "+393666760704")
    }

    func testParseStripsRepeatedCallingCode() {
        let parsed = service.parse("393666760704", defaultCountry: country("IT"))
        XCTAssertEqual(parsed.nationalNumber, "3666760704")
    }

    func testParseKeepsItalianLeadingZero() {
        let parsed = service.parse("06 1234 5678", defaultCountry: country("IT"))
        XCTAssertEqual(parsed.nationalNumber, "0612345678")
        XCTAssertEqual(parsed.e164, "+390612345678")
    }

    func testParseStripsNationalPrefix() {
        let uk = service.parse("07911 123456", defaultCountry: country("GB"))
        XCTAssertEqual(uk.nationalNumber, "7911123456")
        XCTAssertEqual(uk.e164, "+447911123456")

        let ukInternational = service.parse("+44 (0) 7911 123456", defaultCountry: country("IT"))
        XCTAssertEqual(ukInternational.country.iso, "GB")
        XCTAssertEqual(ukInternational.e164, "+447911123456")

        let de = service.parse("01512 3456789", defaultCountry: country("DE"))
        XCTAssertEqual(de.e164, "+4915123456789")
    }

    func testParseInternationalPartialCode() {
        XCTAssertNil(service.parseInternational("+3"))
        XCTAssertEqual(service.parseInternational("+39")?.country.iso, "IT")
        XCTAssertEqual(service.parseInternational("+39")?.nationalNumber, "")
        XCTAssertNil(service.parseInternational("366 676 0704"))
    }

    // MARK: - Validation

    func testValidation() {
        XCTAssertTrue(service.isValid("3666760704", for: country("IT")))
        XCTAssertFalse(service.isValid("12345", for: country("IT")))
        XCTAssertFalse(service.isValid("", for: country("IT")))
        XCTAssertFalse(service.isValid("36667607041234", for: country("IT")))
        XCTAssertTrue(service.isValid("2125550123", for: country("US")))
        XCTAssertFalse(service.isValid("0125550123", for: country("US")))
    }

    // MARK: - Formatting

    func testFormatCompleteNumbers() {
        XCTAssertEqual(service.format("3666760704", for: country("IT")), "366 676 0704")
        XCTAssertEqual(service.format("0612345678", for: country("IT")), "06 1234 5678")
        XCTAssertEqual(service.format("2125550123", for: country("US")), "(212) 555-0123")
        XCTAssertEqual(service.format("7911123456", for: country("GB")), "7911 123456")
        XCTAssertEqual(service.format("612345678", for: country("FR")), "6 12 34 56 78")
    }

    func testFormatAsYouType() {
        let italy = country("IT")
        XCTAssertEqual(service.format("3", for: italy), "3")
        XCTAssertEqual(service.format("366", for: italy), "366")
        XCTAssertEqual(service.format("3666", for: italy), "366 6")
        XCTAssertEqual(service.format("36667", for: italy), "366 67")
        XCTAssertEqual(service.format("3666760", for: italy), "366 676 0")

        let us = country("US")
        XCTAssertEqual(service.format("2125", for: us), "(212) 5")
        XCTAssertEqual(service.format("2125550", for: us), "(212) 555-0")
    }

    func testInternationalFormat() {
        let parsed = ParsedPhoneNumber(country: country("IT"), nationalNumber: "3666760704")
        XCTAssertEqual(service.internationalFormat(parsed), "+39 366 676 0704")
    }

    func testPlaceholderUsesFormattedExample() {
        XCTAssertEqual(service.placeholder(for: country("IT")), "312 345 6789")
    }

    func testGroupSizesAndTemplate() {
        let sizes = PhoneNumberService.groupSizes(#"(\d{3})(\d{3,4})(\d{4})"#)?.map { [$0.min, $0.max] }
        XCTAssertEqual(sizes, [[3, 3], [3, 4], [4, 4]])
        XCTAssertNil(PhoneNumberService.groupSizes(#"(9)(\d{4})"#))

        XCTAssertEqual(PhoneNumberService.applyTemplate("($1) $2-$3", chunks: ["212", "55"], groupCount: 3), "(212) 55")
        XCTAssertEqual(PhoneNumberService.applyTemplate("$1 $2 $3", chunks: ["366"], groupCount: 3), "366")
    }

    // MARK: - WhatsApp

    func testWhatsAppLink() {
        XCTAssertEqual(PhoneNumberService.whatsAppLink(e164: "+393666760704"), "https://wa.me/393666760704")
        let parsed = ParsedPhoneNumber(country: country("IT"), nationalNumber: "3666760704")
        XCTAssertEqual(service.whatsAppLink(for: parsed), "https://wa.me/393666760704")
    }

    func testParseGeneratedWhatsAppLinkOnlyAcceptsOwnFormat() {
        let parsed = service.parseGeneratedWhatsAppLink("https://wa.me/393666760704")
        XCTAssertEqual(parsed?.country.iso, "IT")
        XCTAssertEqual(parsed?.nationalNumber, "3666760704")

        XCTAssertNil(service.parseGeneratedWhatsAppLink("https://wa.me/393666760704?text=hi"))
        XCTAssertNil(service.parseGeneratedWhatsAppLink("https://api.whatsapp.com/send?phone=393666760704"))
        XCTAssertNil(service.parseGeneratedWhatsAppLink("https://wa.me/message/ABC"))
        XCTAssertNil(service.parseGeneratedWhatsAppLink(nil))
    }

    func testTelLinkRoundTrip() {
        XCTAssertEqual(PhoneNumberService.telLink(e164: "+393666760704"), "tel:+393666760704")
        XCTAssertEqual(service.parseGeneratedPhoneLink("tel:+393666760704")?.e164, "+393666760704")
        XCTAssertEqual(service.parseGeneratedPhoneLink("https://wa.me/393666760704")?.e164, "+393666760704", "Legacy links still reopen")
        XCTAssertNil(service.parseGeneratedPhoneLink("tel:3666760704"))
        XCTAssertNil(service.parseGeneratedPhoneLink("https://t.me/razn"))
    }

    // MARK: - Default country

    func testDefaultCountryPrefersLastPickedThenRegion() {
        let suite = "com.razn.phone.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(service.defaultCountry(defaults: defaults, locale: Locale(identifier: "de_DE"))?.iso, "DE")
        XCTAssertEqual(service.defaultCountry(defaults: defaults, locale: Locale(identifier: "en_ZZ"))?.iso, "IT")

        service.rememberCountry(country("ES"), defaults: defaults)
        XCTAssertEqual(service.defaultCountry(defaults: defaults, locale: Locale(identifier: "de_DE"))?.iso, "ES")
    }
}
