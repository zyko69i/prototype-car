import Foundation
import CryptoKit

enum LocalMediaStoreError: LocalizedError {
    case invalidPath
    case fileTooLarge

    var errorDescription: String? {
        switch self {
        case .invalidPath: return "Chemin de fichier local invalide."
        case .fileTooLarge: return "Le fichier dépasse la limite de 25 Mo."
        }
    }
}

enum LocalMediaStore {
    static let maximumFileSize = 25 * 1024 * 1024

    static func save(_ data: Data, fileExtension: String) throws -> (path: String, checksum: String) {
        guard data.count <= maximumFileSize else { throw LocalMediaStoreError.fileTooLarge }
        let safeExtension = fileExtension.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let filename = UUID().uuidString + (safeExtension.isEmpty ? "" : ".\(safeExtension)")
        let relativePath = "Media/\(filename)"
        let destination = try fileURL(for: relativePath)
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try data.write(to: destination, options: .atomic)
        let checksum = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return (relativePath, checksum)
    }

    static func load(_ relativePath: String) throws -> Data {
        try Data(contentsOf: fileURL(for: relativePath))
    }

    static func remove(_ relativePath: String) throws {
        let url = try fileURL(for: relativePath)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    static func allFiles() throws -> [(path: String, data: Data)] {
        let support = try FileManager.default.url(for: .applicationSupportDirectory,
                                                  in: .userDomainMask,
                                                  appropriateFor: nil,
                                                  create: true)
        let mediaDirectory = support.appendingPathComponent("Media", isDirectory: true)
        guard FileManager.default.fileExists(atPath: mediaDirectory.path) else { return [] }
        let urls = try FileManager.default.contentsOfDirectory(at: mediaDirectory,
                                                               includingPropertiesForKeys: [.isRegularFileKey],
                                                               options: [.skipsHiddenFiles])
        return try urls.filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .map { url in
                ("Media/\(url.lastPathComponent)", try Data(contentsOf: url))
            }
    }

    static func restoreFiles(_ files: [(path: String, data: Data)]) throws {
        let manager = FileManager.default
        let support = try manager.url(for: .applicationSupportDirectory,
                                      in: .userDomainMask,
                                      appropriateFor: nil,
                                      create: true)
        let staging = support.appendingPathComponent("Media.restore-\(UUID().uuidString)", isDirectory: true)
        let current = support.appendingPathComponent("Media", isDirectory: true)
        let previous = support.appendingPathComponent("Media.previous-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            for file in files {
                guard file.path.hasPrefix("Media/"), !file.path.contains(".."),
                      !file.path.hasPrefix("/") else { throw LocalMediaStoreError.invalidPath }
                let relative = String(file.path.dropFirst("Media/".count))
                guard !relative.isEmpty else { throw LocalMediaStoreError.invalidPath }
                let destination = staging.appendingPathComponent(relative)
                try manager.createDirectory(at: destination.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
                try file.data.write(to: destination, options: .atomic)
            }
            let hadCurrent = manager.fileExists(atPath: current.path)
            if hadCurrent { try manager.moveItem(at: current, to: previous) }
            do {
                try manager.moveItem(at: staging, to: current)
            } catch {
                if hadCurrent { try? manager.moveItem(at: previous, to: current) }
                throw error
            }
            if manager.fileExists(atPath: previous.path) {
                try? manager.removeItem(at: previous)
            }
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
    }

    private static func fileURL(for relativePath: String) throws -> URL {
        guard relativePath.hasPrefix("Media/"),
              !relativePath.contains(".."),
              !relativePath.hasPrefix("/") else {
            throw LocalMediaStoreError.invalidPath
        }
        let support = try FileManager.default.url(for: .applicationSupportDirectory,
                                                  in: .userDomainMask,
                                                  appropriateFor: nil,
                                                  create: true)
        return support.appendingPathComponent(relativePath).standardizedFileURL
    }
}
