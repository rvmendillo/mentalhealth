import Foundation

/// One message in the conversation with the companion.
public struct ChatMessage: Codable, Hashable, Sendable, Identifiable {
    public enum Role: String, Codable, Sendable { case user, companion }

    public var id: UUID
    public var date: Date
    public var role: Role
    public var text: String
    /// A verified affirmation the companion pointed to, shown as a Scripture card.
    public var affirmationID: String?
    /// A practice the companion suggested.
    public var practiceID: String?
    /// True when the message raised a safety concern, so the app shows crisis resources.
    public var showsCrisisResources: Bool
    public var source: ReframeSource?

    public init(id: UUID = UUID(), date: Date = Date(), role: Role, text: String, affirmationID: String? = nil,
                practiceID: String? = nil, showsCrisisResources: Bool = false, source: ReframeSource? = nil) {
        self.id = id
        self.date = date
        self.role = role
        self.text = text
        self.affirmationID = affirmationID
        self.practiceID = practiceID
        self.showsCrisisResources = showsCrisisResources
        self.source = source
    }

    private enum CodingKeys: String, CodingKey {
        case id, date, role, text, affirmationID, practiceID, showsCrisisResources, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        role = try c.decodeIfPresent(Role.self, forKey: .role) ?? .user
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        affirmationID = try c.decodeIfPresent(String.self, forKey: .affirmationID)
        practiceID = try c.decodeIfPresent(String.self, forKey: .practiceID)
        showsCrisisResources = try c.decodeIfPresent(Bool.self, forKey: .showsCrisisResources) ?? false
        source = try c.decodeIfPresent(ReframeSource.self, forKey: .source)
    }
}
