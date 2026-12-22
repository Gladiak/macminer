import Foundation

/// Il file di salvataggio (anche per export/import).
public struct SaveFile: Codable, Sendable {
    public static let appName = "MacMiner"
    public static let currentVersion = 3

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
        case .notJSON: "Il file non è un JSON leggibile."
        case .notMacMiner: "Il file non è un salvataggio di MacMiner."
        case .newerVersion(let v): "Il file viene da una versione più recente (v\(v)). Aggiorna l'app per importarlo."
        case .missingData(let what): "Il file è incompleto (manca \(what))."
        case .tampered: "Il file è stato modificato o è danneggiato (checksum non valido)."
        case .invalidValues: "Il file contiene valori non validi."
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

    /// Checksum FNV-1a 64 bit della forma canonica dello stato.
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
        // Le date nel file sono al secondo: normalizziamo prima del checksum.
        var s = state
        s.lastSaved = Date(timeIntervalSince1970: s.lastSaved.timeIntervalSince1970.rounded(.down))
        s.createdAt = Date(timeIntervalSince1970: s.createdAt.timeIntervalSince1970.rounded(.down))
        let file = SaveFile(app: SaveFile.appName, version: SaveFile.currentVersion,
                            savedAt: Date(timeIntervalSince1970: savedAt.timeIntervalSince1970.rounded(.down)),
                            state: s, checksum: checksum(of: s))
        return try makeEncoder(pretty: true).encode(file)
    }

    /// Legge e valida un file. Non modifica nulla.
    public static func decode(_ data: Data) -> Result<SaveFile, SaveError> {
        guard let any = try? JSONSerialization.jsonObject(with: data), let obj = any as? [String: Any] else {
            return .failure(.notJSON)
        }
        guard let app = obj["app"] as? String, app.lowercased() == SaveFile.appName.lowercased() else {
            return .failure(.notMacMiner)
        }
        guard let version = obj["version"] as? Int else { return .failure(.missingData("la versione")) }
        if version > SaveFile.currentVersion { return .failure(.newerVersion(version)) }
        guard obj["state"] is [String: Any] else { return .failure(.missingData("lo stato di gioco")) }
        var file: SaveFile
        do {
            file = try makeDecoder().decode(SaveFile.self, from: data)
        } catch DecodingError.keyNotFound(let key, _) {
            return .failure(.missingData("il campo \"\(key.stringValue)\""))
        } catch {
            return .failure(.invalidValues)
        }
        guard file.checksum == checksum(of: file.state) else { return .failure(.tampered) }
        file.state = migrate(file.state, from: version)
        file.version = SaveFile.currentVersion
        file.checksum = checksum(of: file.state)
        let s = file.state
        guard s.depth >= 0, s.maxDepth >= s.depth, s.purchases >= 0, s.playTime >= 0,
              s.levels.values.allSatisfy({ $0 >= 0 }) else {
            return .failure(.invalidValues)
        }
        return .success(file)
    }

    /// Migrazioni dei salvataggi di versioni precedenti, applicate dopo il controllo del checksum.
    /// - v1 → v2: danno e HP scalati ×100, quindi anche il danno sullo strato corrente e i pixel totali.
    /// - v2 → v3: economia a due monete (vedi sotto).
    static func migrate(_ state: GameState, from version: Int) -> GameState {
        var s = state
        if version < 2 {
            s.layerDamage = s.layerDamage * 100
            s.totalPixels = s.totalPixels * 100
        }
        if version < 3 {
            // Nuova economia a due monete: livelli, gemme e record restano; i pixel spendibili
            // partono da zero. Se con i livelli attuali lo strato corrente fosse troppo duro
            // (HP ricalcolati), si risale finché uno strato si rompe in circa 10 s.
            s.layerDamage = .zero
            s.contracts = []
            let dps = Effects.damagePerSwing(pickaxe: s.level(.pickaxe)) * Effects.drillMultiplier(s.level(.drill))
                * Effects.swingsPerSecond(squad: s.level(.squad))
            while s.depth > 0 && Balance.hp(depth: s.depth) > dps * 10 { s.depth -= 1 }
        }
        return s
    }
}

/// Lettura/scrittura su disco: salvataggio principale e backup.
public struct SaveStore: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    public static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("MacMiner", isDirectory: true)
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

    /// Copia di sicurezza (prima di import e reset). Tiene gli ultimi 10.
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
