import Foundation

enum SimpleZIPError: LocalizedError {
    case invalidArchive
    case unsupportedCompression
    case unsafePath
    case archiveTooLarge
    case checksumMismatch

    var errorDescription: String? {
        switch self {
        case .invalidArchive: return "L'archive ZIP est invalide ou incomplète."
        case .unsupportedCompression: return "Cette archive utilise une compression non prise en charge."
        case .unsafePath: return "L'archive contient un chemin de fichier interdit."
        case .archiveTooLarge: return "L'archive dépasse les limites de sécurité."
        case .checksumMismatch: return "L'empreinte d'un fichier de l'archive ne correspond pas."
        }
    }
}

enum SimpleZIPArchive {
    struct Entry {
        let name: String
        let data: Data
    }

    static let maximumArchiveSize = 512 * 1024 * 1024
    static let maximumExpandedSize = 512 * 1024 * 1024
    static let maximumEntrySize = 128 * 1024 * 1024
    static let maximumEntries = 10_000

    static func create(entries: [Entry]) throws -> Data {
        guard !entries.isEmpty, entries.count <= maximumEntries, entries.count <= Int(UInt16.max) else {
            throw SimpleZIPError.archiveTooLarge
        }
        var output = Data()
        var centralDirectory = Data()
        var totalExpanded = 0

        for entry in entries {
            guard isSafePath(entry.name) else { throw SimpleZIPError.unsafePath }
            let name = Data(entry.name.utf8)
            guard name.count <= Int(UInt16.max), entry.data.count <= maximumEntrySize,
                  entry.data.count <= Int(UInt32.max),
                  totalExpanded <= maximumExpandedSize - entry.data.count else {
                throw SimpleZIPError.archiveTooLarge
            }
            totalExpanded += entry.data.count
            let size = UInt32(entry.data.count)
            let checksum = crc32(entry.data)
            let localOffset = UInt32(output.count)

            output.appendLE(UInt32(0x04034b50))
            output.appendLE(UInt16(20))
            output.appendLE(UInt16(0x0800))
            output.appendLE(UInt16(0))
            output.appendLE(UInt16(0))
            output.appendLE(UInt16(0x0021))
            output.appendLE(checksum)
            output.appendLE(size)
            output.appendLE(size)
            output.appendLE(UInt16(name.count))
            output.appendLE(UInt16(0))
            output.append(name)
            output.append(entry.data)

            centralDirectory.appendLE(UInt32(0x02014b50))
            centralDirectory.appendLE(UInt16(20))
            centralDirectory.appendLE(UInt16(20))
            centralDirectory.appendLE(UInt16(0x0800))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt16(0x0021))
            centralDirectory.appendLE(checksum)
            centralDirectory.appendLE(size)
            centralDirectory.appendLE(size)
            centralDirectory.appendLE(UInt16(name.count))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt16(0))
            centralDirectory.appendLE(UInt32(0))
            centralDirectory.appendLE(localOffset)
            centralDirectory.append(name)

