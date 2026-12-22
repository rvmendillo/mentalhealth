import Foundation

/// Seals and opens the saved file's bytes. The app supplies one built on `DataVault` (story 2).
public protocol DataCipher: Sendable {
    /// The plain JSON, sealed as a v1 record (`{"v":1,"iv","data"}`).
    func seal(_ plain: Data) throws -> Data
    /// A v1 record's bytes, opened to the plain JSON.
    func open(_ record: Data) throws -> Data
}

/// Why sealed data did not open.
public enum DataCipherError: Error, Equatable, Sendable {
    /// The key cannot be used right now (Face ID cancelled or failed, Keychain locked). The file is left alone.
    case unavailable
    /// The file or the wrapped key cannot be opened with a valid key.
    case damaged
}

/// The saved file when it is encrypted: AES-GCM ciphertext followed by its 16-byte tag (WebCrypto layout), base64.
public struct SealedRecord: Codable, Equatable, Sendable {
    public let v: Int
    public let iv: String
    public let data: String

    public init(v: Int = 1, iv: String, data: String) {
        self.v = v
        self.iv = iv
        self.data = data
    }

    /// The record in `bytes`, or nil when they are not a v1 record (for example plain `AppData` JSON).
    public static func read(_ bytes: Data) -> SealedRecord? {
        guard let record = try? JSONDecoder().decode(SealedRecord.self, from: bytes), record.v == 1 else { return nil }
        return record
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// True when `bytes` have the shape of a sealed record (`v`, `iv`, `data`) of any version.
    public static func looksSealed(_ bytes: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { return false }
        return object["v"] != nil && object["iv"] != nil && object["data"] != nil
    }
}

/// Saves and loads `AppData` as a single file on the device: sealed with `cipher` when one is set,
/// plain JSON otherwise. A plain file from an earlier version is read and sealed on the next save.
public final class DataStore: @unchecked Sendable {
    public let fileURL: URL
    private let lock = NSLock()
    private var _cipher: DataCipher?
    /// True after a load found a sealed file it could not open for now; saving is refused so the file is kept.
    private var lockedOut = false

    /// The cipher used to seal on save and open on load.
    public var cipher: DataCipher? {
        get { lock.lock(); defer { lock.unlock() }; return _cipher }
        set { lock.lock(); defer { lock.unlock() }; _cipher = newValue }
    }

    public enum LoadOutcome: Equatable, Sendable {
        case loaded
        case fresh
        /// The file could not be read; it was moved aside to `backupURL` and a fresh store started.
        case recoveredFromCorruption(backupURL: URL)
        /// The file is sealed and its key cannot be used right now. Nothing was moved or changed.
        case locked
    }

    public init(fileURL: URL, cipher: DataCipher? = nil) {
        self.fileURL = fileURL
        self._cipher = cipher
    }

    /// The default location: Application Support/RenewedMind/data.json
    public static func defaultURL() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        return base.appendingPathComponent("RenewedMind", isDirectory: true)
            .appendingPathComponent("data.json", isDirectory: false)
    }

    /// Storage encoder. Dates use Foundation's native reference-date encoding so they round-trip exactly.
    public static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .deferredToDate
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        return decoder
    }

    public func load() -> (AppData, LoadOutcome) {
        lock.lock()
        defer { lock.unlock() }
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else { return (AppData(), .fresh) }
        do {
            var data = try Data(contentsOf: fileURL)
            if SealedRecord.looksSealed(data) {
                // A record this version cannot read, or no key yet: keep the file as it is.
                guard SealedRecord.read(data) != nil, let cipher = _cipher else {
                    lockedOut = true
                    return (AppData(), .locked)
                }
                do {
                    data = try cipher.open(data)
                } catch DataCipherError.damaged {
                    throw DataCipherError.damaged
                } catch {
                    // Face ID cancelled, or any other error than a damaged file: keep the file.
                    lockedOut = true
                    return (AppData(), .locked)
                }
            }
            let decoded = try Self.makeDecoder().decode(AppData.self, from: data)
            lockedOut = false
            return (decoded, .loaded)
        } catch {
            lockedOut = false
            let stamp = Int(Date().timeIntervalSince1970)
            let backup = fileURL.deletingLastPathComponent()
                .appendingPathComponent("data.unreadable-\(stamp).json")
            try? fm.moveItem(at: fileURL, to: backup)
            return (AppData(), .recoveredFromCorruption(backupURL: backup))
        }
    }

    public func save(_ appData: AppData) throws {
        let plain = try Self.makeEncoder().encode(appData)
        lock.lock()
        defer { lock.unlock() }
        // A sealed file that could not be opened is never overwritten.
        guard !lockedOut else { throw DataCipherError.unavailable }
        let data = try _cipher?.seal(plain) ?? plain
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        #if os(iOS)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: fileURL, options: [.atomic])
        #endif
    }

    /// Refuses every save until a successful load or `deleteAll()` (for example when no key could be made).
    public func refuseSaves() {
        lock.lock()
        defer { lock.unlock() }
        lockedOut = true
    }

    /// Permanently removes the data file.
    public func deleteAll() throws {
        lock.lock()
        defer { lock.unlock() }
        lockedOut = false
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
    }

    /// Human-readable export of everything stored.
    public static func exportJSON(_ appData: AppData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(appData)
    }
}
