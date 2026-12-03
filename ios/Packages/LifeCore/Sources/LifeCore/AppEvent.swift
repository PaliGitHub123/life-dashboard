import Foundation

/// One entry of the append-only event log. Mirrors the JSON shape used by the
/// web app and the fixtures in `shared/testcases/` (unknown fields are ignored).
public struct AppEvent: Codable, Equatable, Sendable {
    public var type: String
    public var kind: String?
    public var size: String?
    public var category: String?
    public var cost: Int?

    public init(
        type: String,
        kind: String? = nil,
        size: String? = nil,
        category: String? = nil,
        cost: Int? = nil
    ) {
        self.type = type
        self.kind = kind
        self.size = size
        self.category = category
        self.cost = cost
    }
}
