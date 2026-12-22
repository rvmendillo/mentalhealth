import Foundation

/// Builds synthetic Daylio backups for tests and the `-importSampleDaylio` UI-test argument.
/// Holds no real person's data.
public enum DaylioSample {
    public struct Item: Sendable {
        public var date: DateComponents
        /// Daylio mood id (see `moods`).
        public var moodID: Int
        public var tagIDs: [Int]
        public var note: String

        public init(year: Int, month: Int, day: Int, hour: Int = 9, minute: Int = 0, moodID: Int,
                    tagIDs: [Int] = [], note: String = "") {
            self.date = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
            self.moodID = moodID
            self.tagIDs = tagIDs
            self.note = note
        }
    }

    public enum Packaging: Sendable {
        /// Zip with base64 JSON (Daylio iOS, and recent Android).
        case iOS
        /// Zip with plain JSON (older Android).
        case android
        /// The JSON on its own.
        case plainJSON
    }

    /// Mood id → mood group: the five predefined moods plus a custom "calm" (id 6) in group 1.
    public static let moods: [(id: Int, group: Int, name: String)] = [
        (1, 1, ""), (2, 2, ""), (3, 3, ""), (4, 4, ""), (5, 5, ""), (6, 1, "calm"),
    ]
    public static let tags: [(id: Int, name: String)] = [(1, "walk"), (2, "family"), (3, "work"), (4, "reading")]

    /// A Daylio-shaped JSON dictionary. `month` in `items` is 1-based; it is written 0-based like Daylio.
    public static func json(_ items: [Item], goalCheckIns: Int = 0, goalSuccessWeeks: Int = 0,
                            achievementsUnlocked: Int = 0, achievementsLocked: Int = 0,
                            longestChain: Int? = nil, calendar: Calendar = .current) -> [String: Any] {
        let entries: [[String: Any]] = items.map { item in
            let date = calendar.date(from: item.date) ?? Date(timeIntervalSince1970: 0)
            return [
                "year": item.date.year ?? 2000, "month": (item.date.month ?? 1) - 1, "day": item.date.day ?? 1,
                "hour": item.date.hour ?? 0, "minute": item.date.minute ?? 0,
                "datetime": Int64(date.timeIntervalSince1970 * 1000), "timeZoneOffset": -1,
                "mood": item.moodID, "tags": item.tagIDs, "note": item.note, "note_title": "",
                "isFavorite": false, "assets": [Any](), "scaleValues": [Any](),
            ]
        }
        var achievements: [[String: Any]] = []
        for i in 0..<(achievementsUnlocked + achievementsLocked) {
            let name = "AC_SAMPLE_\(i)"
            achievements.append(["name": name, "\(name)_SEEN": i < achievementsUnlocked,
                                 "\(name)_UNLOCKED_AT": i < achievementsUnlocked ? 1_700_000_000_000 + i : 0])
        }
        var json: [String: Any] = [
            "version": 19,
            "platform": "sample",
            "customMoods": moods.map { ["id": $0.id, "mood_group_id": $0.group, "custom_name": $0.name,
                                        "predefined_name_id": $0.name.isEmpty ? $0.id : -1, "state": 0] },
            "tags": tags.map { ["id": $0.id, "name": $0.name, "state": 0] },
            "dayEntries": entries,
            "goals": goalCheckIns > 0 ? [["goal_id": 1, "state": 0]] : [],
            "goalEntries": (0..<goalCheckIns).map { ["id": $0, "goalId": 1] },
            "goalSuccessWeeks": (0..<goalSuccessWeeks).map { ["goal_id": 1, "week": $0 + 1, "year": 2026] },
            "achievements": achievements,
        ]
        if let longestChain { json["daysInRowLongestChain"] = longestChain }
        return json
    }

    /// A backup file's bytes.
    public static func backup(_ json: [String: Any], packaging: Packaging = .iOS) -> Data {
        let raw = (try? JSONSerialization.data(withJSONObject: json)) ?? Data()
        switch packaging {
        case .plainJSON: return raw
        case .android: return storedZip(name: "backup.daylio", contents: raw)
        case .iOS: return storedZip(name: "backup.daylio", contents: Data(raw.base64EncodedString().utf8))
        }
    }

    /// The backup imported by `-importSampleDaylio`: 60 days ending yesterday, with a known pattern.
    public static func standard(now: Date = Date(), calendar: Calendar = .current) -> Data {
        var items: [Item] = []
        let today = calendar.startOfDay(for: now)
        for offset in 1...60 {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let p = calendar.dateComponents([.year, .month, .day], from: day)
            let moodID = [1, 2, 2, 3, 6, 2, 4][offset % 7]
            let tagIDs = offset % 2 == 0 ? [1] : [3]
            items.append(Item(year: p.year!, month: p.month!, day: p.day!, hour: offset % 3 == 0 ? 20 : 9,
                              minute: 15, moodID: moodID, tagIDs: offset % 5 == 0 ? tagIDs + [2] : tagIDs))
        }
        return backup(json(items, goalCheckIns: 12, goalSuccessWeeks: 3, achievementsUnlocked: 4,
                           achievementsLocked: 2, longestChain: 60, calendar: calendar))
    }

    /// A zip archive with one stored (uncompressed) entry.
    public static func storedZip(name: String, contents: Data) -> Data {
        let bytes = [UInt8](contents)
        let nameBytes = [UInt8](name.utf8)
        let crc = CRC32.checksum(bytes)
        var out: [UInt8] = []
        func u16(_ v: Int) { out += [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
        func u32(_ v: UInt32) { out += [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8(v >> 24)] }
        // Local file header
        u32(0x0403_4B50); u16(20); u16(0); u16(0); u16(0); u16(0)
        u32(crc); u32(UInt32(bytes.count)); u32(UInt32(bytes.count)); u16(nameBytes.count); u16(0)
        out += nameBytes
        out += bytes
        let cdOffset = out.count
        // Central directory
        u32(0x0201_4B50); u16(20); u16(20); u16(0); u16(0); u16(0); u16(0)
        u32(crc); u32(UInt32(bytes.count)); u32(UInt32(bytes.count)); u16(nameBytes.count); u16(0); u16(0)
        u16(0); u16(0); u32(0); u32(0)
        out += nameBytes
        let cdSize = out.count - cdOffset
        // End of central directory
        u32(0x0605_4B50); u16(0); u16(0); u16(1); u16(1); u32(UInt32(cdSize)); u32(UInt32(cdOffset)); u16(0)
        return Data(out)
    }
}
