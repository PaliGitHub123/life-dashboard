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
        XCTAssertEqual(prompts.question2.smallerPrompt, "Was kommt davor?")
        XCTAssertEqual(prompts.question3.text, "Was käme danach?")
        XCTAssertEqual(prompts.result.start, "5 Minuten starten")
        XCTAssertFalse(prompts.question1.suggestions.isEmpty)
        XCTAssertEqual(prompts.question2.maxSmaller, 2)
        XCTAssertEqual(prompts.question3.maxFollowUps, 2)
    }

    func testNormalizedMergesEditedTextsOverDefaults() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("shared/content/split-prompts.json")
        let defaults = try SplitPrompts.load(from: url)
        let edited = SplitPrompts(
            question1: .init(text: "Eigene Frage", suggestions: ["Eigener Vorschlag"]),
            question2: .init(smallerPrompt: "  ", maxSmaller: 9),
            question3: .init(text: "Eigene Danachfrage", maxFollowUps: 9),
            result: .init(title: "Anders", start: "Los", done: "Ende")
        )
        let merged = edited.normalized(over: defaults)
        XCTAssertEqual(merged.question1.text, "Eigene Frage")
        XCTAssertEqual(merged.question1.suggestions, ["Eigener Vorschlag"])
        XCTAssertEqual(merged.question2.smallerPrompt, defaults.question2.smallerPrompt)
        XCTAssertEqual(merged.question2.maxSmaller, 2)
        XCTAssertEqual(merged.question3.text, "Eigene Danachfrage")
        XCTAssertEqual(merged.question3.maxFollowUps, 2)
        XCTAssertEqual(merged.result, defaults.result)
    }

    func testNormalizedFallsBackForBlankTextsAndSuggestions() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("shared/content/split-prompts.json")
        let defaults = try SplitPrompts.load(from: url)
        let edited = SplitPrompts(
            question1: .init(text: "   ", suggestions: ["", "  ", " Datei öffnen ", "Datei öffnen"]),
            question2: .init(smallerPrompt: "Davor?", maxSmaller: 2),
            question3: .init(text: "", maxFollowUps: 2),
            result: .init(title: "Anders", start: "Los", done: "Ende")
        )
        let merged = edited.normalized(over: defaults)
        XCTAssertEqual(merged.question1.text, defaults.question1.text)
        XCTAssertEqual(merged.question1.suggestions, ["Datei öffnen"])
        XCTAssertEqual(merged.question2.smallerPrompt, "Davor?")
        XCTAssertEqual(merged.question3.text, defaults.question3.text)
    }

    func testDecodesLegacyPromptSettings() throws {
        let legacy = """
        {
          "question1": {"text":"Erster Schritt","suggestions":["Datei öffnen"]},
          "question2": {"text":"Dauert das weniger als 2 Minuten?","yes":"Ja","smaller":"Noch kleiner","smallerPrompt":"Was kommt davor?","maxSmaller":2},
          "question3": {"text":"Was käme danach?","skip":"Überspringen","maxFollowUps":2},
          "result": {"title":"Dein erster Schritt","start":"5 Minuten starten","done":"Fertig"}
        }
        """
        let prompts = try JSONDecoder().decode(SplitPrompts.self, from: Data(legacy.utf8))
        XCTAssertEqual(prompts.question2.smallerPrompt, "Was kommt davor?")
        XCTAssertEqual(prompts.question3.text, "Was käme danach?")
    }

    func testNormalizedFallsBackToDefaultSuggestionsWhenAllBlank() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LifeCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // LifeCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("shared/content/split-prompts.json")
        let defaults = try SplitPrompts.load(from: url)
        let edited = SplitPrompts(
            question1: .init(text: "Frage", suggestions: ["", "  "]),
            question2: defaults.question2,
            question3: defaults.question3,
            result: defaults.result
        )
        XCTAssertEqual(edited.normalized(over: defaults).question1.suggestions, defaults.question1.suggestions)
    }
}
