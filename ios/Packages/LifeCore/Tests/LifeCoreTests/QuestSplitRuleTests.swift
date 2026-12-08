import XCTest
@testable import LifeCore

/// Same cases as `web/src/rules/questSplit.test.ts`.
final class QuestSplitRuleTests: XCTestCase {
    func testPutsFirstStepBeforeFollowUps() {
        XCTAssertEqual(
            splitSteps(firstStep: "Dokument öffnen", followUps: ["Gliederung skizzieren", "Quelle suchen"]),
            ["Dokument öffnen", "Gliederung skizzieren", "Quelle suchen"]
        )
    }

    func testDropsEmptyFollowUps() {
        XCTAssertEqual(
            splitSteps(firstStep: "Dokument öffnen", followUps: ["  ", "Quelle suchen", ""]),
            ["Dokument öffnen", "Quelle suchen"]
        )
    }

    func testAllowsAtMostTwoFollowUps() {
        XCTAssertEqual(
            splitSteps(firstStep: "Start", followUps: ["a", "b", "c", "d"]),
            ["Start", "a", "b"]
        )
    }

    func testReturnsNothingWithoutFirstStep() {
        XCTAssertEqual(splitSteps(firstStep: "   ", followUps: ["a"]), [])
    }

    func testTrimsTheSteps() {
        XCTAssertEqual(
            splitSteps(firstStep: "  Dokument öffnen  ", followUps: [" Quelle suchen "]),
            ["Dokument öffnen", "Quelle suchen"]
        )
    }

    func testAllowsAtMostTwoRefinements() {
        XCTAssertTrue(canRefineFurther(refinementCount: 0))
        XCTAssertTrue(canRefineFurther(refinementCount: 1))
        XCTAssertFalse(canRefineFurther(refinementCount: 2))
    }

    func testDecodesTheSharedPromptsFile() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("shared/content/split-prompts.json")
        let prompts = try SplitPrompts.load(from: url)
        XCTAssertEqual(prompts.question1.text, "Was wäre der allererste Handgriff?")
        XCTAssertEqual(prompts.question2.text, "Dauert das weniger als 2 Minuten?")
        XCTAssertEqual(prompts.question3.text, "Was käme danach?")
        XCTAssertEqual(prompts.result.start, "5 Minuten starten")
        XCTAssertFalse(prompts.question1.suggestions.isEmpty)
        XCTAssertEqual(prompts.question2.maxSmaller, 2)
        XCTAssertEqual(prompts.question3.maxFollowUps, 2)
    }
}
