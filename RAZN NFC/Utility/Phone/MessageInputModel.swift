//
//  MessageInputModel.swift
//  RAZN NFC
//
//  State + rules for the smart field inside the Messages button sheet.
//
//  • Link mode (default, neutral): a plain field with no country selector. Anything that
//    looks like a URL (Instagram, Telegram, any link) is saved exactly as entered.
//  • Phone mode: starts as soon as the first digit (or "+") is typed. Shows
//    [🇮🇹 +39] [366 676 0704] with a numeric keyboard. The number is cleaned and
//    formatted for the selected country (no validity check) and saved as the direct
//    WhatsApp chat link: +393666760704 → https://wa.me/393666760704
//

import Foundation
import Combine

final class MessageInputModel: ObservableObject {

    enum Mode: Equatable {
        case phone
        case link
    }

    /// What kind of text the user typed or pasted.
    enum InputKind: Equatable {
        case empty
        case phone
        case link
        /// Letters but not a URL (e.g. "@razn"). Saved as-is in link mode.
        case text
    }

    @Published private(set) var mode: Mode = .phone
    @Published private(set) var country: PhoneCountry? = nil
    /// Formatted national number shown in phone mode, e.g. "366 676 0704".
    @Published private(set) var phoneText: String = ""
    /// Raw text shown in link mode, never modified.
    @Published private(set) var linkText: String = ""

    let service: PhoneNumberService
    private let defaults: UserDefaults
    /// National significant number (digits only) for the current phone text.
    private(set) var nationalNumber: String = ""

    init(
        savedLink: String?,
        service: PhoneNumberService = .shared,
        defaults: UserDefaults = .standard,
        locale: Locale = .current
    ) {
        self.service = service
        self.defaults = defaults

        let trimmed = savedLink?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let parsed = service.parseGeneratedPhoneLink(trimmed) {
            // A number this app saved before → reopen as country + number.
            mode = .phone
            country = parsed.country
            nationalNumber = parsed.nationalNumber
            phoneText = service.format(parsed.nationalNumber, for: parsed.country)
        } else if !trimmed.isEmpty {
            // Any other saved link is shown untouched.
            mode = .link
            country = service.defaultCountry(defaults: defaults, locale: locale)
            linkText = trimmed
        } else {
            // Empty slot: neutral field, the country is only used once a number is typed.
            mode = .link
            country = service.defaultCountry(defaults: defaults, locale: locale)
        }
    }

    // MARK: - Classification

