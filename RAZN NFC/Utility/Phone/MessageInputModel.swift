//
//  MessageInputModel.swift
//  RAZN NFC
//
//  State + rules for the smart field inside the Messages button sheet.
//
//  • Phone mode (default): [🇮🇹 +39] [366 676 0704] with a numeric keyboard.
//    The number is cleaned, formatted and validated for the selected country and
//    saved as a WhatsApp link: +393666760704 → https://wa.me/393666760704
//  • Link mode: anything that looks like a URL (WhatsApp, Telegram, Signal, any link)
//    is saved exactly as entered — no country selector, no changes.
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
        if let parsed = service.parseGeneratedWhatsAppLink(trimmed) {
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
            mode = .phone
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

    var isPhoneValid: Bool {
        guard let parsedNumber else { return false }
        return service.isValid(parsedNumber)
    }

    /// `+393666760704` when the number is valid.
    var e164: String? {
        guard isPhoneValid, let parsedNumber else { return nil }
        return parsedNumber.e164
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
            return PhoneNumberService.whatsAppLink(e164: e164)
        case .link:
            return linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// Save is allowed for a valid number / any link, or for clearing an existing saved link.
    func canSave(hasExistingLink: Bool) -> Bool {
        guard let output = outputLink else { return false }
        return output.isEmpty ? hasExistingLink : true
    }

    /// Short status line under the field. Nil = show nothing.
    var statusText: String? {
        switch mode {
        case .link:
            return nil
        case .phone:
            if isEmpty { return nil }
            if let e164 { return "WhatsApp · \(e164)" }
            return "Invalid number"
        }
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
            nationalNumber = ""
            phoneText = ""
            return
        case .phone:
            break
        }

        var newDigits = PhoneNumberService.digits(in: newValue)
        let oldDigits = PhoneNumberService.digits(in: phoneText)
        // Backspace on a formatting character (space, dash, bracket): remove the digit before it,
        // otherwise re-formatting would put the character straight back.
        if newDigits == oldDigits, newValue.count < phoneText.count, !newDigits.isEmpty, !newValue.contains("+") {
            newDigits.removeLast()
        }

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

    /// Called on every edit of the link field. The text is never changed.
    func updateLinkText(_ newValue: String) {
        let kind = Self.classify(newValue)
        if kind == .phone, newValue.count - linkText.count > 1 {
            // A phone number was pasted into the link field → switch to phone mode.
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

    /// Manual switch between number and link entry.
    func toggleMode() {
        switch mode {
        case .phone:
            mode = .link
        case .link:
            mode = .phone
        }
    }

    /// Clear button: empties the field and goes back to the default (phone) mode.
    func clear() {
        linkText = ""
        phoneText = ""
        nationalNumber = ""
        mode = .phone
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
