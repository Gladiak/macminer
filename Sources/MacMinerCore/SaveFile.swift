import Foundation

/// The save file (also used for export/import).
public struct SaveFile: Codable, Sendable {
    public static let appName = "MacMiner"
    public static let currentVersion = 12

    public var app: String
    public var version: Int
    public var savedAt: Date
    public var state: GameState
    public var checksum: String
}

public enum SaveError: LocalizedError, Equatable {
    case notJSON
    case notMacMiner
    case newerVersion(Int)
    case missingData(String)
    case tampered
    case invalidValues

    public var errorDescription: String? {
        switch self {
        case .notJSON: "The file is not readable JSON."
        case .notMacMiner: "The file is not a MacMiner save."
        case .newerVersion(let v): "The file comes from a newer version (v\(v)). Update the app to import it."
        case .missingData(let what): "The file is incomplete (missing \(what))."
        case .tampered: "The file has been modified or is corrupted (invalid checksum)."
        case .invalidValues: "The file contains invalid values."
        }
    }
}

public enum SaveCodec {
    static func makeEncoder(pretty: Bool) -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = pretty ? [.sortedKeys, .prettyPrinted] : [.sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }

    static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    /// 64-bit FNV-1a checksum of the state's canonical form.
    public static func checksum(of state: GameState) -> String {
        let data = (try? makeEncoder(pretty: false).encode(state)) ?? Data()
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        for b in data {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01B3
        }
        return String(h, radix: 16)
    }

    public static func encode(_ state: GameState, savedAt: Date = Date()) throws -> Data {
        // Dates in the file have one-second precision: normalize before the checksum.
        var s = state
        s.lastSaved = Date(timeIntervalSince1970: s.lastSaved.timeIntervalSince1970.rounded(.down))
        s.createdAt = Date(timeIntervalSince1970: s.createdAt.timeIntervalSince1970.rounded(.down))
        let file = SaveFile(app: SaveFile.appName, version: SaveFile.currentVersion,
                            savedAt: Date(timeIntervalSince1970: savedAt.timeIntervalSince1970.rounded(.down)),
                            state: s, checksum: checksum(of: s))
        return try makeEncoder(pretty: true).encode(file)
    }

    /// Reads and validates a file. Changes nothing.
    public static func decode(_ data: Data) -> Result<SaveFile, SaveError> {
        guard let any = try? JSONSerialization.jsonObject(with: data), let obj = any as? [String: Any] else {
            return .failure(.notJSON)
        }
        guard let app = obj["app"] as? String, app.lowercased() == SaveFile.appName.lowercased() else {
            return .failure(.notMacMiner)
        }
        guard let version = obj["version"] as? Int else { return .failure(.missingData("the version")) }
        if version > SaveFile.currentVersion { return .failure(.newerVersion(version)) }
        guard obj["state"] is [String: Any] else { return .failure(.missingData("the game state")) }
        var file: SaveFile
        do {
            file = try makeDecoder().decode(SaveFile.self, from: data)
        } catch DecodingError.keyNotFound(let key, _) {
            return .failure(.missingData("the field \"\(key.stringValue)\""))
        } catch {
            return .failure(.invalidValues)
        }
        guard file.checksum == checksum(of: file.state) else { return .failure(.tampered) }
        file.state = migrate(file.state, from: version)
        file.version = SaveFile.currentVersion
        file.checksum = checksum(of: file.state)
        let s = file.state
        guard s.depth >= 0, s.maxDepth >= s.depth, s.purchases >= 0, s.playTime >= 0, s.lode >= 0,
              s.levels.values.allSatisfy({ $0 >= 0 }) else {
            return .failure(.invalidValues)
        }
        return .success(file)
    }

    /// Migrations for saves from older versions, applied after the checksum check.
    /// - v1 → v2: damage and HP scaled ×100, so the damage on the current layer and total pixels too.
    /// - v2 → v3: two-currency economy (see below).
    static func migrate(_ state: GameState, from version: Int) -> GameState {
        var s = state
        if version < 2 {
            s.layerDamage = s.layerDamage * 100
            s.totalPixels = s.totalPixels * 100
        }
        if version < 3 {
            // New two-currency economy: levels, gems and records are kept; spendable pixels
            // start from zero. If the current layer is too hard for the current levels
            // (recomputed HP), climb back up until a layer breaks in about 10 s.
            s.layerDamage = .zero
            s.contracts = []
            let dps = Effects.damagePerSwing(pickaxe: s.level(.pickaxe)) * Effects.drillMultiplier(s.level(.drill))
                * Effects.swingsPerSecond(squad: s.level(.squad))
            while s.depth > 0 && Balance.hp(depth: s.depth) > dps * 10 { s.depth -= 1 }
        }
        return s
    }
}

/// Disk read/write: main save and backups.
public struct SaveStore: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    /// The player's game, or a separate one for development builds (Xcode, `swift run`, dev tools), so that trying
    /// something never touches the real save. The development game starts as a copy of the real one, which is only read.
    public static func standard(
        development: Bool, base: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    ) -> SaveStore {
        let real = SaveStore(directory: base.appendingPathComponent("MacMiner", isDirectory: true))
        guard development else { return real }
        let dev = SaveStore(directory: base.appendingPathComponent("MacMiner Dev", isDirectory: true))
        let fm = FileManager.default
        if !fm.fileExists(atPath: dev.saveURL.path), fm.fileExists(atPath: real.saveURL.path) {
            try? fm.createDirectory(at: dev.directory, withIntermediateDirectories: true)
            try? fm.copyItem(at: real.saveURL, to: dev.saveURL)
        }
        return dev
    }

    public var saveURL: URL { directory.appendingPathComponent("save.json") }
    public var backupDirectory: URL { directory.appendingPathComponent("backups", isDirectory: true) }

    public func load() -> Result<GameState, SaveError>? {
        guard let data = try? Data(contentsOf: saveURL) else { return nil }
        return SaveCodec.decode(data).map(\.state)
    }

    public func save(_ state: GameState) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try SaveCodec.encode(state).write(to: saveURL, options: .atomic)
    }

    /// Safety copy (before import and reset). Keeps the latest 10.
    @discardableResult
    public func backup(_ state: GameState, reason: String, now: Date = Date()) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let url = backupDirectory.appendingPathComponent("save-\(f.string(from: now))-\(reason).json")
        try SaveCodec.encode(state, savedAt: now).write(to: url, options: .atomic)
        let files = (try? fm.contentsOfDirectory(at: backupDirectory, includingPropertiesForKeys: nil)) ?? []
        for old in files.filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(10) {
            try? fm.removeItem(at: old)
        }
        return url
    }
}
