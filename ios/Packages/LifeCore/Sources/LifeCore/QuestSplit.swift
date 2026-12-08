import Foundation

/// Rule for "Kleiner machen": turning a too-big quest into a tiny first step.
/// Pure and portable. Web reference: `web/src/rules/questSplit.ts`.
/// The prompts live in `shared/content/split-prompts.json`, read by web and iOS alike.

public struct SplitPrompts: Codable, Equatable, Sendable {
    public struct Question1: Codable, Equatable, Sendable {
        public var text: String
        public var suggestions: [String]
    }

    public struct Question2: Codable, Equatable, Sendable {
        public var text: String
        public var yes: String
        public var smaller: String
        public var smallerPrompt: String
        public var maxSmaller: Int
    }

    public struct Question3: Codable, Equatable, Sendable {
        public var text: String
        public var skip: String
        public var maxFollowUps: Int
    }

    public struct Result: Codable, Equatable, Sendable {
        public var title: String
        public var start: String
        public var done: String
    }

    public var question1: Question1
    public var question2: Question2
    public var question3: Question3
    public var result: Result
}

public extension SplitPrompts {
    static func load(from url: URL) throws -> SplitPrompts {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(SplitPrompts.self, from: data)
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
