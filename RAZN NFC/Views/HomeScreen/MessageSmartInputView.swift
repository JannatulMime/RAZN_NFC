//
//  MessageSmartInputView.swift
//  RAZN NFC
//
//  Smart field used by every slot:
//    link mode  → [🔗 | Paste your link             | ✕ | 📋 Paste]   (neutral, default)
//    phone mode → [🇮🇹 +39 ▾ | 366 676 0704 | ✕ | 📋]   (numeric keyboard)
//  Link mode is the default; phone mode starts on the first digit typed or pasted.
//

import SwiftUI
import UIKit

struct MessageSmartInputView: View {
    @ObservedObject var model: MessageInputModel
    @State private var showCountryPicker = false
    @FocusState private var focusedField: Field?
    /// The phone field is a UIKit field, so its focus is tracked separately.
    @State private var phoneFocused = false

    private enum Field: Hashable {
        case link
    }

    private let placeholderColor = Color(red: 0.62, green: 0.66, blue: 0.72)

    var body: some View {
        HStack(spacing: 10) {
            leading

            fieldView
                .frame(maxWidth: .infinity, alignment: .leading)

            if !model.isEmpty {
                Button(action: {
                    InteractionFeedback.tap()
                    model.clear()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 16, height: 16)
                        .background(Color.black.opacity(0.95))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear")
            }

            Rectangle()
                .fill(Color.black.opacity(0.12))
                .frame(width: 1, height: 22)

            pasteButton
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.18), value: model.mode)
        .sheet(isPresented: $showCountryPicker) {
            CountryPickerView(service: model.service, selected: model.country) { country in
                model.selectCountry(country)
                phoneFocused = true
            }
        }
        .onChange(of: model.mode) { newMode in
            // Different keyboards (numeric vs URL) need a re-focus to apply.
            if newMode == .phone {
                phoneFocused = true
            } else {
                phoneFocused = false
                focusedField = .link
            }
        }
    }

    // MARK: - Pieces

