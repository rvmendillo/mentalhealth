import Foundation

/// Why a file could not be imported as a Daylio backup.
public enum DaylioImportError: Error, Equatable, LocalizedError, Sendable {
    /// Not a zip and not Daylio JSON.
    case notABackup
    /// A zip, but broken, truncated, encrypted, or failing its checksum.
    case unreadableArchive
    /// JSON without the `dayEntries` list.
    case missingEntries

    public var errorDescription: String? {
        switch self {
        case .notABackup: return "This file isn't a Daylio backup. In Daylio, use More › Backup & Restore › Export, then pick the .daylio file."
        case .unreadableArchive: return "This Daylio backup couldn't be read. It may be damaged or incomplete. Try exporting it again."
        case .missingEntries: return "This file has no Daylio mood entries."
        }
    }
}

/// What an imported Daylio backup holds besides mood entries. Stored on `AppData.daylio`.
public struct DaylioSummary: Codable, Equatable, Sendable {
    public var platform: String?
    public var goalCount: Int
    public var goalCheckIns: Int
    public var goalSuccessWeeks: Int
    public var achievementsUnlocked: Int
    public var achievementsTotal: Int
    /// Daylio's own "longest chain" of days in a row, when the backup records it.
    public var longestChain: Int?
    public var importedAt: Date?
    /// Date of the backup's latest entry; a later import replaces this summary only if it is as new or newer.
    public var latestEntry: Date?

    public init(platform: String? = nil, goalCount: Int = 0, goalCheckIns: Int = 0, goalSuccessWeeks: Int = 0,
                achievementsUnlocked: Int = 0, achievementsTotal: Int = 0, longestChain: Int? = nil,
                importedAt: Date? = nil, latestEntry: Date? = nil) {
        self.platform = platform
        self.goalCount = goalCount
        self.goalCheckIns = goalCheckIns
        self.goalSuccessWeeks = goalSuccessWeeks
        self.achievementsUnlocked = achievementsUnlocked
        self.achievementsTotal = achievementsTotal
        self.longestChain = longestChain
        self.importedAt = importedAt
        self.latestEntry = latestEntry
    }

    private enum CodingKeys: String, CodingKey {
        case platform, goalCount, goalCheckIns, goalSuccessWeeks, achievementsUnlocked, achievementsTotal
        case longestChain, importedAt, latestEntry
    }

    /// Lenient: every field is optional on disk.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            platform: try? c.decodeIfPresent(String.self, forKey: .platform),
            goalCount: (try? c.decodeIfPresent(Int.self, forKey: .goalCount)) ?? 0,
            goalCheckIns: (try? c.decodeIfPresent(Int.self, forKey: .goalCheckIns)) ?? 0,
            goalSuccessWeeks: (try? c.decodeIfPresent(Int.self, forKey: .goalSuccessWeeks)) ?? 0,
            achievementsUnlocked: (try? c.decodeIfPresent(Int.self, forKey: .achievementsUnlocked)) ?? 0,
            achievementsTotal: (try? c.decodeIfPresent(Int.self, forKey: .achievementsTotal)) ?? 0,
            longestChain: try? c.decodeIfPresent(Int.self, forKey: .longestChain),
            importedAt: try? c.decodeIfPresent(Date.self, forKey: .importedAt),
            latestEntry: try? c.decodeIfPresent(Date.self, forKey: .latestEntry)
        )
    }
}

/// The result of merging a backup into saved data.
public struct DaylioImportResult: Equatable, Sendable {
    public let added: Int
    public let alreadyImported: Int
    public let skipped: Int
}

/// A parsed Daylio backup. Parsing and mapping run entirely on the device.
public struct DaylioBackup: Sendable {
    public struct Entry: Equatable, Sendable {
        public var year: Int
        /// 0-based, as Daylio stores it (0 = January) on iOS and Android.
        public var month: Int
        public var day: Int
        public var hour: Int
        public var minute: Int
        public var datetime: Int64
        public var moodID: Int
        public var tagIDs: [Int]
        public var note: String
    }

    public var entries: [Entry]
    /// Mood id → mood group (1 best … 5 worst).
    public var moodGroups: [Int: Int]
    /// Activity id → name.
    public var tagNames: [Int: String]
    public var summary: DaylioSummary