    static func classify(_ text: String) -> InputKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .empty }
        if LinkNormalizer.looksLikeURL(trimmed) { return .link }
        if PhoneNumberService.isPhoneLike(trimmed), !PhoneNumberService.digits(in: trimmed).isEmpty { return .phone }
        if trimmed == "+" { return .phone }
        return .text
    }

    // MARK: - Derived values

    var parsedNumber: ParsedPhoneNumber? {
        guard let country, !nationalNumber.isEmpty else { return nil }
        return ParsedPhoneNumber(country: country, nationalNumber: nationalNumber)
    }

    /// `+393666760704` for any entered number. Numbers are not validated.
    var e164: String? {
        parsedNumber?.e164
    }

    /// True when nothing has been entered in the active mode.
    var isEmpty: Bool {
        switch mode {
        case .phone: return PhoneNumberService.digits(in: phoneText).isEmpty && !phoneText.contains("+")
        case .link: return linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// The value to store for the button, or nil when it can't be saved yet.
    /// Empty string means "clear the saved link".
    var outputLink: String? {
        switch mode {
        case .phone:
            if isEmpty { return "" }
            guard let e164 else { return nil }
            // The number is only used to build the link that opens the WhatsApp chat.
            return PhoneNumberService.whatsAppLink(e164: e164)
        case .link:
            return linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// Save is allowed for any number / any link, or for clearing an existing saved link.
    func canSave(hasExistingLink: Bool) -> Bool {
        guard let output = outputLink else { return false }
        return output.isEmpty ? hasExistingLink : true
    }

    var phonePlaceholder: String {
        guard let country else { return "Phone number" }
        return service.placeholder(for: country)
    }

    // MARK: - Input handling

    /// Called on every edit of the phone field.
    func updatePhoneText(_ newValue: String) {
        let kind = Self.classify(newValue)
        switch kind {
        case .link, .text:
            // A link (or text) arrived in the number field, e.g. via paste or autofill.
            switchToLink(with: newValue)
            return
        case .empty:
            // Everything was deleted: back to the neutral field.
            nationalNumber = ""
            phoneText = ""
            mode = .link
            linkText = ""
            return
        case .phone:
            mode = .phone
        }

        // Only the digits matter here. Backspace over a space/dash is handled by the text field
        // (`applyingEdit`), which knows exactly which character was deleted. Guessing it from the
        // text length here dropped the last digit whenever the field re-sent the same number
        // without its spaces (e.g. on Save: "3666760704" → "366676070").
        let newDigits = PhoneNumberService.digits(in: newValue)

        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("+") || newDigits.hasPrefix("00") {
            // International input: "+39…" / "0039…" picks the country and moves the code into the selector.
            if let parsed = service.parseInternational(trimmed) {
                setCountry(parsed.country, remember: true)
                applyNational(parsed.nationalNumber)
            } else {
                // Still typing the calling code ("+3") – keep it visible.
                nationalNumber = ""
                phoneText = "+" + newDigits
            }
            return
        }

        guard let country else {
            nationalNumber = newDigits
            phoneText = newDigits
            return
        }
        let limited = String(newDigits.prefix(PhoneNumberService.maxNationalDigits + country.dialCode.count))
        let national = service.resolveNationalNumber(limited, country: country, allowDialCodeStrip: true)
        applyNational(String(national.prefix(PhoneNumberService.maxNationalDigits)))
    }

    /// Applies one keyboard edit (`range` replaced by `replacement`) to the formatted phone text.
    /// Deleting only formatting characters (`366 |676` + backspace) also deletes the digit before
    /// them, otherwise re-formatting would put the space straight back.
    static func applyingEdit(to text: String, range: NSRange, replacement: String) -> String {
        let ns = text as NSString
        let safeLocation = min(max(0, range.location), ns.length)
        var safeRange = NSRange(location: safeLocation, length: min(max(0, range.length), ns.length - safeLocation))

        if replacement.isEmpty, safeRange.length > 0 {
            let removed = ns.substring(with: safeRange)
            if PhoneNumberService.digits(in: removed).isEmpty {
                // Walk back to the previous digit and delete it too.
                var index = safeRange.location - 1
                while index >= 0 {
                    let scalar = ns.character(at: index)
                    if scalar >= 48 && scalar <= 57 { break }
                    index -= 1
                }
                if index >= 0 {
                    safeRange = NSRange(location: index, length: safeRange.location + safeRange.length - index)
                }
            }
        }
        return ns.replacingCharacters(in: safeRange, with: replacement)
    }

    /// Called on every edit of the link field. The text is never changed.
    func updateLinkText(_ newValue: String) {
        let kind = Self.classify(newValue)
        let startingFresh = linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if kind == .phone, startingFresh || newValue.count - linkText.count > 1 {
            // First digit typed (or a number pasted) into the neutral field → phone mode.
            mode = .phone
            linkText = ""
            updatePhoneText(newValue)
            return
        }
        linkText = newValue
    }

    /// Paste button: decides the mode from the clipboard content.
    func paste(_ clipboard: String) {
        let kind = Self.classify(clipboard)
        switch kind {
        case .empty:
            return
        case .link, .text:
            switchToLink(with: clipboard.trimmingCharacters(in: .whitespacesAndNewlines))
        case .phone:
            mode = .phone
            linkText = ""
            phoneText = ""
            nationalNumber = ""
            updatePhoneText(clipboard)
        }
    }

    func selectCountry(_ newCountry: PhoneCountry) {
        setCountry(newCountry, remember: true)
        // Re-interpret the digits for the new country.
        let digits = PhoneNumberService.digits(in: phoneText)
        let national = service.resolveNationalNumber(digits, country: newCountry, allowDialCodeStrip: true)
        applyNational(national)
    }

    /// Clear button: empties the field and goes back to the neutral (link) mode.
    func clear() {
        linkText = ""
        phoneText = ""
        nationalNumber = ""
        mode = .link
    }

    // MARK: - Private

    private func switchToLink(with text: String) {
        mode = .link
        linkText = text
        phoneText = ""
        nationalNumber = ""
    }

    private func applyNational(_ national: String) {
        nationalNumber = national
        if let country {
            phoneText = service.format(national, for: country)
        } else {
            phoneText = national
        }
    }

    private func setCountry(_ newCountry: PhoneCountry, remember: Bool) {
        country = newCountry
        if remember {
            service.rememberCountry(newCountry, defaults: defaults)
        }
    }
}
