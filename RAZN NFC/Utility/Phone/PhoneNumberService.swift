//
//  PhoneNumberService.swift
//  RAZN NFC
//
//  Country list, parsing, formatting and validation for the smart Messages field.
//  Data comes from `PhoneMetadata.json`, generated from Google's libphonenumber
//  metadata (via libphonenumber-js, Apache-2.0) by `scripts/generate-phone-metadata.js`.
//

import Foundation

struct PhoneFormat: Equatable, Decodable {
    /// Regex for the full national number, e.g. `(\d{3})(\d{3})(\d{4})`.
    let pattern: String
    /// Output template, e.g. `$1 $2 $3`.
    let format: String
    /// Leading-digit patterns, least → most specific.
    let leadingDigits: [String]

    private enum CodingKeys: String, CodingKey { case p, f, l }

    init(pattern: String, format: String, leadingDigits: [String] = []) {
        self.pattern = pattern
        self.format = format
        self.leadingDigits = leadingDigits
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pattern = try c.decode(String.self, forKey: .p)
        format = try c.decode(String.self, forKey: .f)
        leadingDigits = try c.decodeIfPresent([String].self, forKey: .l) ?? []
    }
}

struct PhoneCountry: Identifiable, Hashable, Decodable {
    /// ISO 3166-1 alpha-2 code, e.g. "IT".
    let iso: String
    /// International calling code without "+", e.g. "39".
    let dialCode: String
    /// True for the main country of a shared calling code (US for +1, IT for +39).
    let isMainForDialCode: Bool
    let nationalNumberPattern: String
    let possibleLengths: [Int]
    let nationalPrefix: String?
    let nationalPrefixForParsing: String?
    let nationalPrefixTransformRule: String?
    /// For countries sharing a calling code: national numbers starting with these digits belong here.
    let leadingDigits: String?
    /// Example mobile number (national format digits), used as placeholder.
    let exampleNumber: String?
    let formats: [PhoneFormat]

    var id: String { iso }

    /// 🇮🇹 from "IT".
    var flag: String {
        iso.uppercased().unicodeScalars.reduce(into: "") { result, scalar in
            guard let flagScalar = UnicodeScalar(127397 + scalar.value) else { return }
            result.unicodeScalars.append(flagScalar)
        }
    }

    var displayDialCode: String { "+\(dialCode)" }

    func name(locale: Locale = .current) -> String {
        locale.localizedString(forRegionCode: iso)
            ?? Locale(identifier: "en_US").localizedString(forRegionCode: iso)
            ?? iso
    }

    static func == (lhs: PhoneCountry, rhs: PhoneCountry) -> Bool { lhs.iso == rhs.iso }
    func hash(into hasher: inout Hasher) { hasher.combine(iso) }

    private enum CodingKeys: String, CodingKey {
        case iso, code, main, pattern, lengths, np, npp, npt, ld, ex, formats
    }

    init(
        iso: String,
        dialCode: String,
        isMainForDialCode: Bool = true,
        nationalNumberPattern: String,
        possibleLengths: [Int],
        nationalPrefix: String? = nil,
        nationalPrefixForParsing: String? = nil,
        nationalPrefixTransformRule: String? = nil,
        leadingDigits: String? = nil,
        exampleNumber: String? = nil,
        formats: [PhoneFormat] = []
    ) {
        self.iso = iso
        self.dialCode = dialCode
        self.isMainForDialCode = isMainForDialCode
        self.nationalNumberPattern = nationalNumberPattern
        self.possibleLengths = possibleLengths
        self.nationalPrefix = nationalPrefix
        self.nationalPrefixForParsing = nationalPrefixForParsing
        self.nationalPrefixTransformRule = nationalPrefixTransformRule
        self.leadingDigits = leadingDigits
        self.exampleNumber = exampleNumber
        self.formats = formats
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        iso = try c.decode(String.self, forKey: .iso)
        dialCode = try c.decode(String.self, forKey: .code)
        isMainForDialCode = try c.decodeIfPresent(Bool.self, forKey: .main) ?? true
        nationalNumberPattern = try c.decode(String.self, forKey: .pattern)
        possibleLengths = try c.decodeIfPresent([Int].self, forKey: .lengths) ?? []
        nationalPrefix = try c.decodeIfPresent(String.self, forKey: .np)
        nationalPrefixForParsing = try c.decodeIfPresent(String.self, forKey: .npp)
        nationalPrefixTransformRule = try c.decodeIfPresent(String.self, forKey: .npt)
        leadingDigits = try c.decodeIfPresent(String.self, forKey: .ld)
        exampleNumber = try c.decodeIfPresent(String.self, forKey: .ex)
        formats = try c.decodeIfPresent([PhoneFormat].self, forKey: .formats) ?? []
    }
}

