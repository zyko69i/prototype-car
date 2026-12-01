import Foundation
import SQLite3

struct Vehicle: Identifiable {
    let id: Int
    let publicID: String
    let make: String
    let model: String
    let year: Int?
    let registration: String
    let vin: String
    let mileage: Int?
    let fuel: String
    let status: String
}

enum StoreError: LocalizedError {
    case open(String)
    case statement(String)
    case execute(String)
    case missingSchema

    var errorDescription: String? {
        switch self {
        case .open(let message): return "Ouverture SQLite : \(message)"
        case .statement(let message): return "Requête SQLite : \(message)"
        case .execute(let message): return "Écriture SQLite : \(message)"
        case .missingSchema: return "Le fichier schema.sql est absent de l’application."
        }
    }
}

final class SQLiteStore {
    static let unavailable = SQLiteStore(unavailable: true)
    private var connection: OpaquePointer?

    private init(unavailable: Bool) {}

    init() throws {
        let manager = FileManager.default
        let support = try manager.url(for: .applicationSupportDirectory,
                                      in: .userDomainMask,
                                      appropriateFor: nil,
                                      create: true)
        try manager.createDirectory(at: support, withIntermediateDirectories: true)
        let databaseURL = support.appendingPathComponent("magasin-pieces-auto.sqlite")
        guard sqlite3_open(databaseURL.path, &connection) == SQLITE_OK else {
            let message = connection.map { String(cString: sqlite3_errmsg($0)) } ?? "inconnue"
            throw StoreError.open(message)
        }
        sqlite3_busy_timeout(connection, 5_000)
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA journal_mode = WAL;")
        try installSchemaIfNeeded()
    }

    deinit {
        sqlite3_close(connection)
    }

    private func installSchemaIfNeeded() throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        let check = "SELECT name FROM sqlite_master WHERE type='table' AND name='vehicles';"
        guard sqlite3_prepare_v2(db, check, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        let exists = sqlite3_step(statement) == SQLITE_ROW
        sqlite3_finalize(statement)
        guard !exists else { return }
        guard let schemaURL = Bundle.main.url(forResource: "schema", withExtension: "sql") else {
            throw StoreError.missingSchema
        }
        let sql = try String(contentsOf: schemaURL, encoding: .utf8)
        try execute(sql)
    }

    private func execute(_ sql: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var errorMessage: UnsafeMutablePointer<CChar>?
        guard sqlite3_exec(db, sql, nil, nil, &errorMessage) == SQLITE_OK else {
            let message = errorMessage.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(errorMessage)
            throw StoreError.execute(message)
        }
    }

    func fetchVehicles() throws -> [Vehicle] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT v.id, v.public_id, COALESCE(mk.name,''), COALESCE(md.name,''),
               v.year, COALESCE(v.registration,''), COALESCE(v.vin,''),
               v.mileage, COALESCE(v.fuel,''), v.status
        FROM vehicles v
        LEFT JOIN vehicle_makes mk ON mk.id = v.make_id
        LEFT JOIN vehicle_models md ON md.id = v.model_id
        ORDER BY v.created_at DESC, v.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [Vehicle] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(Vehicle(
                id: Int(sqlite3_column_int(statement, 0)),
                publicID: columnText(statement, 1),
                make: columnText(statement, 2),
                model: columnText(statement, 3),
                year: sqlite3_column_type(statement, 4) == SQLITE_NULL ? nil : Int(sqlite3_column_int(statement, 4)),
                registration: columnText(statement, 5),
                vin: columnText(statement, 6),
                mileage: sqlite3_column_type(statement, 7) == SQLITE_NULL ? nil : Int(sqlite3_column_int(statement, 7)),
                fuel: columnText(statement, 8),
                status: columnText(statement, 9)
            ))
        }
        return rows
    }

    func insertVehicle(make: String, model: String, year: Int?, registration: String,
                       vin: String, mileage: Int?, fuel: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try run("INSERT OR IGNORE INTO vehicle_makes(name) VALUES (?);", values: [.text(make)])
            let makeID = try scalarID("SELECT id FROM vehicle_makes WHERE name = ?;", value: make)
            try run("INSERT OR IGNORE INTO vehicle_models(make_id,name) VALUES (?,?);",
                    values: [.integer(makeID), .text(model)])
            let modelID = try scalarID("SELECT id FROM vehicle_models WHERE make_id = ? AND name = ?;",
                                       values: [.integer(makeID), .text(model)])
            try run("""
                INSERT INTO vehicles(public_id,make_id,model_id,year,registration,vin,mileage,fuel,status)
                VALUES (?,?,?,?,?,?,?,?, 'en_stock');
                """, values: [
                    .text(UUID().uuidString), .integer(makeID), .integer(modelID),
                    year.map(SQLValue.integer) ?? .null,
                    registration.isEmpty ? .null : .text(registration),
                    vin.isEmpty ? .null : .text(vin),
                    mileage.map(SQLValue.integer) ?? .null,
                    fuel.isEmpty ? .null : .text(fuel)
                ])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
        _ = db
    }

    private enum SQLValue {
        case text(String), integer(Int), null
    }

    private func run(_ sql: String, values: [SQLValue]) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        bind(values, to: statement)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw StoreError.execute(String(cString: sqlite3_errmsg(db)))
        }
    }

    private func scalarID(_ sql: String, value: String) throws -> Int {
        try scalarID(sql, values: [.text(value)])
    }

    private func scalarID(_ sql: String, values: [SQLValue]) throws -> Int {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        bind(values, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else {
            throw StoreError.execute("Identifiant introuvable.")
        }
        return Int(sqlite3_column_int(statement, 0))
    }

    private func bind(_ values: [SQLValue], to statement: OpaquePointer?) {
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() {
            let position = Int32(index + 1)
            switch value {
            case .text(let string):
                string.withCString { pointer in
                    sqlite3_bind_text(statement, position, pointer, -1, transient)
                }
            case .integer(let number):
                sqlite3_bind_int64(statement, position, sqlite3_int64(number))
            case .null:
                sqlite3_bind_null(statement, position)
            }
        }
    }

    private func columnText(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let value = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: value)
    }
}
