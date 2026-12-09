//
//  InputSectionView.swift
//  RAZN NFC
//

import SwiftUI

struct InputSectionView: View {
    @Binding var text: String
    let onPaste: () -> Void
    var onClear: (() -> Void)? = nil
    var pasteEnabled: Bool = true
    var showMiddleClearButton: Bool = false
    var showTrailingOverlayClear: Bool = false
    /// When set (NFCToolsView only): leading icon swaps to share when input is a valid web URL; tap shares the normalized link string.
    var onShareLink: ((String) -> Void)? = nil
    /// When true, unfocused non-empty text shows a cleaner domain/social label while keeping the raw binding unchanged.
    var showsFormattedDisplay: Bool = true

    @FocusState private var isFieldFocused: Bool

    private var showsDisplayOverlay: Bool {
        showsFormattedDisplay && !isFieldFocused && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var displayLabel: String {
        NFCLinkDisplayFormatter.displayLabel(for: text)
    }

    var body: some View {
        HStack(spacing: 12) {
            leadingIcon

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    TextField(
                        "",
                        text: $text,
                        prompt: Text("Paste your link")
                            .foregroundColor(Color(red: 0.62, green: 0.66, blue: 0.72))
                            .font(.custom(Constants.Fonts.interRegular, size: 13))
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundColor(showsDisplayOverlay ? .clear : Color.black.opacity(0.85))
                    .font(.custom(Constants.Fonts.interRegular, size: 16))
                    .focused($isFieldFocused)

                    if showsDisplayOverlay {
                        DisplayLabelView(parts: NFCLinkDisplayFormatter.parts(for: text))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(0)

                if showTrailingOverlayClear, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button(action: { onClear?() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.black.opacity(0.55))
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .layoutPriority(1)
                    .accessibilityLabel("Clear")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if showMiddleClearButton, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(action: { onClear?() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.black.opacity(0.55))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel("Clear")
            }

            Rectangle()
                .fill(Color.black.opacity(0.12))
                .frame(width: 1, height: 22)

            Button(action: onPaste) {
                HStack(spacing: 8) {
                    Image(systemName: "doc.on.clipboard")
                    Text("Paste")
                }
                .font(.custom(Constants.Fonts.interRegular, size: 12))
                .foregroundColor(Color.brandBlue)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .opacity(pasteEnabled ? 1.0 : 0.55)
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
            .disabled(!pasteEnabled)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 20, x: 0, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityValue(showsDisplayOverlay ? displayLabel : text)
    }

    @ViewBuilder
    private var leadingIcon: some View {
        let iconTint = Color(red: 0.62, green: 0.66, blue: 0.72)
        if onShareLink != nil, isValidWebURLInput(text) {
            Button {
                InteractionFeedback.tap()
                onShareLink?(normalizedWebLinkInput(text))
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(Color.brandBlue)
            }
            .buttonStyle(.plain)
        } else {
            Image(systemName: "link")
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(iconTint)
        }
    }

    private func normalizedWebLinkInput(_ raw: String) -> String {
        LinkNormalizer.normalize(raw)
    }

    private func isValidWebURLInput(_ raw: String) -> Bool {
        LinkNormalizer.isValidWebURL(raw)
    }
}

/// `Platform • identifier` on one line. When it does not fit, only the identifier is shortened
/// (`LinkedIn • Razvan Chiri…`, `YouTube • @razvan…1708`); the platform name stays readable.
private struct DisplayLabelView: View {
    let parts: NFCLinkDisplayFormatter.Parts

    private var font: Font { .custom(Constants.Fonts.interRegular, size: 16) }

    var body: some View {
        HStack(spacing: 0) {
            Text(parts.platform)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)
            if let identifier = parts.identifier, !identifier.isEmpty {
                Text(NFCLinkDisplayFormatter.separator)
                    .fixedSize()
                    .layoutPriority(1)
                Text(displayedIdentifier(identifier))
                    .lineLimit(1)
                    .truncationMode(parts.truncation == .tail ? .tail : .middle)
            }
        }
        .font(font)
        .foregroundColor(Color.black.opacity(0.85))
    }

    /// The formatter's length cap, applied with the identifier's own rule.
    private func displayedIdentifier(_ identifier: String) -> String {
        let composed = NFCLinkDisplayFormatter.compose(parts)
        let prefix = parts.platform + NFCLinkDisplayFormatter.separator
        return composed.hasPrefix(prefix) ? String(composed.dropFirst(prefix.count)) : identifier
    }
}

struct InputSectionView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            InputSectionView(text: .constant("https://www.instagram.com/razn"), onPaste: {})
                .padding()
        }
    }
}