/// Result of parsing what the user typed / pasted.
struct ParsedPhoneNumber: Equatable {
    let country: PhoneCountry
    /// National significant number, digits only (no national prefix), e.g. "3666760704".
    let nationalNumber: String

    var e164: String { "+\(country.dialCode)\(nationalNumber)" }
}

final class PhoneNumberService {

    static let shared: PhoneNumberService = PhoneNumberService.loadFromBundle() ?? PhoneNumberService(countries: [])

    static let fallbackCountryISO = "IT"
    static let lastCountryDefaultsKey = "razn.phone.lastCountryISO"
    /// E.164 allows at most 15 digits including the calling code.
    static let maxNationalDigits = 15

    let countries: [PhoneCountry]
    private let countriesByISO: [String: PhoneCountry]
    private let countriesByDialCode: [String: [PhoneCountry]]
    private let regexCache = NSCache<NSString, NSRegularExpression>()

    init(countries: [PhoneCountry]) {
        self.countries = countries
        var byISO: [String: PhoneCountry] = [:]
        var byCode: [String: [PhoneCountry]] = [:]
        for country in countries {
            byISO[country.iso] = country
            byCode[country.dialCode, default: []].append(country)
        }
        for (code, list) in byCode {
            byCode[code] = list.sorted { lhs, rhs in
                if lhs.isMainForDialCode != rhs.isMainForDialCode { return lhs.isMainForDialCode }
                return lhs.iso < rhs.iso
            }
        }
        countriesByISO = byISO
        countriesByDialCode = byCode
    }

    private struct MetadataFile: Decodable {
        let countries: [PhoneCountry]
    }

    private final class BundleToken {}

