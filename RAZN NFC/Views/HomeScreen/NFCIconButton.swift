//
//  NFCIconButton.swift
//  RAZN NFC
//

import SwiftUI

struct NFCIconButton: View {
    let icon: NFCIcon
    var size: CGFloat = 64
    /// Saved link exists — tap selects/fills and shows press scaling.
    var hasLink: Bool = true
    /// Input field currently shows this icon’s saved link (after tap).
    var isSelected: Bool = false
    let onTap: () -> Void
    let onDoubleTap: () -> Void
    let onLongPress: () -> Void
    /// Immediate feedback only when a saved link exists (single tap / short touch).
    @State private var isTapPressed: Bool = false
    /// After hold threshold when there is no link — long-press feedback only, not tap.
    @State private var isLongPressHeld: Bool = false
    @State private var didLongPress: Bool = false
    @State private var lastTapDate: Date?
    private static let longPressDuration: Double = 0.4
    private static let doubleTapInterval: TimeInterval = 1.0
    private static let referenceSize: CGFloat = 76

    private var cornerRadius: CGFloat { size * (22 / Self.referenceSize) }
    private var iconFontSize: CGFloat { size * (28 / Self.referenceSize) }
    private var labelFontSize: CGFloat { size * (12 / Self.referenceSize) }
    private var verticalPadding: CGFloat { size * (9 / Self.referenceSize) }

    private var accentColor: Color {
        isSelected ? Color.brandBlue : .black
    }

    private var showPressEffect: Bool {
        (hasLink && isTapPressed) || (!hasLink && isLongPressHeld)
    }

    @ViewBuilder
    private var content: some View {
        if icon.hasLink {
            filledContent
        } else {
            // Empty slot: only a "+", so it is clear the space is free.
            ButtonIconView(icon: .symbol("plus"), size: iconFontSize * 1.15, color: Color.black.opacity(0.35))
        }
    }

    @ViewBuilder
    private var filledContent: some View {
        ButtonIconView(icon: icon.displayIcon, size: iconFontSize, color: accentColor)
            .frame(height: iconFontSize * 1.1)
        Text(icon.displayLabel)
            .font(.custom(Constants.Fonts.interRegular, size: labelFontSize))
            .foregroundStyle(accentColor)
            .lineLimit(1)
            // Same font size for every label (no shrinking); names are already ≤ 11 letters.
            .allowsTightening(true)
            .padding(.horizontal, 2)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            VStack(spacing: size * (4 / Self.referenceSize)) {
                Spacer(minLength: 0)
                content
                if !icon.hasLink {
                    Spacer(minLength: 0)
                }
            }
            .padding(.vertical, verticalPadding)
            .frame(width: size, height: size)

//            if icon.hasLink {
//                Circle()
//                    .fill(Color.brandBlue)
//                    .frame(width: 7, height: 7)
//                    .padding(.trailing, 6)
//                    .padding(.bottom, 6)
//            }
        }
      
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .scaleEffect(showPressEffect ? 0.88 : 1.0)
        .opacity(showPressEffect ? 0.75 : 1.0)
        .animation(.easeIn(duration: 0.08), value: showPressEffect)
        .onLongPressGesture(
            minimumDuration: Self.longPressDuration,
            maximumDistance: .infinity,
            pressing: { isPressing in
                if isPressing {
                    beginPress()
                } else {
                    endPress()
                }
            },
            perform: triggerLongPress
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(icon.accessibilityName)
        .animation(.easeInOut(duration: 0.2), value: icon.displayLabel)
        .accessibilityHint("Tap to autofill, double tap to open in browser, press and hold to edit")
    }

    private func beginPress() {
        guard !didLongPress else { return }

        if hasLink {
            withAnimation(.easeIn(duration: 0.08)) {
                isTapPressed = true
            }
        }
    }

    private func triggerLongPress() {
        didLongPress = true
        onLongPress()
        withAnimation(.easeIn(duration: 0.08)) {
            if hasLink {
                isTapPressed = false
            } else {
                isLongPressHeld = true
            }
        }
    }

    private func endPress() {
        if !didLongPress {
            let now = Date()
            if let last = lastTapDate, now.timeIntervalSince(last) <= Self.doubleTapInterval {
                lastTapDate = nil
                onDoubleTap()
            } else {
                lastTapDate = now
                onTap()
            }
        }

        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            isTapPressed = false
            isLongPressHeld = false
        }
        didLongPress = false
    }

}

struct NFCIconButton_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            NFCIconButton(icon: NFCIcon(type: .chat), onTap: {}, onDoubleTap: {}, onLongPress: {})
                .padding()
        }
    }
}
