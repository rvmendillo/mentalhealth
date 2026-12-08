import Foundation

/// How Scripture speaks to the fields of human knowledge: connections, honest limits, and meditations.
public struct ScriptureFields: Codable, Sendable {
    public struct Principle: Codable, Hashable, Sendable, Identifiable {
        public let title: String
        public let detail: String
        public var id: String { title }
    }

    public struct Field: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let group: String
        public let title: String
        public let symbol: String
        /// Exact Berean Standard Bible text (verified by Tools/validate_content.py).
        public let reference: String
        public let verse: String
        public let connection: String
        public let analysis: String
        public let practice: String
        /// What this connection does not claim.
        public let limits: String
        public let people: [String]?
    }

    public struct Meditation: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let formula: String
        public let reference: String
        public let verse: String
        public let body: [String]
        public let honestNote: String
        public let related: [String]
    }

    public let principles: [Principle]
    public let meditations: [Meditation]
    public let fields: [Field]

    /// Groups in display order, each with its fields.
    public var groups: [(name: String, fields: [Field])] {
        var order: [String] = []
        for field in fields where !order.contains(field.group) { order.append(field.group) }
        return order.map { name in (name, fields.filter { $0.group == name }) }
    }

    public func field(id: String) -> Field? { fields.first { $0.id == id } }

    public static func load(from bundle: Bundle) throws -> ScriptureFields {
        guard let url = bundle.url(forResource: "fields", withExtension: "json") else {
            throw ContentError.missingResource("fields.json")
        }
        return try JSONDecoder().decode(ScriptureFields.self, from: Data(contentsOf: url))
    }

    public static let shared: ScriptureFields = {
        do {
            return try load(from: .module)
        } catch {
            fatalError("RenewedMindKit fields content failed to load: \(error)")
        }
    }()
}