    @ViewBuilder
    private var leading: some View {
        switch model.mode {
        case .phone:
            Button(action: {
                InteractionFeedback.tap()
                showCountryPicker = true
            }) {
                HStack(spacing: 4) {
                    Text(model.country?.flag ?? "🌐")
                        .font(.system(size: 20))
                    Text(model.country?.displayDialCode ?? "+")
                        .font(.custom(Constants.Fonts.interRegular, size: 16))
                        .foregroundColor(Color.black.opacity(0.85))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(placeholderColor)
                }
                .fixedSize()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Country: \(model.country?.name() ?? "none"), \(model.country?.displayDialCode ?? "")")

            Rectangle()
                .fill(Color.black.opacity(0.12))
                .frame(width: 1, height: 22)
        case .link:
            Image(systemName: "link")
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(placeholderColor)
        }
    }

    @ViewBuilder
    private var fieldView: some View {
        switch model.mode {
        case .phone:
            // UIKit field: it sees each edit (range + text), so the formatted number and the
            // saved number can never drift apart (that drift cost Italian numbers their last digit).
            PhoneNumberTextField(
                model: model,
                placeholder: model.phonePlaceholder,
                placeholderColor: UIColor(placeholderColor),
                isFocused: $phoneFocused
            )
            .frame(height: 22)
            .accessibilityLabel("Phone number")
        case .link:
            TextField(
                "",
                text: Binding(
                    get: { model.linkText },
                    set: { model.updateLinkText($0) }
                ),
                prompt: Text("Link or phone number")
                    .foregroundColor(placeholderColor)
                    .font(.custom(Constants.Fonts.interRegular, size: 13))
            )
            .keyboardType(.default)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .foregroundColor(Color.black.opacity(0.85))
            .font(.custom(Constants.Fonts.interRegular, size: 16))
            .focused($focusedField, equals: .link)
            .accessibilityLabel("Link")
        }
    }

    private var pasteButton: some View {
        Button(action: {
            InteractionFeedback.tap()
            model.paste(UIPasteboard.general.string ?? "")
        }) {
            HStack(spacing: 6) {
                Image(systemName: "doc.on.clipboard")
                if model.mode == .link {
                    Text("Paste")
                }
            }
            .font(.custom(Constants.Fonts.interRegular, size: 12))
            .foregroundColor(Color.brandBlue)
            .padding(.horizontal, model.mode == .link ? 12 : 9)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(red: 0.93, green: 0.95, blue: 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Paste")
    }
}

// MARK: - Phone text field

/// Number field backed by `UITextField`. Every keystroke or paste goes through
/// `MessageInputModel.applyingEdit` + `updatePhoneText`, and the field always shows exactly
/// `model.phoneText`, so what the user sees is what gets saved.
private struct PhoneNumberTextField: UIViewRepresentable {
    @ObservedObject var model: MessageInputModel
    let placeholder: String
    let placeholderColor: UIColor
    @Binding var isFocused: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .phonePad
        field.textContentType = .telephoneNumber
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.font = UIFont(name: Constants.Fonts.interRegular, size: 16) ?? .systemFont(ofSize: 16)
        field.textColor = UIColor.black.withAlphaComponent(0.85)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.text = model.phoneText
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != model.phoneText {
            field.text = model.phoneText
        }
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: placeholderColor,
                .font: UIFont(name: Constants.Fonts.interRegular, size: 14) ?? .systemFont(ofSize: 14),
            ]
        )
        if isFocused, !field.isFirstResponder {
            DispatchQueue.main.async { field.becomeFirstResponder() }
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PhoneNumberTextField

        init(_ parent: PhoneNumberTextField) {
            self.parent = parent
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            let proposed = MessageInputModel.applyingEdit(to: current, range: range, replacement: string)
            // Digits before the caret, so the caret can be put back after re-formatting.
            let caretInProposed = min(range.location + (string as NSString).length, (proposed as NSString).length)
            let digitsBeforeCaret = PhoneNumberService.digits(
                in: (proposed as NSString).substring(to: max(0, min(caretInProposed, (proposed as NSString).length)))
            ).count
            let isDeletion = string.isEmpty

            let model = parent.model
            model.updatePhoneText(proposed)
            guard model.mode == .phone else { return false } // a link was pasted: the view switches field

            let formatted = model.phoneText
            textField.text = formatted
            let caretDigits: Int
            if isDeletion {
                // Digits up to the end of the deleted range, minus the digits actually removed.
                let end = min(range.location + range.length, (current as NSString).length)
                let before = PhoneNumberService.digits(in: (current as NSString).substring(to: end)).count
                let removed = PhoneNumberService.digits(in: current).count - PhoneNumberService.digits(in: proposed).count
                caretDigits = max(0, before - removed)
            } else {
                caretDigits = digitsBeforeCaret
            }
            placeCaret(in: textField, afterDigits: min(caretDigits, PhoneNumberService.digits(in: formatted).count), text: formatted)
            textField.sendActions(for: .editingChanged)
            return false
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            if !parent.isFocused { parent.isFocused = true }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            if parent.isFocused { parent.isFocused = false }
        }

        private func placeCaret(in field: UITextField, afterDigits count: Int, text: String) {
            var offset = 0
            var seen = 0
            if count > 0 {
                for (index, scalar) in text.unicodeScalars.enumerated() {
                    if scalar.value >= 48 && scalar.value <= 57 {
                        seen += 1
                        if seen == count {
                            offset = index + 1
                            break
                        }
                    }
                }
            }
            // Formatted text is ASCII digits/spaces/dashes/brackets, so scalar offsets = UTF-16 offsets.
            if let position = field.position(from: field.beginningOfDocument, offset: offset) {
                field.selectedTextRange = field.textRange(from: position, to: position)
            }
        }
    }
}

// MARK: - Country picker

struct CountryPickerView: View {
    let service: PhoneNumberService
    let selected: PhoneCountry?
    let onSelect: (PhoneCountry) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var results: [PhoneCountry] { service.search(query) }

    var body: some View {
        VStack(spacing: 14) {
            Capsule()
                .fill(Color.white.opacity(0.25))
                .frame(width: 42, height: 5)
                .padding(.top, 10)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(Color(red: 0.62, green: 0.66, blue: 0.72))
                TextField(
                    "",
                    text: $query,
                    prompt: Text("Country or code")
                        .foregroundColor(Color(red: 0.62, green: 0.66, blue: 0.72))
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .foregroundColor(Color.black.opacity(0.85))
                .font(.custom(Constants.Fonts.interRegular, size: 16))
                .focused($searchFocused)
                .submitLabel(.done)
                .onSubmit {
                    if let first = results.first { choose(first) }
                }

                if !query.isEmpty {
                    Button(action: { query = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Color.black.opacity(0.35))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 20)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(results) { country in
                        Button(action: { choose(country) }) {
                            HStack(spacing: 12) {
                                Text(country.flag)
                                    .font(.system(size: 24))
                                Text(country.name())
                                    .font(.custom(Constants.Fonts.interRegular, size: 16))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text(country.displayDialCode)
                                    .font(.custom(Constants.Fonts.interRegular, size: 15))
                                    .foregroundStyle(.white.opacity(0.6))
                                if country == selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Color.brandBlue)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .overlay(Color.white.opacity(0.06))
                            .padding(.leading, 56)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background((Color(hex: "#090A12") ?? Color.black).ignoresSafeArea())
        .presentationDetents([.large])
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                searchFocused = true
            }
        }
    }

    private func choose(_ country: PhoneCountry) {
        InteractionFeedback.tap()
        onSelect(country)
        dismiss()
    }
}

struct MessageSmartInputView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            MessageSmartInputView(model: MessageInputModel(savedLink: "tel:+393666760704"))
                .padding()
        }
    }
}
