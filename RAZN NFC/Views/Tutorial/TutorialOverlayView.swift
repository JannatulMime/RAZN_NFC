//
//  TutorialOverlayView.swift
//  RAZN NFC
//
//  Spotlight overlay for the quick tip tour:
//  • the screen is dimmed, the highlighted element stays fully visible (cut-out)
//  • a blue rounded ring pulses around it
//  • a small white card with title, one line, Skip (left) and Next (right)
//    appears below the element (or above it when there is no room)
//

import SwiftUI

// MARK: - Anchors

struct TutorialAnchorKey: PreferenceKey {
    static let defaultValue: [TutorialTarget: Anchor<CGRect>] = [:]

    static func reduce(value: inout [TutorialTarget: Anchor<CGRect>], nextValue: () -> [TutorialTarget: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    /// Marks this view as something the tutorial can highlight.
    func tutorialTarget(_ target: TutorialTarget?) -> some View {
        // `transform…` (not `anchorPreference`) so a container target (the grid) keeps the
        // anchors of its children (Social / Messages) instead of replacing them.
        transformAnchorPreference(key: TutorialAnchorKey.self, value: .bounds) { value, anchor in
            guard let target else { return }
            value[target] = anchor
        }
    }
}

// MARK: - Overlay

struct TutorialOverlayView: View {
    @ObservedObject var manager: TutorialManager
    let anchors: [TutorialTarget: Anchor<CGRect>]

    @State private var pulse = false

    private let spotlightPadding: CGFloat = 8
    private let cardWidth: CGFloat = 300

    var body: some View {
        GeometryReader { proxy in
            if let step = manager.currentStep {
                let hole = spotlightRect(for: step, in: proxy)
                ZStack(alignment: .topLeading) {
                    dimmedBackground(hole: hole, size: proxy.size)

                    if let hole {
                        RoundedRectangle(cornerRadius: cornerRadius(for: hole), style: .continuous)
                            .stroke(Color.brandBlue, lineWidth: 2.5)
                            .frame(width: hole.width, height: hole.height)
                            .scaleEffect(pulse ? 1.06 : 1.0)
                            .opacity(pulse ? 0.55 : 1.0)
                            .position(x: hole.midX, y: hole.midY)
                            .allowsHitTesting(false)
                    }

                    card(for: step)
                        .frame(width: min(cardWidth, proxy.size.width - 32))
                        .position(cardPosition(hole: hole, in: proxy))
                }
                .animation(.spring(response: 0.38, dampingFraction: 0.86), value: step.id)
                .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    // MARK: Layout

    private func spotlightRect(for step: TutorialStep, in proxy: GeometryProxy) -> CGRect? {
        guard let anchor = anchors[step.target] else { return nil }
        return proxy[anchor].insetBy(dx: -spotlightPadding, dy: -spotlightPadding)
    }

    private func cornerRadius(for rect: CGRect) -> CGFloat {
        min(26, min(rect.width, rect.height) / 2.6)
    }

    /// Card goes below the spotlight if it fits, otherwise above; centered when no target.
    private func cardPosition(hole: CGRect?, in proxy: GeometryProxy) -> CGPoint {
        let size = proxy.size
        let estimatedCardHeight: CGFloat = 150
        let gap: CGFloat = 18
        guard let hole else {
            return CGPoint(x: size.width / 2, y: size.height / 2)
        }
        let halfWidth = min(cardWidth, size.width - 32) / 2
        let x = min(max(hole.midX, halfWidth + 16), size.width - halfWidth - 16)
        // The overlay ignores the safe area, so keep clear of the notch / home indicator explicitly.
        let bottomSafe = max(proxy.safeAreaInsets.bottom, 34) + 16
        let topSafe = max(proxy.safeAreaInsets.top, 50) + 16

        let belowY = hole.maxY + gap + estimatedCardHeight / 2
        if belowY + estimatedCardHeight / 2 <= size.height - bottomSafe {
            return CGPoint(x: x, y: belowY)
        }
        let aboveY = hole.minY - gap - estimatedCardHeight / 2
        return CGPoint(x: x, y: max(aboveY, topSafe + estimatedCardHeight / 2))
    }

    // MARK: Pieces

    private func dimmedBackground(hole: CGRect?, size: CGSize) -> some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: size))
            if let hole {
                path.addRoundedRect(
                    in: hole,
                    cornerSize: CGSize(width: cornerRadius(for: hole), height: cornerRadius(for: hole)),
                    style: .continuous
                )
            }
        }
        .fill(Color.black.opacity(0.72), style: FillStyle(eoFill: true))
        // Blocks taps on the app while the tour is open (including the highlighted element).
        .contentShape(Rectangle())
        .onTapGesture { }
    }

    private func card(for step: TutorialStep) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(step.title)
                    .font(.custom(Constants.Fonts.interBold, size: 17))
                    .foregroundStyle(.black)
                Spacer(minLength: 8)
                Text(manager.progressText)
                    .font(.custom(Constants.Fonts.interRegular, size: 12))
                    .foregroundStyle(.black.opacity(0.4))
            }

            Text(step.message)
                .font(.custom(Constants.Fonts.interRegular, size: 14))
                .foregroundStyle(.black.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button(action: {
                    InteractionFeedback.tap()
                    withAnimation(.easeInOut(duration: 0.2)) { manager.skip() }
                }) {
                    Text("Skip")
                        .font(.custom(Constants.Fonts.interRegular, size: 15))
                        .foregroundStyle(.black.opacity(0.5))
                        .padding(.vertical, 8)
                        .padding(.trailing, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Close the tutorial")

                Spacer()

                Button(action: {
                    InteractionFeedback.tap()
                    withAnimation(.easeInOut(duration: 0.2)) { manager.next() }
                }) {
                    Text(manager.isLastStep ? "Done" : "Next")
                        .font(.custom(Constants.Fonts.interBold, size: 15))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 9)
                        .background(Color.brandBlue, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 8)
        )
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}
