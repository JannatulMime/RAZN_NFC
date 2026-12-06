//
//  EditLinkSheet.swift
//  RAZN NFC
//

import SwiftUI
import UIKit

struct EditLinkSheet: View {
    let icon: NFCIcon
    @Binding var inputText: String
    let isSaveEnabled: Bool
    /// Set for the Messages button: shows the smart phone / link field instead of the plain one.
    var messageInput: MessageInputModel? = nil
    let onSave: () -> Void

    var body: some View {
        if let messageInput {
            MessageEditLinkSheet(icon: icon, model: messageInput, onSave: onSave)
        } else {
            EditLinkSheetLayout(
                icon: icon,
                previewLink: inputText,
                isSaveEnabled: isSaveEnabled,
                onSave: onSave
            ) {
                InputSectionView(
                    text: $inputText,
                    onPaste: {
                        InteractionFeedback.tap()
                        inputText = UIPasteboard.general.string ?? ""
                    },
                    onClear: {
                        InteractionFeedback.tap()
                        inputText = ""
                    },
                    showTrailingOverlayClear: true
                )
            }
        }
    }

    /// Sheet height for the given button.
    static func height(for icon: NFCIcon) -> CGFloat {
        360
    }
}

/// Messages sheet: observes the smart field so the preview and Save button update live.
private struct MessageEditLinkSheet: View {
    let icon: NFCIcon
    @ObservedObject var model: MessageInputModel
    let onSave: () -> Void

    var body: some View {
        EditLinkSheetLayout(
            icon: icon,
            previewLink: model.outputLink,
            isSaveEnabled: model.canSave(hasExistingLink: icon.hasLink),
            onSave: onSave
        ) {
            MessageSmartInputView(model: model)
        }
    }
}

/// Shared layout: live button preview, title, current link, field, Save.
private struct EditLinkSheetLayout<Field: View>: View {
    let icon: NFCIcon
    /// What would be saved right now – drives the live preview of the button.
    let previewLink: String?
    let isSaveEnabled: Bool
    let onSave: () -> Void
    @ViewBuilder let field: () -> Field

    /// The button exactly as it will look after saving (recognized service name + icon).
    private var preview: NFCIcon {
        let link = previewLink?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return NFCIcon(id: icon.id, type: icon.type, savedLink: link.isEmpty ? nil : link)
    }

    /// Phone button shows the saved number (`+39 366 676 0704`), never the WhatsApp link.
    private var savedLinkLabel: String {
        guard icon.hasLink, let saved = icon.savedLink else {
            return icon.type == .chat ? "No number saved" : "No link saved"
        }
        if icon.type == .chat, let parsed = PhoneNumberService.shared.parseGeneratedPhoneLink(saved) {
            return PhoneNumberService.shared.internationalFormat(parsed)
        }
        return NFCLinkDisplayFormatter.displayLabel(for: saved)
    }

    var body: some View {
        VStack(spacing: 18) {
            Capsule()
                .fill(Color.white.opacity(0.25))
                .frame(width: 42, height: 5)
                .padding(.top, 10)

            ButtonPreview(icon: preview)

            Text("Edit \(icon.type.label)")
                .font(.custom(Constants.Fonts.interRegular, size: 26))
                .foregroundStyle(.white)

            Text(savedLinkLabel)
                .font(.custom(Constants.Fonts.interRegular, size: 14))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 20)

            field()
                .padding(.horizontal, 20)

            Button(action: {
                InteractionFeedback.tap()
                onSave()
            }) {
                Text("Save")
                    .font(.custom(Constants.Fonts.interRegular, size: 18))
                    .foregroundStyle(isSaveEnabled ? Color.white : Color.white.opacity(0.55))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(
                isSaveEnabled ? Color.brandBlue : Color.white.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSaveEnabled ? Color.white.opacity(0.18) : Color.white.opacity(0.10), lineWidth: 0.8)
            )
            .disabled(!isSaveEnabled)
            .animation(.easeInOut(duration: 0.2), value: isSaveEnabled)
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
        .presentationDragIndicator(.hidden)
        .background(Color(hex: "#090A12") ?? Color.black)
    }
}

/// Static copy of the grid button (white tile, black icon + name) used as a live preview.
private struct ButtonPreview: View {
    let icon: NFCIcon
    private let size: CGFloat = 76

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            VStack(spacing: 4) {
                Spacer(minLength: 0)
                ButtonIconView(icon: icon.displayIcon, size: 28, color: .black)
                    .frame(height: 30)
                Text(icon.displayLabel)
                    .font(.custom(Constants.Fonts.interRegular, size: 12))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .padding(.horizontal, 4)
            }
            .padding(.vertical, 9)
        }
        .frame(width: size, height: size)
        .animation(.easeInOut(duration: 0.2), value: icon.displayLabel)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview: \(icon.displayLabel)")
    }
}

struct EditLinkSheet_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            EditLinkSheet(
                icon: NFCIcon(type: .social, savedLink: nil),
                inputText: .constant("https://instagram.com/razn.it"),
                isSaveEnabled: true,
                onSave: {}
            )
            EditLinkSheet(
                icon: NFCIcon(type: .chat, savedLink: nil),
                inputText: .constant(""),
                isSaveEnabled: false,
                messageInput: MessageInputModel(savedLink: nil),
                onSave: {}
            )
        }
        .preferredColorScheme(.dark)
    }
}
