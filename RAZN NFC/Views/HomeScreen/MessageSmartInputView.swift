//
//  MessageSmartInputView.swift
//  RAZN NFC
//
//  Smart field for the Messages button:
//    phone mode → [🇮🇹 +39 ▾ | 366 676 0704 | ✕ | 📋]   (numeric keyboard)
//    link mode  → [🔗 | https://t.me/razn          | ✕ | 📋 Paste]
//  The mode follows the content (a pasted URL switches to link mode automatically);
//  the small toggle under the field switches manually.
//

import SwiftUI
import UIKit

struct MessageSmartInputView: View {
    @ObservedObject var model: MessageInputModel
    @State private var showCountryPicker = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case phone
        case link
    }

    private let placeholderColor = Color(red: 0.62, green: 0.66, blue: 0.72)

    var body: some View {
        VStack(spacing: 8) {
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

            statusRow
                .padding(.horizontal, 10)
        }
        .animation(.easeInOut(duration: 0.18), value: model.mode)
        .sheet(isPresented: $showCountryPicker) {
            CountryPickerView(service: model.service, selected: model.country) { country in
                model.selectCountry(country)
                focusedField = .phone
            }
        }
        .onChange(of: model.mode) { newMode in
            // Different keyboards (numeric vs URL) need a re-focus to apply.
            focusedField = newMode == .phone ? .phone : .link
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
            TextField(
                "",
                text: Binding(
                    get: { model.phoneText },
                    set: { model.updatePhoneText($0) }
                ),
                prompt: Text(model.phonePlaceholder)
                    .foregroundColor(placeholderColor)
                    .font(.custom(Constants.Fonts.interRegular, size: 14))
            )
            .keyboardType(.phonePad)
            .textContentType(.telephoneNumber)
            .foregroundColor(Color.black.opacity(0.85))
            .font(.custom(Constants.Fonts.interRegular, size: 16))
            .focused($focusedField, equals: .phone)
            .accessibilityLabel("Phone number")
        case .link:
            TextField(
                "",
                text: Binding(
                    get: { model.linkText },
                    set: { model.updateLinkText($0) }
                ),
                prompt: Text("Paste your link")
                    .foregroundColor(placeholderColor)
                    .font(.custom(Constants.Fonts.interRegular, size: 13))
            )
            .keyboardType(.URL)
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

    private var statusRow: some View {
        HStack(spacing: 6) {
            if let status = model.statusText {
                Image(systemName: model.isPhoneValid ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(model.isPhoneValid ? Color.brandBlue : Color.white.opacity(0.55))
                Text(status)
                    .font(.custom(Constants.Fonts.interRegular, size: 12))
                    .foregroundStyle(.white.opacity(model.isPhoneValid ? 0.85 : 0.55))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button(action: {
                InteractionFeedback.tap()
                model.toggleMode()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: model.mode == .phone ? "link" : "phone")
                    Text(model.mode == .phone ? "Link" : "Number")
                }
                .font(.custom(Constants.Fonts.interRegular, size: 12))
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.10)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.mode == .phone ? "Enter a link instead" : "Enter a phone number instead")
        }
        .frame(height: 24)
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
            MessageSmartInputView(model: MessageInputModel(savedLink: "https://wa.me/393666760704"))
                .padding()
        }
    }
}
