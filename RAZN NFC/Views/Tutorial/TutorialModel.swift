//
//  TutorialModel.swift
//  RAZN NFC
//
//  Option A — Quick tip tour.
//  Highlights one element of the real home screen at a time; the user only taps
//  Next (or Skip). Shown automatically on first launch, reopened from the "?" button.
//

import Foundation
import Combine

/// Elements of the home screen the tour can highlight.
enum TutorialTarget: Hashable, CaseIterable {
    case socialButton
    case messagesButton
    case buttonGrid
    case mainField
    case writeButton
}

struct TutorialStep: Equatable, Identifiable {
    let id: Int
    let target: TutorialTarget
    let title: String
    let message: String
}

enum TutorialContent {
    /// Very short copy by design: one title + one line per step. No long dashes.
    static let steps: [TutorialStep] = [
        TutorialStep(id: 1, target: .socialButton,
                     title: "Hold to save",
                     message: "Hold any + to save a link."),
        TutorialStep(id: 2, target: .socialButton,
                     title: "Tap or double tap",
                     message: "Tap to recall. Double tap to open."),
        TutorialStep(id: 3, target: .messagesButton,
                     title: "Phone number",
                     message: "Enter a phone number. We create the WhatsApp link."),
        TutorialStep(id: 4, target: .buttonGrid,
                     title: "Any link, any +",
                     message: "Save any link in any +. We recognize the service automatically."),
        TutorialStep(id: 5, target: .mainField,
                     title: "Or paste here",
                     message: "Paste any link here to use it directly with your ReTag."),
        TutorialStep(id: 6, target: .writeButton,
                     title: "Save to ReTag",
                     message: "Tap Save to ReTag, then hold your iPhone near the ReTag."),
    ]
}

final class TutorialManager: ObservableObject {

    static let completedDefaultsKey = "razn.tutorial.completed"

    @Published private(set) var isActive = false
    @Published private(set) var currentIndex = 0

    let steps: [TutorialStep]
    private let defaults: UserDefaults

    /// Called when the tour ends: `completed == false` means Skip, with the step it was skipped on.
    var onFinish: ((_ completed: Bool, _ step: TutorialStep?) -> Void)?

    init(steps: [TutorialStep] = TutorialContent.steps, defaults: UserDefaults = .standard) {
        self.steps = steps
        self.defaults = defaults
    }

    var hasCompleted: Bool {
        defaults.bool(forKey: Self.completedDefaultsKey)
    }

    /// First launch only.
    var shouldAutoStart: Bool {
        !hasCompleted && !steps.isEmpty
    }

    var currentStep: TutorialStep? {
        guard isActive, steps.indices.contains(currentIndex) else { return nil }
        return steps[currentIndex]
    }

    var isLastStep: Bool {
        currentIndex == steps.count - 1
    }

    /// "3/6"
    var progressText: String {
        "\(min(currentIndex + 1, steps.count))/\(steps.count)"
    }

    func start() {
        guard !steps.isEmpty else { return }
        currentIndex = 0
        isActive = true
    }

    func startIfNeeded() {
        if shouldAutoStart { start() }
    }

    func next() {
        guard isActive else { return }
        if isLastStep {
            finish(completed: true)
        } else {
            currentIndex += 1
        }
    }

    func back() {
        guard isActive, currentIndex > 0 else { return }
        currentIndex -= 1
    }

    func skip() {
        guard isActive else { return }
        finish(completed: false)
    }

    private func finish(completed: Bool) {
        let step = currentStep
        // Skipping also counts as "seen": the tour never auto-starts again.
        defaults.set(true, forKey: Self.completedDefaultsKey)
        isActive = false
        currentIndex = 0
        onFinish?(completed, step)
    }
}