    static func loadFromBundle() -> PhoneNumberService? {
        let bundles = [Bundle.main, Bundle(for: BundleToken.self)]
        for bundle in bundles {
            guard let url = bundle.url(forResource: "PhoneMetadata", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let file = try? JSONDecoder().decode(MetadataFile.self, from: data)
            else { continue }
            return PhoneNumberService(countries: file.countries)
        }
        return nil
    }

    // MARK: - Lookup

    func country(iso: String) -> PhoneCountry? {
        countriesByISO[iso.uppercased()]
    }

    /// Countries using a calling code, main country first (`"39"` → [IT, VA]).
    func countries(forDialCode code: String) -> [PhoneCountry] {
        countriesByDialCode[code] ?? []
    }

    /// Last country the user picked, else the device region, else Italy.
    func defaultCountry(defaults: UserDefaults = .standard, locale: Locale = .current) -> PhoneCountry? {
        if let saved = defaults.string(forKey: Self.lastCountryDefaultsKey), let c = country(iso: saved) {
            return c
        }
        if let region = Self.regionCode(of: locale), let c = country(iso: region) {
            return c
        }
        return country(iso: Self.fallbackCountryISO) ?? countries.first
    }

    func rememberCountry(_ country: PhoneCountry, defaults: UserDefaults = .standard) {
        defaults.set(country.iso, forKey: Self.lastCountryDefaultsKey)
    }

    static func regionCode(of locale: Locale) -> String? {
        locale.region?.identifier
    }

    // MARK: - Search

    /// Search by country name (localized or English), ISO code, or calling code.
    /// `"Ita"` → Italy, `"39"` / `"+39"` → Italy first.
    func search(_ query: String, locale: Locale = .current) -> [PhoneCountry] {
        let english = Locale(identifier: "en_US")
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let sortedAll = countries.sorted {
            $0.name(locale: locale).compare($1.name(locale: locale), options: [.caseInsensitive, .diacriticInsensitive], locale: locale) == .orderedAscending
        }
        guard !trimmed.isEmpty else { return sortedAll }

        let digitQuery = trimmed.hasPrefix("+") ? String(trimmed.dropFirst()) : trimmed
        let isNumeric = !digitQuery.isEmpty && digitQuery.allSatisfy { $0.isASCII && $0.isNumber }

        func fold(_ s: String) -> String {
            s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        }

        if isNumeric {
            let exact = sortedAll.filter { $0.dialCode == digitQuery }
                .sorted { $0.isMainForDialCode && !$1.isMainForDialCode }
            let prefix = sortedAll.filter { $0.dialCode != digitQuery && $0.dialCode.hasPrefix(digitQuery) }
                .sorted { $0.dialCode.count < $1.dialCode.count }
            return exact + prefix
        }

        let q = fold(trimmed)
        var ranked: [(rank: Int, country: PhoneCountry)] = []
        for country in sortedAll {
            let names = [fold(country.name(locale: locale)), fold(country.name(locale: english))]
            let rank: Int
            if names.contains(where: { $0.hasPrefix(q) }) {
                rank = 0
            } else if country.iso.lowercased() == q {
                rank = 1
            } else if names.contains(where: { name in
                name.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "(" }).contains { $0.hasPrefix(q) }
            }) {
                rank = 2
            } else if names.contains(where: { $0.contains(q) }) {
                rank = 3
            } else {
                continue
            }
            ranked.append((rank: rank, country: country))
        }
        // Stable: rank first, then the alphabetical order from `sortedAll`.
        return ranked.enumerated()
            .sorted { lhs, rhs in
                lhs.element.rank != rhs.element.rank ? lhs.element.rank < rhs.element.rank : lhs.offset < rhs.offset
            }
            .map { $0.element.country }
    }

    // MARK: - Parsing

    static func digits(in input: String) -> String {
        var result = ""
        for scalar in input.unicodeScalars where scalar.value >= 48 && scalar.value <= 57 {
            result.unicodeScalars.append(scalar)
        }
        return result
    }

    /// True when the text only contains characters people use in phone numbers.
    static func isPhoneLike(_ input: String) -> Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let allowed = CharacterSet(charactersIn: "0123456789+-()./ \u{00A0}\u{2011}\u{2012}\u{2013}\u{2014}")
        return trimmed.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    /// International input (`+39 366 676 0704`, `0039 366…`, `+44 (0) 7911…`).
    /// Returns nil when there is no international prefix or the calling code is unknown.
    func parseInternational(_ input: String) -> ParsedPhoneNumber? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var digits = Self.digits(in: trimmed)
        if trimmed.hasPrefix("+") {
            // ok
        } else if digits.hasPrefix("00") {
            digits.removeFirst(2)
        } else {
            return nil
        }
        // Calling codes are prefix-free, 1–3 digits.
        for length in 1...3 where digits.count >= length {
            let code = String(digits.prefix(length))
            let candidates = countries(forDialCode: code)
            guard !candidates.isEmpty else { continue }
            let rest = String(digits.dropFirst(length))
            let country = bestCountry(for: rest, among: candidates)
            let national = resolveNationalNumber(rest, country: country, allowDialCodeStrip: false)
            return ParsedPhoneNumber(country: country, nationalNumber: national)
        }
        return nil
    }

    /// Picks the right country among those sharing a calling code (e.g. +1 → US / CA / …).
    func bestCountry(for nationalNumber: String, among candidates: [PhoneCountry]) -> PhoneCountry {
        guard candidates.count > 1, !nationalNumber.isEmpty else { return candidates[0] }
        for country in candidates where !country.isMainForDialCode {
            if let ld = country.leadingDigits, matchesPrefix(ld, nationalNumber) {
                return country
            }
        }
        if isValid(nationalNumber, for: candidates[0]) { return candidates[0] }
        for country in candidates where isValid(nationalNumber, for: country) {
            return country
        }
        return candidates[0]
    }

    /// Parses any phone input for the selected country. International input switches country.
    func parse(_ input: String, defaultCountry: PhoneCountry) -> ParsedPhoneNumber {
        if let international = parseInternational(input) {
            return international
        }
        let digits = String(Self.digits(in: input).prefix(Self.maxNationalDigits + 3))
        let national = resolveNationalNumber(digits, country: defaultCountry, allowDialCodeStrip: true)
        return ParsedPhoneNumber(country: defaultCountry, nationalNumber: national)
    }

    /// Turns raw digits into the national significant number:
    /// keeps them if already valid, else strips the national prefix (UK `07911…` → `7911…`),
    /// else strips a repeated calling code (`393666760704` with Italy → `3666760704`).
    func resolveNationalNumber(_ digits: String, country: PhoneCountry, allowDialCodeStrip: Bool) -> String {
        if digits.isEmpty || isValid(digits, for: country) { return digits }

        if let stripped = stripNationalPrefix(digits, country: country), isValid(stripped, for: country) {
            return stripped
        }
        if allowDialCodeStrip, digits.hasPrefix(country.dialCode) {
            let rest = String(digits.dropFirst(country.dialCode.count))
            if isValid(rest, for: country) { return rest }
            if let stripped = stripNationalPrefix(rest, country: country), isValid(stripped, for: country) {
                return stripped
            }
        }
        return digits
    }

    /// Applies the country's national-prefix-for-parsing rule (libphonenumber semantics).
    func stripNationalPrefix(_ digits: String, country: PhoneCountry) -> String? {
        guard let prefixPattern = country.nationalPrefixForParsing ?? country.nationalPrefix,
              !prefixPattern.isEmpty,
              let regex = regex(prefixPattern)
        else { return nil }

        let ns = digits as NSString
        guard let match = regex.firstMatch(in: digits, options: [.anchored], range: NSRange(location: 0, length: ns.length)),
              match.range.location == 0, match.range.length > 0
        else { return nil }

        let remainder = ns.substring(from: match.range.location + match.range.length)
        let lastGroup = match.numberOfRanges - 1
        let result: String
        if let transform = country.nationalPrefixTransformRule, !transform.isEmpty,
           lastGroup > 0, match.range(at: lastGroup).location != NSNotFound {
            let replaced = regex.replacementString(for: match, in: digits, offset: 0, template: transform)
            result = replaced + remainder
        } else {
            result = remainder
        }
        return result.isEmpty ? nil : result
    }

    // MARK: - Validation

    func isValid(_ nationalNumber: String, for country: PhoneCountry) -> Bool {
        guard !nationalNumber.isEmpty, nationalNumber.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        if !country.possibleLengths.isEmpty, !country.possibleLengths.contains(nationalNumber.count) {
            return false
        }
        return fullMatch(country.nationalNumberPattern, nationalNumber)
    }

    func isValid(_ parsed: ParsedPhoneNumber) -> Bool {
        isValid(parsed.nationalNumber, for: parsed.country)
    }

    // MARK: - Formatting

    /// National format, as you type. Complete numbers use the country's exact pattern
    /// (`3666760704` 🇮🇹 → `366 676 0704`); partial numbers are grouped progressively.
    func format(_ nationalNumber: String, for country: PhoneCountry) -> String {
        let digits = Self.digits(in: nationalNumber)
        guard !digits.isEmpty else { return "" }

        let candidates = country.formats.filter { leadingDigitsMatch($0, digits) }

        for format in candidates where fullMatch(format.pattern, digits) {
            if let regex = regex("^(?:\(format.pattern))$") {
                let range = NSRange(location: 0, length: (digits as NSString).length)
                return regex.stringByReplacingMatches(in: digits, options: [], range: range, withTemplate: format.format)
            }
        }

        for format in candidates {
            if let partial = partialFormat(digits, format: format) {
                return partial
            }
        }
        return digits
    }

    /// `+39 366 676 0704`
    func internationalFormat(_ parsed: ParsedPhoneNumber) -> String {
        let national = format(parsed.nationalNumber, for: parsed.country)
        return national.isEmpty ? parsed.country.displayDialCode : "\(parsed.country.displayDialCode) \(national)"
    }

    /// Placeholder for the number field, e.g. `312 345 6789` for Italy.
    func placeholder(for country: PhoneCountry) -> String {
        guard let example = country.exampleNumber else { return "Phone number" }
        return format(example, for: country)
    }

    // MARK: - Phone (tel:)

    static let telBase = "tel:"

    /// `+393666760704` → `tel:+393666760704` (opens the dialer when the tag is tapped).
    static func telLink(e164: String) -> String {
        telBase + "+" + digits(in: e164)
    }

    /// Reads back a number this app saved for the Phone button so the sheet can reopen it
    /// as country + number: `tel:+<digits>`, or a legacy `https://wa.me/<digits>` saved by
    /// older versions. Numbers are not validated. Any other link returns nil.
    func parseGeneratedPhoneLink(_ link: String?) -> ParsedPhoneNumber? {
        guard let link = link?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if link.lowercased().hasPrefix(Self.telBase) {
            var rest = String(link.dropFirst(Self.telBase.count))
            guard rest.hasPrefix("+") else { return nil }
            rest.removeFirst()
            guard !rest.isEmpty, rest.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            return parseInternational("+" + rest)
        }
        return parseGeneratedWhatsAppLink(link)
    }

    // MARK: - WhatsApp

    static let whatsAppBase = "https://wa.me/"

    /// `+393666760704` → `https://wa.me/393666760704`
    static func whatsAppLink(e164: String) -> String {
        whatsAppBase + digits(in: e164)
    }

    func whatsAppLink(for parsed: ParsedPhoneNumber) -> String {
        Self.whatsAppLink(e164: parsed.e164)
    }

    /// Reads back a link this app generated (exactly `https://wa.me/<digits>`), so the
    /// Messages sheet can reopen it as country + number. Any other link returns nil and
    /// is shown untouched.
    func parseGeneratedWhatsAppLink(_ link: String?) -> ParsedPhoneNumber? {
        guard let link = link?.trimmingCharacters(in: .whitespacesAndNewlines),
              link.hasPrefix(Self.whatsAppBase)
        else { return nil }
        let rest = String(link.dropFirst(Self.whatsAppBase.count))
        guard !rest.isEmpty, rest.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        guard let parsed = parseInternational("+" + rest), isValid(parsed) else { return nil }
        return parsed
    }

    // MARK: - Regex helpers

    private func regex(_ pattern: String) -> NSRegularExpression? {
        let key = pattern as NSString
        if let cached = regexCache.object(forKey: key) { return cached }
        guard let compiled = try? NSRegularExpression(pattern: pattern) else { return nil }
        regexCache.setObject(compiled, forKey: key)
        return compiled
    }

    func fullMatch(_ pattern: String, _ text: String) -> Bool {
        guard let regex = regex("^(?:\(pattern))$") else { return false }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }

    func matchesPrefix(_ pattern: String, _ text: String) -> Bool {
        guard let regex = regex("^(?:\(pattern))") else { return false }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.firstMatch(in: text, options: [.anchored], range: range) != nil
    }

    /// libphonenumber stores leading-digit patterns from least to most specific; pattern `i`
    /// is meant for numbers with at least `i + 3` digits. Complete numbers use the last one.
    private func leadingDigitsMatch(_ format: PhoneFormat, _ digits: String) -> Bool {
        guard !format.leadingDigits.isEmpty else { return true }
        let index = min(format.leadingDigits.count - 1, max(0, digits.count - 3))
        return matchesPrefix(format.leadingDigits[index], digits)
    }

    /// Groups an incomplete number using a format's group sizes:
    /// `(\d{3})(\d{3})(\d{4})` + `$1 $2 $3` + `36667` → `366 67`.
    private func partialFormat(_ digits: String, format: PhoneFormat) -> String? {
        guard let groups = Self.groupSizes(format.pattern), !groups.isEmpty else { return nil }
        let maxTotal = groups.reduce(0) { $0 + $1.max }
        guard digits.count < maxTotal else { return nil }

        // Fill each group up to its minimum size; the last started group takes the rest.
        var chunks: [String] = []
        var remaining = Substring(digits)
        for (index, group) in groups.enumerated() where !remaining.isEmpty {
            let isLast = index == groups.count - 1
            let take = isLast ? min(group.max, remaining.count) : min(group.min, remaining.count)
            chunks.append(String(remaining.prefix(take)))
            remaining = remaining.dropFirst(take)
        }
        guard remaining.isEmpty else { return nil }

        return Self.applyTemplate(format.format, chunks: chunks, groupCount: groups.count)
    }

    /// Parses `(\d{2})(\d{4,6})(\d)` → [(2,2), (4,6), (1,1)]. Returns nil for anything fancier.
    static func groupSizes(_ pattern: String) -> [(min: Int, max: Int)]? {
        guard let regex = try? NSRegularExpression(pattern: #"\(\\d(?:\{(\d+)(?:,(\d+))?\})?\)"#) else { return nil }
        let ns = pattern as NSString
        let matches = regex.matches(in: pattern, range: NSRange(location: 0, length: ns.length))
        // The whole pattern must be made only of such groups.
        let covered = matches.reduce(0) { $0 + $1.range.length }
        guard !matches.isEmpty, covered == ns.length else { return nil }

        return matches.map { match -> (min: Int, max: Int) in
            let minRange = match.range(at: 1)
            let maxRange = match.range(at: 2)
            let minValue = minRange.location != NSNotFound ? Int(ns.substring(with: minRange)) ?? 1 : 1
            let maxValue = maxRange.location != NSNotFound ? Int(ns.substring(with: maxRange)) ?? minValue : minValue
            return (min: minValue, max: maxValue)
        }
    }

    /// Fills `$1 $2-$3` with the available chunks. A literal is written only when the
    /// group after it has started, so `($1) $2-$3` + ["212","55"] → `(212) 55`.
    static func applyTemplate(_ template: String, chunks: [String], groupCount: Int) -> String {
        var output = ""
        var pendingLiteral = ""
        var index = template.startIndex
        while index < template.endIndex {
            let char = template[index]
            let next = template.index(after: index)
            if char == "$", next < template.endIndex, let n = template[next].wholeNumberValue {
                if n - 1 < chunks.count {
                    output += pendingLiteral + chunks[n - 1]
                    pendingLiteral = ""
                } else {
                    return output
                }
                index = template.index(after: next)
            } else {
                pendingLiteral.append(char)
                index = next
            }
        }
        // Trailing literal only once every group is filled.
        if chunks.count == groupCount { output += pendingLiteral }
        return output
    }
}
