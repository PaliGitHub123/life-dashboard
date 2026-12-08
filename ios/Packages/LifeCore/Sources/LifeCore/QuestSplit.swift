import Foundation

/// Rule for "Kleiner machen": turning a too-big quest into a tiny first step.
/// Pure and portable. Web reference: `web/src/rules/questSplit.ts`.
/// The prompts live in `shared/content/split-prompts.json`, read by web and iOS alike.

public struct SplitPrompts: Codable, Equatable, Sendable {
    public struct Question1: Codable, Equatable, Sendable {
        public var text: String
        public var suggestions: [String]

        public init(text: String, suggestions: [String]) {
            self.text = text
            self.suggestions = suggestions
        }
    }

    public struct Question2: Codable, Equatable, Sendable {
        public var text: String
        public var yes: String
        public var smaller: String
        public var smallerPrompt: String
        public var maxSmaller: Int

        public init(text: String, yes: String, smaller: String, smallerPrompt: String, maxSmaller: Int) {
            self.text = text
            self.yes = yes
            self.smaller = smaller
            self.smallerPrompt = smallerPrompt
            self.maxSmaller = maxSmaller
        }
    }

    public struct Question3: Codable, Equatable, Sendable {
        public var text: String
        public var skip: String
        public var maxFollowUps: Int

        public init(text: String, skip: String, maxFollowUps: Int) {
            self.text = text
            self.skip = skip
            self.maxFollowUps = maxFollowUps
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var title: String
        public var start: String
        public var done: String

        public init(title: String, start: String, done: String) {
            self.title = title
            self.start = start
            self.done = done
        }
    }

    public var question1: Question1
    public var question2: Question2
    public var question3: Question3
    public var result: Result

    public init(
        question1: Question1,
        question2: Question2,
        question3: Question3,
        result: Result
    ) {
        self.question1 = question1
        self.question2 = question2
        self.question3 = question3
        self.result = result
    }
}

public extension SplitPrompts {
    static func load(from url: URL) throws -> SplitPrompts {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(SplitPrompts.self, from: data)
    }

    /// Merges edited texts over the defaults: blank texts fall back to the
    /// default, blank or duplicate suggestions are dropped, and the fixed
    /// structure (limits, result buttons) always comes from the defaults.
    /// Web reference: `normalizeSplitPrompts` in `web/src/rules/questSplit.ts`.
    func normalized(over defaults: SplitPrompts) -> SplitPrompts {
        func text(_ value: String, _ fallback: String) -> String {
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? fallback : trimmed
        }
        var seen = Set<String>()
        let suggestions = question1.suggestions
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        var merged = self
        merged.question1 = Question1(
            text: text(question1.text, defaults.question1.text),
            suggestions: suggestions.isEmpty ? defaults.question1.suggestions : suggestions
        )
        merged.question2 = Question2(
            text: text(question2.text, defaults.question2.text),
            yes: text(question2.yes, defaults.question2.yes),
            smaller: text(question2.smaller, defaults.question2.smaller),
            smallerPrompt: text(question2.smallerPrompt, defaults.question2.smallerPrompt),
            maxSmaller: defaults.question2.maxSmaller
        )
        merged.question3 = Question3(
            text: text(question3.text, defaults.question3.text),
            skip: text(question3.skip, defaults.question3.skip),
            maxFollowUps: defaults.question3.maxFollowUps
        )
        merged.result = defaults.result
        return merged
    }
}

/// The steps a split produces: the (possibly refined) first step, then the
/// optional follow-ups. Empty or blank entries are dropped, follow-ups are
/// capped at question 3's maximum.
public func splitSteps(firstStep: String, followUps: [String], maxFollowUps: Int = 2) -> [String] {
    let trimmedFirst = firstStep.trimmingCharacters(in: .whitespaces)
    if trimmedFirst.isEmpty { return [] }
    let cleaned = followUps.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    return ([trimmedFirst] + cleaned).prefix(1 + maxFollowUps).map { $0 }
}

/// True while the "Noch kleiner" loop may ask "Was kommt davor?" again.
public func canRefineFurther(refinementCount: Int, maxSmaller: Int = 2) -> Bool {
    refinementCount < maxSmaller
}