            guard output.count <= maximumArchiveSize,
                  centralDirectory.count <= Int(UInt32.max) else {
                throw SimpleZIPError.archiveTooLarge
            }
        }

        let centralOffset = UInt32(output.count)
        let centralSize = UInt32(centralDirectory.count)
        output.append(centralDirectory)
        output.appendLE(UInt32(0x06054b50))
        output.appendLE(UInt16(0))
        output.appendLE(UInt16(0))
        output.appendLE(UInt16(entries.count))
        output.appendLE(UInt16(entries.count))
        output.appendLE(centralSize)
        output.appendLE(centralOffset)
        output.appendLE(UInt16(0))
        guard output.count <= maximumArchiveSize else { throw SimpleZIPError.archiveTooLarge }
        return output
    }

    static func read(_ data: Data) throws -> [String: Data] {
        guard data.count <= maximumArchiveSize, data.count >= 22 else {
            throw SimpleZIPError.archiveTooLarge
        }
        let lowerBound = max(0, data.count - 65_557)
        var endOffset: Int?
        for offset in stride(from: data.count - 22, through: lowerBound, by: -1) {
            if data.readLE(UInt32.self, at: offset) == 0x06054b50 {
                endOffset = offset
                break
            }
        }
        guard let end = endOffset,
              data.readLE(UInt16.self, at: end + 4) == 0,
              data.readLE(UInt16.self, at: end + 6) == 0,
              let entriesOnDisk = data.readLE(UInt16.self, at: end + 8),
              let entryCountRaw = data.readLE(UInt16.self, at: end + 10),
              entriesOnDisk == entryCountRaw,
              let centralSizeRaw = data.readLE(UInt32.self, at: end + 12),
              let centralOffsetRaw = data.readLE(UInt32.self, at: end + 16),
              let commentLength = data.readLE(UInt16.self, at: end + 20),
              end + 22 + Int(commentLength) == data.count else {
            throw SimpleZIPError.invalidArchive
        }
        let entryCount = Int(entryCountRaw)
        let centralSize = Int(centralSizeRaw)
        var cursor = Int(centralOffsetRaw)
        guard entryCount > 0, entryCount <= maximumEntries,
              cursor >= 0, cursor + centralSize <= end else {
            throw SimpleZIPError.invalidArchive
        }

        var files: [String: Data] = [:]
        var totalExpanded = 0
        for _ in 0..<entryCount {
            guard data.readLE(UInt32.self, at: cursor) == 0x02014b50,
                  let flags = data.readLE(UInt16.self, at: cursor + 8),
                  let method = data.readLE(UInt16.self, at: cursor + 10),
                  let checksum = data.readLE(UInt32.self, at: cursor + 16),
                  let compressedSizeRaw = data.readLE(UInt32.self, at: cursor + 20),
                  let expandedSizeRaw = data.readLE(UInt32.self, at: cursor + 24),
                  let nameLengthRaw = data.readLE(UInt16.self, at: cursor + 28),
                  let extraLengthRaw = data.readLE(UInt16.self, at: cursor + 30),
                  let commentLengthRaw = data.readLE(UInt16.self, at: cursor + 32),
                  let localOffsetRaw = data.readLE(UInt32.self, at: cursor + 42) else {
                throw SimpleZIPError.invalidArchive
            }
            let nameLength = Int(nameLengthRaw)
            let extraLength = Int(extraLengthRaw)
            let commentLength = Int(commentLengthRaw)
            let nameStart = cursor + 46
            guard nameStart + nameLength + extraLength + commentLength <= data.count,
                  let name = String(data: data[nameStart..<(nameStart + nameLength)], encoding: .utf8),
                  isSafePath(name), !files.keys.contains(name) else {
                throw SimpleZIPError.unsafePath
            }
            guard flags == 0x0800, method == 0 else {
                throw SimpleZIPError.unsupportedCompression
            }
            let compressedSize = Int(compressedSizeRaw)
            let expandedSize = Int(expandedSizeRaw)
            guard compressedSize == expandedSize, expandedSize <= maximumEntrySize,
                  totalExpanded <= maximumExpandedSize - expandedSize else {
                throw SimpleZIPError.archiveTooLarge
            }

            let localOffset = Int(localOffsetRaw)
            guard data.readLE(UInt32.self, at: localOffset) == 0x04034b50,
                  let localFlags = data.readLE(UInt16.self, at: localOffset + 6),
                  let localMethod = data.readLE(UInt16.self, at: localOffset + 8),
                  let localChecksum = data.readLE(UInt32.self, at: localOffset + 14),
                  let localCompressedSize = data.readLE(UInt32.self, at: localOffset + 18),
                  let localExpandedSize = data.readLE(UInt32.self, at: localOffset + 22),
                  let localNameLength = data.readLE(UInt16.self, at: localOffset + 26),
                  let localExtraLength = data.readLE(UInt16.self, at: localOffset + 28),
                  Int(localNameLength) == nameLength,
                  localFlags == flags, localMethod == method,
                  localChecksum == checksum, localCompressedSize == compressedSizeRaw,
                  localExpandedSize == expandedSizeRaw else {
                throw SimpleZIPError.invalidArchive
            }
            let localNameStart = localOffset + 30
            guard let localName = String(data: data[localNameStart..<(localNameStart + nameLength)], encoding: .utf8),
                  localName == name else {
                throw SimpleZIPError.invalidArchive
            }
            let payloadStart = localOffset + 30 + Int(localNameLength) + Int(localExtraLength)
            guard payloadStart >= 0, payloadStart + compressedSize <= data.count else {
                throw SimpleZIPError.invalidArchive
            }
            let payload = Data(data[payloadStart..<(payloadStart + compressedSize)])
            guard crc32(payload) == checksum else { throw SimpleZIPError.checksumMismatch }
            files[name] = payload
            totalExpanded += expandedSize
            cursor = nameStart + nameLength + extraLength + commentLength
        }
        guard cursor == Int(centralOffsetRaw) + centralSize else {
            throw SimpleZIPError.invalidArchive
        }
        return files
    }

    private static func isSafePath(_ path: String) -> Bool {
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\"),
              !path.contains(":"), !components.contains(".."), !components.contains("."),
              !components.contains(where: { $0.isEmpty }) else {
            return false
        }
        return true
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1
            }
        }
        return crc ^ 0xffffffff
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { append(contentsOf: $0) }
    }

    func readLE<T: FixedWidthInteger>(_ type: T.Type, at offset: Int) -> T? {
        guard offset >= 0, offset + MemoryLayout<T>.size <= count else { return nil }
        return withUnsafeBytes { rawBuffer in
            rawBuffer.loadUnaligned(fromByteOffset: offset, as: T.self).littleEndian
        }
    }
}
