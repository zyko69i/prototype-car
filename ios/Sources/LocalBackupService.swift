import Foundation
import CryptoKit

enum LocalBackupError: LocalizedError {
    case invalidManifest
    case unsupportedVersion
    case missingDatabase
    case missingMedia(String)
    case unexpectedFile(String)
    case checksumMismatch(String)

    var errorDescription: String? {
        switch self {
        case .invalidManifest: return "Le manifeste de sauvegarde est invalide."
        case .unsupportedVersion: return "Cette version de sauvegarde n'est pas prise en charge."
        case .missingDatabase: return "La base SQLite est absente de la sauvegarde."
        case .missingMedia(let path): return "Un média référencé est absent : \(path)"
        case .unexpectedFile(let path): return "Fichier inattendu dans la sauvegarde : \(path)"
        case .checksumMismatch(let path): return "L'empreinte du fichier ne correspond pas : \(path)"
        }
    }
}

private struct BackupMediaEntry: Codable {
    let path: String
    let size: Int
    let sha256: String
}

private struct BackupManifest: Codable {
    let formatVersion: Int
    let createdAt: String
    let databaseSHA256: String
    let mediaFiles: [BackupMediaEntry]
}

enum LocalBackupService {
    static func create(database: SQLiteStore) throws -> Data {
        let databaseData = try database.snapshotData()
        let media = try LocalMediaStore.allFiles()
        let mediaEntries = media.map {
            BackupMediaEntry(path: $0.path, size: $0.data.count, sha256: checksum($0.data))
        }
        let manifest = BackupManifest(formatVersion: 1,
                                      createdAt: ISO8601DateFormatter().string(from: Date()),
                                      databaseSHA256: checksum(databaseData),
                                      mediaFiles: mediaEntries)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let manifestData = try encoder.encode(manifest)

        var entries = [
            SimpleZIPArchive.Entry(name: "database.sqlite", data: databaseData),
            SimpleZIPArchive.Entry(name: "manifest.json", data: manifestData)
        ]
        entries.append(contentsOf: media.map {
            SimpleZIPArchive.Entry(name: $0.path, data: $0.data)
        })
        let archive = try SimpleZIPArchive.create(entries: entries)
        let verified = try SimpleZIPArchive.read(archive)
        guard verified["database.sqlite"] == databaseData,
              verified["manifest.json"] == manifestData,
              verified.count == entries.count else {
            throw SimpleZIPError.checksumMismatch
        }
        return archive
    }

    static func restore(_ archiveData: Data, database: SQLiteStore) throws {
        let files = try SimpleZIPArchive.read(archiveData)
        guard let databaseData = files["database.sqlite"] else {
            throw LocalBackupError.missingDatabase
        }
        guard let manifestData = files["manifest.json"],
              let manifest = try? JSONDecoder().decode(BackupManifest.self, from: manifestData) else {
            throw LocalBackupError.invalidManifest
        }
        guard manifest.formatVersion == 1 else { throw LocalBackupError.unsupportedVersion }
        guard checksum(databaseData) == manifest.databaseSHA256 else {
            throw LocalBackupError.checksumMismatch("database.sqlite")
        }

        var mediaByPath: [String: BackupMediaEntry] = [:]
        for item in manifest.mediaFiles {
            guard mediaByPath[item.path] == nil else { throw LocalBackupError.invalidManifest }
            mediaByPath[item.path] = item
        }
        var mediaFiles: [(path: String, data: Data)] = []
        for (path, metadata) in mediaByPath {
            guard path.hasPrefix("Media/"), !path.contains("..") else {
                throw SimpleZIPError.unsafePath
            }
            guard let data = files[path] else { throw LocalBackupError.missingMedia(path) }
            guard data.count == metadata.size, checksum(data) == metadata.sha256 else {
                throw LocalBackupError.checksumMismatch(path)
            }
            mediaFiles.append((path, data))
        }
        for path in files.keys where path != "database.sqlite" && path != "manifest.json" {
            guard mediaByPath[path] != nil else { throw LocalBackupError.unexpectedFile(path) }
        }

        let previousMedia = try LocalMediaStore.allFiles()
        let previousDatabase = try database.snapshotData()
        try LocalMediaStore.restoreFiles(mediaFiles)
        do {
            try database.restoreSnapshot(databaseData)
        } catch {
            try? database.restoreSnapshot(previousDatabase)
            try? LocalMediaStore.restoreFiles(previousMedia)
            throw error
        }
    }

    private static func checksum(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
