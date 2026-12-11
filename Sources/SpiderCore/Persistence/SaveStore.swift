import Foundation

public enum SaveStoreError: Error, Equatable {
    case unsupportedFutureVersion(Int)
    case corrupted
}

/// One migration step: transforms the raw JSON object of version `from` into `from + 1`.
public struct SaveMigration: Sendable {
    public let from: Int
    public let migrate: @Sendable (inout [String: Any]) throws -> Void

    public init(from: Int, migrate: @escaping @Sendable (inout [String: Any]) throws -> Void) {
        self.from = from; self.migrate = migrate
    }
}

/// Local JSON store with atomic writes, rotating backups and schema migrations.
///
/// Layout under `directory`:
///   save.json                 current state
///   Backups/save-<date>.json  last `maxBackups` snapshots (one per launch + daily)
public final class SaveStore {
    public let directory: URL
    public let maxBackups: Int
    private let migrations: [Int: SaveMigration]
    private let fm = FileManager.default

    public var saveURL: URL { directory.appendingPathComponent("save.json") }
    public var backupsURL: URL { directory.appendingPathComponent("Backups", isDirectory: true) }

    /// Registered migrations for released schema versions. Add an entry whenever
    /// `SaveData.currentSchemaVersion` is bumped.
    public static let defaultMigrations: [SaveMigration] = []

    public init(directory: URL, maxBackups: Int = 10, migrations: [SaveMigration] = SaveStore.defaultMigrations) {
        self.directory = directory
        self.maxBackups = maxBackups
        self.migrations = Dictionary(uniqueKeysWithValues: migrations.map { ($0.from, $0) })
    }

    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Aracne", isDirectory: true)
    }

    // ISO 8601 with milliseconds; plain ISO 8601 is still accepted when reading.
    private static func fractionalFormatter() -> ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }

    private static func makeEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        let f = fractionalFormatter()
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer()
            try c.encode(f.string(from: date))
        }
        e.outputFormatting = [.sortedKeys]
        return e
    }

    private static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        let frac = fractionalFormatter()
        let plain = ISO8601DateFormatter()
        d.dateDecodingStrategy = .custom { dec in
            let c = try dec.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = frac.date(from: s) ?? plain.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid date \(s)")
        }
        return d
    }

    // MARK: Load

    /// Loads the save, migrating if needed. Falls back to the newest readable backup when the
    /// main file is corrupted. Returns nil if there is no save at all (first launch).
    public func load() throws -> SaveData? {
        if fm.fileExists(atPath: saveURL.path) {
            do {
                return try decode(Data(contentsOf: saveURL))
            } catch SaveStoreError.unsupportedFutureVersion(let v) {
                throw SaveStoreError.unsupportedFutureVersion(v)
            } catch {
                Log.persistence.error("Main save unreadable (\(error.localizedDescription, privacy: .public)); trying backups")
                // Keep the broken file for inspection instead of overwriting it silently.
                let quarantine = directory.appendingPathComponent("save.corrupted-\(Int(Date().timeIntervalSince1970)).json")
                try? fm.moveItem(at: saveURL, to: quarantine)
            }
        }
        for url in backupFiles().reversed() {
            if let data = try? Data(contentsOf: url), let save = try? decode(data) {
                Log.persistence.notice("Restored from backup \(url.lastPathComponent, privacy: .public)")
                try? write(save)
                return save
            }
        }
        if fm.fileExists(atPath: backupsURL.path), !backupFiles().isEmpty { throw SaveStoreError.corrupted }
        return nil
    }

    func decode(_ data: Data) throws -> SaveData {
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SaveStoreError.corrupted
        }
        var version = object["schemaVersion"] as? Int ?? 0
        if version > SaveData.currentSchemaVersion { throw SaveStoreError.unsupportedFutureVersion(version) }
        if version < SaveData.currentSchemaVersion {
            while version < SaveData.currentSchemaVersion {
                guard let m = migrations[version] else { throw SaveStoreError.corrupted }
                try m.migrate(&object)
                version += 1
                object["schemaVersion"] = version
            }
            Log.persistence.notice("Migrated save to schema \(version)")
            let migrated = try JSONSerialization.data(withJSONObject: object)
            return try SaveStore.makeDecoder().decode(SaveData.self, from: migrated)
        }
        return try SaveStore.makeDecoder().decode(SaveData.self, from: data)
    }

    // MARK: Save

    /// Atomic write: encode → temp file → fsync → rename over the old file.
    public func write(_ save: SaveData) throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        var copy = save
        copy.schemaVersion = SaveData.currentSchemaVersion
        copy.lastSavedAt = Date()
        let data = try SaveStore.makeEncoder().encode(copy)
        try data.write(to: saveURL, options: [.atomic])
    }

    /// Copies the current save into Backups/ and prunes old snapshots.
    public func backup(tag: String? = nil) {
        guard fm.fileExists(atPath: saveURL.path) else { return }
        do {
            try fm.createDirectory(at: backupsURL, withIntermediateDirectories: true)
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyyMMdd-HHmmss"
            let name = "save-\(f.string(from: Date()))\(tag.map { "-\($0)" } ?? "").json"
            let dest = backupsURL.appendingPathComponent(name)
            if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
            try fm.copyItem(at: saveURL, to: dest)
            let files = backupFiles()
            if files.count > maxBackups {
                for url in files.prefix(files.count - maxBackups) { try? fm.removeItem(at: url) }
            }
        } catch {
            Log.persistence.error("Backup failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Backups sorted oldest → newest.
    public func backupFiles() -> [URL] {
        let urls = (try? fm.contentsOfDirectory(at: backupsURL, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Removes every file the app stored (used by "Delete all data").
    public func eraseEverything() throws {
        if fm.fileExists(atPath: directory.path) { try fm.removeItem(at: directory) }
    }
}
