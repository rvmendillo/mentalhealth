import Foundation

/// A spoken sequence of affirmations for daily listening.
public struct PlaylistItem: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable { case intro, affirmation, verse, closing }
    public let id: String
    public let kind: Kind
    /// Text to speak.
    public let text: String
    /// Text to show while speaking.
    public let display: String
    public let affirmationID: String?
    /// Silence after speaking, for the words to settle.
    public let pauseAfter: TimeInterval
}

public struct AffirmationPlaylist: Equatable, Sendable, Identifiable {
    public enum Kind: String, CaseIterable, Sendable, Identifiable {
        case morning, identity, peace, strength, evening

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .morning: return "Morning: new mercies"
            case .identity: return "Who I am in Christ"
            case .peace: return "Peace for anxious moments"
            case .strength: return "Strength for hard days"
            case .evening: return "Evening rest"
            }
        }

        public var symbol: String {
            switch self {
            case .morning: return "sunrise"
            case .identity: return "person.crop.circle.badge.checkmark"
            case .peace: return "leaf"
            case .strength: return "mountain.2"
            case .evening: return "moon.stars"
            }
        }

        var themes: [Theme] {
            switch self {
            case .morning: return [.renewal, .joy, .gratitude, .purpose, .hope]
            case .identity: return [.identity, .love, .forgiveness]
            case .peace: return [.peace, .courage, .comfort]
            case .strength: return [.strength, .courage, .hope, .healing]
            case .evening: return [.rest, .peace, .gratitude, .love]
            }
        }

        var intro: String {
            switch self {
            case .morning: return "Good morning. Take a slow breath. These words are anchored in Scripture, and their strength comes from Christ, not from us."
            case .identity: return "Let's rest in what Almighty God says is true about you. Breathe slowly, and let each word land."
            case .peace: return "You are not alone in this moment. Breathe in slowly, and breathe out longer. Let Almighty God's peace stand guard."
            case .strength: return "When your strength runs out, His does not. Listen, and receive."
            case .evening: return "The day is done. Hand it to Almighty God. Let your body grow heavy and your breathing slow."
            }
        }

        var closing: String {
            switch self {
            case .evening: return "I will lie down and sleep in peace. Amen."
            default: return "May Almighty God, the God of hope, fill you with joy and peace. Amen."
            }
        }
    }

    public let kind: Kind
    public let items: [PlaylistItem]
    public var id: String { kind.rawValue }

    /// Approximate listening time, assuming about 2.4 spoken words per second.
    public var estimatedDuration: TimeInterval {
        items.reduce(0) { total, item in
            let words = item.text.split(whereSeparator: { $0 == " " }).count
            return total + Double(words) / 2.4 + item.pauseAfter
        }
    }

    /// Builds a playlist. The selection rotates daily so repeated listening stays fresh,
    /// and the morning playlist always begins with today's affirmation.
    public static func make(_ kind: Kind, count: Int = 8, includeVerses: Bool = true,
                            library: ContentLibrary, date: Date = Date(),
                            calendar: Calendar = .current) -> AffirmationPlaylist {
        let pool = kind.themes.flatMap { library.affirmations(for: $0) }
        var chosen: [Affirmation] = []
        if kind == .morning {
            chosen.append(library.dailyAffirmation(for: date, calendar: calendar))
        }
        let day = ContentLibrary.dayNumber(for: date, calendar: calendar)
        let rotated = pool.isEmpty ? [] : (0..<pool.count).map { pool[(($0 + day * 3) % pool.count + pool.count) % pool.count] }
        for a in rotated where chosen.count < max(1, count) && !chosen.contains(a) {
            chosen.append(a)
        }
        var items: [PlaylistItem] = [PlaylistItem(id: "intro", kind: .intro, text: kind.intro, display: kind.intro,
                                                  affirmationID: nil, pauseAfter: 3)]
        for a in chosen {
            items.append(PlaylistItem(id: "a-\(a.id)", kind: .affirmation, text: a.affirmation, display: a.affirmation,
                                      affirmationID: a.id, pauseAfter: includeVerses ? 1.5 : 4))
            if includeVerses {
                items.append(PlaylistItem(id: "v-\(a.id)", kind: .verse, text: "\(spokenReference(a.reference)). \(a.verse.replacingOccurrences(of: "LORD", with: "Lord"))",
                                          display: "“\(a.verse)” — \(a.reference)", affirmationID: a.id, pauseAfter: 4))
            }
        }
        items.append(PlaylistItem(id: "closing", kind: .closing, text: kind.closing, display: kind.closing,
                                  affirmationID: nil, pauseAfter: 0))
        return AffirmationPlaylist(kind: kind, items: items)
    }

    /// "Romans 12:2" → "Romans 12, verse 2"; "Lamentations 3:22–23" → "Lamentations 3, verses 22 to 23".
    public static func spokenReference(_ reference: String) -> String {
        guard let colon = reference.lastIndex(of: ":") else { return reference }
        let head = reference[..<colon]
        let verses = reference[reference.index(after: colon)...]
        if let dash = verses.firstIndex(where: { $0 == "–" || $0 == "-" }) {
            return "\(head), verses \(verses[..<dash]) to \(verses[verses.index(after: dash)...])"
        }
        return "\(head), verse \(verses)"
    }
}