    /// Reads a backup file: a zip holding `backup.daylio` (base64 or plain JSON), or that content on its own.
    public static func parse(_ data: Data) throws -> DaylioBackup {
        let payload: Data
        if ZipReader.isZip(data) {
            do {
                let zip = try ZipReader(data: data)
                guard let entry = zip.entry(named: "backup.daylio")
                        ?? zip.entries.first(where: { $0.name.hasSuffix(".daylio") || $0.name.hasSuffix(".json") })
                else { throw DaylioImportError.notABackup }
                payload = try zip.contents(of: entry)
            } catch let error as DaylioImportError {
                throw error
            } catch {
                throw DaylioImportError.unreadableArchive
            }
        } else {
            payload = data
        }
        guard let json = decodeJSON(payload) else { throw DaylioImportError.notABackup }
        return try parse(json: json)
    }

    /// Plain JSON first, then base64-encoded JSON.
    static func decodeJSON(_ data: Data) -> [String: Any]? {
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { return object }
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let decoded = Data(base64Encoded: text, options: .ignoreUnknownCharacters),
              let object = try? JSONSerialization.jsonObject(with: decoded) as? [String: Any] else { return nil }
        return object
    }

    static func parse(json: [String: Any]) throws -> DaylioBackup {
        guard let rawEntries = json["dayEntries"] as? [Any] else { throw DaylioImportError.missingEntries }
        var moodGroups: [Int: Int] = [:]
        for case let mood as [String: Any] in (json["customMoods"] as? [Any]) ?? [] {
            if let id = int(mood["id"]), let group = int(mood["mood_group_id"]) { moodGroups[id] = group }
        }
        var tagNames: [Int: String] = [:]
        for case let tag as [String: Any] in (json["tags"] as? [Any]) ?? [] {
            if let id = int(tag["id"]), let name = tag["name"] as? String { tagNames[id] = name }
        }
        var entries: [Entry] = []
        for case let e as [String: Any] in rawEntries {
            guard let year = int(e["year"]), let month = int(e["month"]), let day = int(e["day"]),
                  let mood = int(e["mood"]) else { continue }
            let title = plainText((e["note_title"] as? String) ?? "")
            let body = plainText((e["note"] as? String) ?? "")
            let note = [title, body].filter { !$0.isEmpty }.joined(separator: "\n")
            entries.append(Entry(year: year, month: month, day: day, hour: int(e["hour"]) ?? 12,
                                 minute: int(e["minute"]) ?? 0, datetime: int64(e["datetime"]) ?? 0, moodID: mood,
                                 tagIDs: ((e["tags"] as? [Any]) ?? []).compactMap(int), note: note))
        }
        let achievements = (json["achievements"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
        let unlocked = achievements.filter { a in
            a.contains { key, value in key.hasSuffix("_UNLOCKED_AT") && (int64(value) ?? 0) > 0 }
        }.count
        let platform = (json["platform"] as? String) ?? ((json["metadata"] as? [String: Any])?["platform"] as? String)
        let summary = DaylioSummary(
            platform: platform,
            goalCount: (json["goals"] as? [Any])?.count ?? 0,
            goalCheckIns: (json["goalEntries"] as? [Any])?.count ?? 0,
            goalSuccessWeeks: (json["goalSuccessWeeks"] as? [Any])?.count ?? 0,
            achievementsUnlocked: unlocked,
            achievementsTotal: achievements.count,
            longestChain: int(json["daysInRowLongestChain"]).flatMap { $0 > 0 ? $0 : nil }
        )
        return DaylioBackup(entries: entries, moodGroups: moodGroups, tagNames: tagNames, summary: summary)
    }

    /// Renewed Mind mood (5 best … 1 worst) for a Daylio mood id, or nil when it can't be mapped.
    public func mood(forMoodID id: Int) -> Int? {
        let group = moodGroups[id] ?? ((1...5).contains(id) ? id : nil)
        guard let group, (1...5).contains(group) else { return nil }
        return 6 - group
    }

    /// Entries whose mood couldn't be mapped or whose date fields are invalid.
    public func skippedCount(calendar: Calendar = .current) -> Int {
        entries.filter { mood(forMoodID: $0.moodID) == nil || date(of: $0, calendar: calendar) == nil }.count
    }

    /// The entry's local date, or nil when a field is out of range or the day doesn't exist (e.g. 31 February).
    func date(of e: Entry, calendar: Calendar) -> Date? {
        guard (0...11).contains(e.month), (1...31).contains(e.day), (0...23).contains(e.hour),
              (0...59).contains(e.minute) else { return nil }
        var parts = DateComponents()
        parts.year = e.year
        parts.month = e.month + 1
        parts.day = e.day
        parts.hour = e.hour
        parts.minute = e.minute
        guard let date = calendar.date(from: parts) else { return nil }
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        guard back.year == e.year, back.month == e.month + 1, back.day == e.day else { return nil }
        return date
    }

    /// Check-ins dated from each entry's own year/month/day/hour/minute in `calendar`.
    /// Ids are `daylio-<datetime ms>-<mood id>`; a backup can hold the same pair twice, so later
    /// copies get `-2`, `-3`… in file order, which keeps ids stable when the same file is imported again.
    public func checkIns(calendar: Calendar = .current) -> [CheckIn] {
        var occurrences: [String: Int] = [:]
        return entries.compactMap { e in
            guard let mood = mood(forMoodID: e.moodID) else { return nil }
            guard let date = date(of: e, calendar: calendar) else { return nil }
            let tags = e.tagIDs.compactMap { tagNames[$0] }
            let base = "daylio-\(e.datetime)-\(e.moodID)"
            let n = (occurrences[base] ?? 0) + 1
            occurrences[base] = n
            return CheckIn(date: date, mood: mood, note: e.note, tags: tags,
                           externalID: n == 1 ? base : "\(base)-\(n)")
        }
        .sorted { $0.date < $1.date }
    }

    /// Adds check-ins not already stored (by external id) and saves the summary.
    @discardableResult
    public func merge(into data: inout AppData, calendar: Calendar = .current, now: Date = Date()) -> DaylioImportResult {
        var seen = Set(data.checkIns.compactMap(\.externalID))
        let incoming = checkIns(calendar: calendar)
        var added = 0
        for checkIn in incoming {
            guard let id = checkIn.externalID, !seen.contains(id) else { continue }
            seen.insert(id)
            data.checkIns.append(checkIn)
            added += 1
        }
        var summary = self.summary
        summary.importedAt = now
        summary.latestEntry = incoming.last?.date
        let stored = data.daylio?.latestEntry
        if data.daylio == nil || stored == nil || (summary.latestEntry ?? .distantPast) >= stored! {
            data.daylio = summary
        }
        return DaylioImportResult(added: added, alreadyImported: incoming.count - added,
                                  skipped: skippedCount(calendar: calendar))
    }

    // MARK: Helpers

    static func int(_ value: Any?) -> Int? {
        if let v = value as? Int { return v }
        if let v = value as? NSNumber { return v.intValue }
        if let v = value as? String { return Int(v) }
        return nil
    }

    static func int64(_ value: Any?) -> Int64? {
        if let v = value as? Int64 { return v }
        if let v = value as? Int { return Int64(v) }
        if let v = value as? NSNumber { return v.int64Value }
        if let v = value as? String { return Int64(v) }
        return nil
    }

    /// Daylio notes may hold simple HTML; keep the words only.
    static func plainText(_ html: String) -> String {
        guard html.contains("<") || html.contains("&") else { return html.trimmingCharacters(in: .whitespacesAndNewlines) }
        var text = html.replacingOccurrences(of: "(?i)<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "</p>", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (entity, char) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: entity, with: char)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension AppData {
    /// Parses a Daylio backup file and merges it. On any error nothing is changed.
    @discardableResult
    public mutating func importDaylio(_ file: Data, calendar: Calendar = .current,
                                      now: Date = Date()) throws -> DaylioImportResult {
        let backup = try DaylioBackup.parse(file)
        return backup.merge(into: &self, calendar: calendar, now: now)
    }

    /// True when any check-in came from Daylio.
    public var hasDaylioEntries: Bool { checkIns.contains(where: \.isFromDaylio) }
}
