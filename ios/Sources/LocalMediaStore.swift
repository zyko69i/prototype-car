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
