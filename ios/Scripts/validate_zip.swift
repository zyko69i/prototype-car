import Foundation

@main
struct ZIPArchiveValidation {
    static func main() throws {
        let entries = [
            SimpleZIPArchive.Entry(name: "database.sqlite", data: Data("sqlite snapshot".utf8)),
            SimpleZIPArchive.Entry(name: "manifest.json", data: Data("{\"formatVersion\":1}".utf8)),
            SimpleZIPArchive.Entry(name: "Media/photo.jpg", data: Data([0, 1, 2, 3, 250, 255]))
        ]
        let archive = try SimpleZIPArchive.create(entries: entries)
        let restored = try SimpleZIPArchive.read(archive)
        guard restored["database.sqlite"] == entries[0].data,
              restored["manifest.json"] == entries[1].data,
              restored["Media/photo.jpg"] == entries[2].data,
              restored.count == entries.count else {
            fatalError("ZIP round-trip mismatch")
        }

        var corrupted = archive
        corrupted[35] ^= 0xff
        do {
            _ = try SimpleZIPArchive.read(corrupted)
            fatalError("Corrupt archive was accepted")
        } catch SimpleZIPError.checksumMismatch {
            // Expected integrity failure.
        }

        do {
            _ = try SimpleZIPArchive.create(entries: [
                SimpleZIPArchive.Entry(name: "../escape.txt", data: Data("blocked".utf8))
            ])
            fatalError("Unsafe path was accepted")
        } catch SimpleZIPError.unsafePath {
            // Expected path validation failure.
        }

        print("Local ZIP archive tests passed: round-trip, CRC32 and path traversal protection.")
    }
}
