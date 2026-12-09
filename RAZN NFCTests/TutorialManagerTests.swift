//
//  TutorialManagerTests.swift
//  RAZN NFCTests
//
//  Quick tip tour (Option A).
//

import XCTest

@testable import RAZN_NFC

final class TutorialManagerTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.razn.tutorial.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func makeSUT() -> TutorialManager {
        TutorialManager(defaults: defaults)
    }

    // MARK: - Content

    func testStepOrderMatchesAgreedTour() {
        XCTAssertEqual(TutorialContent.steps.map(\.target), [
            .socialButton,   // hold to save
            .socialButton,   // tap / double tap
            .messagesButton, // WhatsApp
            .buttonGrid,     // all buttons work the same
            .mainField,      // paste here
            .writeButton,    // save to ReTag
        ])
        XCTAssertEqual(TutorialContent.steps.map(\.id), [1, 2, 3, 4, 5, 6])
    }

    func testCopyIsShort() {
        for step in TutorialContent.steps {
            XCTAssertLessThanOrEqual(step.title.count, 22, step.title)
            XCTAssertLessThanOrEqual(step.message.count, 70, step.message)
        }
    }

    /// Feedback 7.0 #12: no long dashes, and the last step names the real button.
    func testCopyMatchesTheApp() {
        for step in TutorialContent.steps {
            XCTAssertFalse(step.title.contains("—") || step.message.contains("—"), step.message)
            XCTAssertFalse(step.title.contains("–") || step.message.contains("–"), step.message)
        }
        XCTAssertEqual(TutorialContent.steps.last?.message, "Tap Save to ReTag, then hold your iPhone near the ReTag.")
        XCTAssertFalse(TutorialContent.steps.contains { $0.message.contains("Tap Write") })
    }

    // MARK: - Flow

    func testAutoStartsOnlyOnFirstLaunch() {
        let sut = makeSUT()
        XCTAssertTrue(sut.shouldAutoStart)
        sut.startIfNeeded()
        XCTAssertTrue(sut.isActive)

        sut.skip()
        XCTAssertFalse(sut.shouldAutoStart)
        sut.startIfNeeded()
        XCTAssertFalse(sut.isActive)

        // A fresh manager (next launch) also remembers it.
        XCTAssertFalse(makeSUT().shouldAutoStart)
    }

    func testNextWalksThroughAllStepsThenFinishes() {
        let sut = makeSUT()
        var finished: (Bool, TutorialStep?)?
        sut.onFinish = { finished = ($0, $1) }

        sut.start()
        XCTAssertEqual(sut.currentStep?.id, 1)
        XCTAssertEqual(sut.progressText, "1/6")
        XCTAssertFalse(sut.isLastStep)

        for expected in 2...6 {
            sut.next()
            XCTAssertEqual(sut.currentStep?.id, expected)
        }
        XCTAssertTrue(sut.isLastStep)
        XCTAssertEqual(sut.progressText, "6/6")

        sut.next()
        XCTAssertFalse(sut.isActive)
        XCTAssertNil(sut.currentStep)
        XCTAssertEqual(finished?.0, true)
        XCTAssertEqual(finished?.1?.id, 6)
        XCTAssertTrue(sut.hasCompleted)
    }

    func testSkipCanBePressedOnAnyStep() {
        let sut = makeSUT()
        var finished: (Bool, TutorialStep?)?
        sut.onFinish = { finished = ($0, $1) }

        sut.start()
        sut.next()
        sut.next()
        sut.skip()

        XCTAssertFalse(sut.isActive)
        XCTAssertEqual(finished?.0, false)
        XCTAssertEqual(finished?.1?.id, 3)
        XCTAssertTrue(sut.hasCompleted)
    }

    func testCanBeReopenedAfterCompletion() {
        let sut = makeSUT()
        sut.start()
        sut.skip()

        sut.start()
        XCTAssertTrue(sut.isActive)
        XCTAssertEqual(sut.currentStep?.id, 1)
    }

    func testBack() {
        let sut = makeSUT()
        sut.start()
        sut.back()
        XCTAssertEqual(sut.currentStep?.id, 1)
        sut.next()
        sut.back()
        XCTAssertEqual(sut.currentStep?.id, 1)
    }

    func testActionsAreIgnoredWhenInactive() {
        let sut = makeSUT()
        var finishCount = 0
        sut.onFinish = { _, _ in finishCount += 1 }
        sut.next()
        sut.skip()
        XCTAssertFalse(sut.isActive)
        XCTAssertEqual(finishCount, 0)
        XCTAssertFalse(sut.hasCompleted)
    }
}
