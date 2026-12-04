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

struct SupplierRecord: Identifiable {
    let id: Int
    let name: String
    let contactName: String
    let email: String
    let phone: String
    let address: String
    let notes: String
}

struct CustomerRecord: Identifiable {
    let id: Int
    let name: String
    let email: String
    let phone: String
    let billingAddress: String
    let notes: String
}

struct VehiclePurchaseRecord: Identifiable {
    let id: Int
    let vehicleLabel: String
    let sellerName: String
    let purchaseDate: String
    let purchasePriceCents: Int
    let transportCostCents: Int
    let otherCostsCents: Int
    let totalCostCents: Int
}

struct ProductRecord: Identifiable {
    let id: Int
    let name: String
    let category: String
    let brand: String
    let reference: String
    let description: String
}

struct StockLocationRecord: Identifiable {
    let id: Int
    let code: String
    let name: String
}

struct StockUnitRecord: Identifiable {
    let id: Int
    let publicID: String
    let productName: String
    let sourceVehicleLabel: String
    let condition: String
    let salePriceCents: Int
    let status: String
    let locationLabel: String
}

struct WreckRecord: Identifiable {
    let id: Int
    let vehicleID: Int
    let vehicleLabel: String
    let status: String
    let openedAt: String
    let notes: String
}

struct DismantlingOperationRecord: Identifiable {
    let id: Int
    let operationType: String
    let description: String
    let performedAt: String
}

struct SalesOrderRecord: Identifiable {
    let id: Int
    let orderNumber: String
    let customerName: String
    let orderDate: String
    let status: String
    let totalAmountCents: Int
    let paidAmountCents: Int
    let balanceCents: Int
    let itemDescription: String
}

struct PaymentRecord: Identifiable {
    let id: Int
    let amountCents: Int
    let method: String
    let paidAt: String
    let reference: String
}

struct SupplierOrderRecord: Identifiable {
    let id: Int
    let orderNumber: String
    let supplierName: String
    let productName: String
    let itemID: Int
    let quantityOrdered: Int
    let quantityReceived: Int
    let unitCostCents: Int
    let status: String
    let orderedAt: String
}

struct ReturnRecord: Identifiable {
    let id: Int
    let reason: String
    let condition: String
    let status: String
    let createdAt: String
    let refundCents: Int
}

struct MediaAttachmentRecord: Identifiable {
    let id: Int
    let storagePath: String
    let mimeType: String
    let fileSize: Int
    let checksum: String
    let purpose: String
}

struct CompatibilityRecord: Identifiable {
    let id: Int
    let makeName: String
    let modelName: String
    let generationName: String
    let yearFrom: Int?
    let yearTo: Int?
    let fuel: String
    let engineCode: String
    let displacement: String
    let notes: String
}

struct SearchResultRecord: Identifiable {
    let entityType: String
    let entityID: Int
    let title: String
    let subtitle: String

    var id: String { "\(entityType):\(entityID)" }
}

struct DashboardMetrics {
    let vehicleCount: Int
    let availableStockCount: Int
    let orderCount: Int
    let openWreckCount: Int
    let collectedCents: Int
    let outstandingCents: Int
    let stockValueCents: Int
    let vehicleAcquisitionCostCents: Int

    static let empty = DashboardMetrics(vehicleCount: 0, availableStockCount: 0, orderCount: 0,
                                        openWreckCount: 0, collectedCents: 0, outstandingCents: 0,
                                        stockValueCents: 0, vehicleAcquisitionCostCents: 0)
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
        try ensureSupplierProvenanceColumn()
    }


    func snapshotData() throws -> Data {
        guard let source = connection else { throw StoreError.open("connexion fermée") }
        let destinationURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("magasin-backup-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: destinationURL) }
        var destination: OpaquePointer?
        guard sqlite3_open(destinationURL.path, &destination) == SQLITE_OK, let destination else {
            throw StoreError.open("création de la copie SQLite impossible")
        }
        let backup = sqlite3_backup_init(destination, "main", source, "main")
        guard let backup else {
            let message = String(cString: sqlite3_errmsg(destination))
            sqlite3_close(destination)
            throw StoreError.execute("Initialisation de la sauvegarde SQLite : \(message)")
        }
        let stepResult = sqlite3_backup_step(backup, -1)
        let finishResult = sqlite3_backup_finish(backup)
        let closeResult = sqlite3_close(destination)
        guard stepResult == SQLITE_DONE, finishResult == SQLITE_OK, closeResult == SQLITE_OK else {
            throw StoreError.execute("La copie SQLite n'a pas pu être finalisée.")
        }
        return try Data(contentsOf: destinationURL)
    }

    func restoreSnapshot(_ data: Data) throws {
        guard let destination = connection else { throw StoreError.open("connexion fermée") }
        let sourceURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("magasin-restore-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        try data.write(to: sourceURL, options: .atomic)
        var source: OpaquePointer?
        guard sqlite3_open_v2(sourceURL.path, &source, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              let source else {
            throw StoreError.open("La base contenue dans la sauvegarde ne peut pas être ouverte.")
        }
        defer { sqlite3_close(source) }
        try validateDatabase(source)
        let backup = sqlite3_backup_init(destination, "main", source, "main")
        guard let backup else {
            throw StoreError.execute("Initialisation de la restauration SQLite impossible.")
        }
        let stepResult = sqlite3_backup_step(backup, -1)
        let finishResult = sqlite3_backup_finish(backup)
        guard stepResult == SQLITE_DONE, finishResult == SQLITE_OK else {
            throw StoreError.execute("La restauration SQLite n'a pas pu être finalisée.")
        }
        try execute("PRAGMA foreign_keys = ON;")
        try ensureSupplierProvenanceColumn()
    }

    private func validateDatabase(_ db: OpaquePointer) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA integrity_check;", -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement("Contrôle d'intégrité SQLite impossible.")
        }
        let integrityOK = sqlite3_step(statement) == SQLITE_ROW && columnText(statement, 0) == "ok"
        sqlite3_finalize(statement)
        guard integrityOK else { throw StoreError.execute("La base de sauvegarde est corrompue.") }

        guard sqlite3_prepare_v2(db, "PRAGMA foreign_key_check;", -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement("Contrôle des relations SQLite impossible.")
        }
        let hasForeignKeyError = sqlite3_step(statement) == SQLITE_ROW
        sqlite3_finalize(statement)
        guard !hasForeignKeyError else { throw StoreError.execute("La sauvegarde contient des relations invalides.") }

        let required = ["vehicles", "part_products", "part_units", "orders", "payments", "suppliers", "customers"]
        for table in required {
            var check: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?;", -1, &check, nil) == SQLITE_OK else {
                throw StoreError.statement("Vérification du schéma de sauvegarde impossible.")
            }
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            table.withCString { sqlite3_bind_text(check, 1, $0, -1, transient) }
            let exists = sqlite3_step(check) == SQLITE_ROW
            sqlite3_finalize(check)
            guard exists else { throw StoreError.execute("La sauvegarde ne contient pas la table obligatoire \(table).") }
        }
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


    private func ensureSupplierProvenanceColumn() throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(part_units);", -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        var exists = false
        while sqlite3_step(statement) == SQLITE_ROW {
            if columnText(statement, 1) == "source_supplier_order_item_id" { exists = true }
        }
        sqlite3_finalize(statement)
        if !exists {
            try execute("ALTER TABLE part_units ADD COLUMN source_supplier_order_item_id INTEGER REFERENCES supplier_order_items(id);")
        }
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


    func fetchSuppliers() throws -> [SupplierRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = "SELECT id,name,COALESCE(contact_name,''),COALESCE(email,''),COALESCE(phone,''),COALESCE(address,''),COALESCE(notes,'') FROM suppliers ORDER BY name COLLATE NOCASE;"
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [SupplierRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(SupplierRecord(id: Int(sqlite3_column_int(statement, 0)),
                                       name: columnText(statement, 1), contactName: columnText(statement, 2),
                                       email: columnText(statement, 3), phone: columnText(statement, 4),
                                       address: columnText(statement, 5), notes: columnText(statement, 6)))
        }
        return rows
    }

    func insertSupplier(name: String, contactName: String, email: String, phone: String,
                        address: String, notes: String) throws {
        try run("""
            INSERT INTO suppliers(name,contact_name,email,phone,address,notes)
            VALUES (?,?,?,?,?,?);
            """, values: [.text(name), optional(contactName), optional(email), optional(phone),
                           optional(address), optional(notes)])
        try run("""
            INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
            VALUES ('create','supplier',CAST(last_insert_rowid() AS TEXT),?);
            """, values: [.text(auditJSON(["name": name]))])
    }

    func fetchCustomers() throws -> [CustomerRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = "SELECT id,name,COALESCE(email,''),COALESCE(phone,''),COALESCE(billing_address,''),COALESCE(notes,'') FROM customers ORDER BY name COLLATE NOCASE;"
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [CustomerRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(CustomerRecord(id: Int(sqlite3_column_int(statement, 0)),
                                       name: columnText(statement, 1), email: columnText(statement, 2),
                                       phone: columnText(statement, 3), billingAddress: columnText(statement, 4),
                                       notes: columnText(statement, 5)))
        }
        return rows
    }

    func insertCustomer(name: String, email: String, phone: String,
                        billingAddress: String, notes: String) throws {
        try run("""
            INSERT INTO customers(name,email,phone,billing_address,notes)
            VALUES (?,?,?,?,?);
            """, values: [.text(name), optional(email), optional(phone), optional(billingAddress), optional(notes)])
        try run("""
            INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
            VALUES ('create','customer',CAST(last_insert_rowid() AS TEXT),?);
            """, values: [.text("{\"name\":\"\(name)\"}")])
    }

    func fetchVehiclePurchases() throws -> [VehiclePurchaseRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT p.id, TRIM(COALESCE(mk.name,'') || ' ' || COALESCE(md.name,'')),
               COALESCE(p.seller_name,''), COALESCE(p.purchase_date,''),
               p.purchase_price_cents, p.transport_cost_cents, p.other_costs_cents
        FROM vehicle_purchases p
        JOIN vehicles v ON v.id = p.vehicle_id
        LEFT JOIN vehicle_makes mk ON mk.id = v.make_id
        LEFT JOIN vehicle_models md ON md.id = v.model_id
        ORDER BY p.purchase_date DESC, p.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [VehiclePurchaseRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let purchase = Int(sqlite3_column_int64(statement, 4))
            let transport = Int(sqlite3_column_int64(statement, 5))
            let other = Int(sqlite3_column_int64(statement, 6))
            rows.append(VehiclePurchaseRecord(id: Int(sqlite3_column_int(statement, 0)),
                                              vehicleLabel: columnText(statement, 1),
                                              sellerName: columnText(statement, 2),
                                              purchaseDate: columnText(statement, 3),
                                              purchasePriceCents: purchase,
                                              transportCostCents: transport,
                                              otherCostsCents: other,
                                              totalCostCents: purchase + transport + other))
        }
        return rows
    }

    func insertVehiclePurchase(vehicleID: Int, sellerName: String, purchaseDate: String,
                               purchasePriceCents: Int, transportCostCents: Int,
                               otherCostsCents: Int, notes: String) throws {
        guard purchasePriceCents >= 0, transportCostCents >= 0, otherCostsCents >= 0 else {
            throw StoreError.execute("Les montants ne peuvent pas être négatifs.")
        }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try run("""
                INSERT INTO vehicle_purchases(vehicle_id,seller_name,purchase_date,purchase_price_cents,
                                              transport_cost_cents,other_costs_cents,notes)
                VALUES (?,?,?,?,?,?,?);
                """, values: [.integer(vehicleID), optional(sellerName), .text(purchaseDate),
                               .integer(purchasePriceCents), .integer(transportCostCents),
                               .integer(otherCostsCents), optional(notes)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','vehicle_purchase',CAST(last_insert_rowid() AS TEXT),?);
                """, values: [.text(auditJSON(["vehicle_id": vehicleID, "total_cost_cents": purchasePriceCents + transportCostCents + otherCostsCents]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }


    func fetchProducts() throws -> [ProductRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT p.id,p.name,COALESCE(c.name,''),COALESCE(p.brand,''),COALESCE(p.reference,''),COALESCE(p.description,'')
        FROM part_products p LEFT JOIN categories c ON c.id=p.category_id
        ORDER BY p.name COLLATE NOCASE;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [ProductRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(ProductRecord(id: Int(sqlite3_column_int(statement, 0)),
                                      name: columnText(statement, 1), category: columnText(statement, 2),
                                      brand: columnText(statement, 3), reference: columnText(statement, 4),
                                      description: columnText(statement, 5)))
        }
        return rows
    }

    func insertProduct(name: String, category: String, brand: String,
                       reference: String, description: String) throws {
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let categoryValue = category.trimmingCharacters(in: .whitespacesAndNewlines)
            var categoryID: Int?
            if !categoryValue.isEmpty {
                try run("INSERT OR IGNORE INTO categories(name) VALUES (?);", values: [.text(categoryValue)])
                categoryID = try scalarID("SELECT id FROM categories WHERE name=?;", value: categoryValue)
            }
            try run("""
                INSERT INTO part_products(name,category_id,brand,reference,description)
                VALUES (?,?,?,?,?);
                """, values: [.text(name), categoryID.map(SQLValue.integer) ?? .null,
                               optional(brand), optional(reference), optional(description)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','part_product',CAST(last_insert_rowid() AS TEXT),?);
                """, values: [.text(auditJSON(["name": name, "category": categoryValue]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func fetchStockLocations() throws -> [StockLocationRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        let sql = "SELECT id,code,name FROM stock_locations ORDER BY code COLLATE NOCASE;"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [StockLocationRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(StockLocationRecord(id: Int(sqlite3_column_int(statement, 0)),
                                            code: columnText(statement, 1), name: columnText(statement, 2)))
        }
        return rows
    }

    func fetchStockUnits() throws -> [StockUnitRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT u.id,u.public_id,p.name,TRIM(COALESCE(mk.name,'') || ' ' || COALESCE(md.name,'')),
               COALESCE(u.condition,''),u.sale_price_cents,u.status,
               COALESCE(l.code || ' · ' || l.name,'Non rangé')
        FROM part_units u
        JOIN part_products p ON p.id=u.product_id
        LEFT JOIN vehicles v ON v.id=u.source_vehicle_id
        LEFT JOIN vehicle_makes mk ON mk.id=v.make_id
        LEFT JOIN vehicle_models md ON md.id=v.model_id
        LEFT JOIN stock_locations l ON l.id=u.location_id
        ORDER BY u.created_at DESC,u.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [StockUnitRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(StockUnitRecord(id: Int(sqlite3_column_int(statement, 0)),
                                        publicID: columnText(statement, 1), productName: columnText(statement, 2),
                                        sourceVehicleLabel: columnText(statement, 3), condition: columnText(statement, 4),
                                        salePriceCents: Int(sqlite3_column_int64(statement, 5)),
                                        status: columnText(statement, 6), locationLabel: columnText(statement, 7)))
        }
        return rows
    }

    func insertStockUnit(productID: Int, sourceVehicleID: Int?, sourceSupplierOrderItemID: Int?,
                         condition: String, salePriceCents: Int, locationID: Int?) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        guard salePriceCents >= 0 else { throw StoreError.execute("Le prix ne peut pas être négatif.") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try run("""
                INSERT INTO part_units(public_id,product_id,source_vehicle_id,source_supplier_order_item_id,
                                       condition,sale_price_cents,status,location_id)
                VALUES (?,?,?,?,?,?,'disponible',?);
                """, values: [.text(UUID().uuidString), .integer(productID),
                               sourceVehicleID.map(SQLValue.integer) ?? .null,
                               sourceSupplierOrderItemID.map(SQLValue.integer) ?? .null,
                               optional(condition), .integer(salePriceCents),
                               locationID.map(SQLValue.integer) ?? .null])
            let unitID = Int(sqlite3_last_insert_rowid(db))
            if let locationID {
                try run("""
                    INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
                    VALUES (?,NULL,?,'entree','Création de l’unité de stock');
                    """, values: [.integer(unitID), .integer(locationID)])
            }
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','part_unit',?,?);
                """, values: [.text(String(unitID)),
                               .text(auditJSON(["product_id": productID, "sale_price_cents": salePriceCents]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }



    func fetchSalesOrders() throws -> [SalesOrderRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT o.id,o.order_number,COALESCE(c.name,''),o.order_date,o.status,o.total_amount_cents,
               COALESCE((SELECT SUM(amount_cents) FROM payments p WHERE p.order_id=o.id AND p.status='valide'),0),
               COALESCE((SELECT GROUP_CONCAT(description, ', ') FROM order_items i WHERE i.order_id=o.id),'')
        FROM orders o LEFT JOIN customers c ON c.id=o.customer_id
        ORDER BY o.order_date DESC,o.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [SalesOrderRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let total = Int(sqlite3_column_int64(statement, 5))
            let paid = Int(sqlite3_column_int64(statement, 6))
            rows.append(SalesOrderRecord(id: Int(sqlite3_column_int(statement, 0)),
                                         orderNumber: columnText(statement, 1),
                                         customerName: columnText(statement, 2),
                                         orderDate: columnText(statement, 3),
                                         status: columnText(statement, 4),
                                         totalAmountCents: total, paidAmountCents: paid,
                                         balanceCents: max(0, total - paid),
                                         itemDescription: columnText(statement, 7)))
        }
        return rows
    }

    func insertSalesOrder(customerID: Int, stockUnitID: Int,
                          discountCents: Int, notes: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let unitStatus = try scalarText("SELECT status FROM part_units WHERE id=?;", values: [.integer(stockUnitID)])
            guard unitStatus == "disponible" else {
                throw StoreError.execute("Cette pièce n'est plus disponible. Actualisez le stock.")
            }
            let unitPrice = try scalarID("SELECT sale_price_cents FROM part_units WHERE id=?;", values: [.integer(stockUnitID)])
            guard discountCents >= 0, discountCents <= unitPrice else {
                throw StoreError.execute("La remise doit être comprise entre zéro et le prix de la pièce.")
            }
            let productName = try scalarText("""
                SELECT p.name FROM part_units u JOIN part_products p ON p.id=u.product_id WHERE u.id=?;
                """, values: [.integer(stockUnitID)])
            let locationID = try scalarID("SELECT COALESCE(location_id,0) FROM part_units WHERE id=?;", values: [.integer(stockUnitID)])
            let total = unitPrice - discountCents
            let orderNumber = "VTE-" + String(UUID().uuidString.prefix(8)).uppercased()
            try run("""
                INSERT INTO orders(order_number,customer_id,status,total_amount_cents,notes)
                VALUES (?,?, 'a_preparer', ?,?);
                """, values: [.text(orderNumber), .integer(customerID), .integer(total), optional(notes)])
            let orderID = Int(sqlite3_last_insert_rowid(db))
            try run("""
                INSERT INTO order_items(order_id,part_unit_id,description,quantity,unit_price_cents,discount_cents)
                VALUES (?,?,?,1,?,?);
                """, values: [.integer(orderID), .integer(stockUnitID), .text(productName),
                               .integer(unitPrice), .integer(discountCents)])
            try run("UPDATE part_units SET status='reserve' WHERE id=? AND status='disponible';",
                    values: [.integer(stockUnitID)])
            guard sqlite3_changes(db) == 1 else {
                throw StoreError.execute("La pièce vient d'être réservée par une autre opération.")
            }
            let movementLocation = locationID == 0 ? SQLValue.null : SQLValue.integer(locationID)
            try run("""
                INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
                VALUES (?,?,?,'reservation',?);
                """, values: [.integer(stockUnitID), movementLocation, movementLocation,
                               .text("Réservation pour la commande \(orderNumber)")])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','order',?,?);
                """, values: [.text(String(orderID)),
                               .text(auditJSON(["order_number": orderNumber, "stock_unit_id": stockUnitID,
                                                "total_amount_cents": total]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }








    func fetchCompatibilities(productID: Int) throws -> [CompatibilityRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT pc.id,mk.name,md.name,g.name,g.year_from,g.year_to,
               COALESCE(e.fuel,''),COALESCE(e.engine_code,''),COALESCE(e.displacement,''),COALESCE(pc.notes,'')
        FROM part_compatibilities pc
        JOIN vehicle_generations g ON g.id=pc.vehicle_generation_id
        JOIN vehicle_models md ON md.id=g.model_id
        JOIN vehicle_makes mk ON mk.id=md.make_id
        LEFT JOIN engine_variants e ON e.id=pc.engine_variant_id
        WHERE pc.product_id=?
        ORDER BY mk.name,md.name,g.year_from,e.engine_code;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, sqlite3_int64(productID))
        var rows: [CompatibilityRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let from = sqlite3_column_type(statement, 4) == SQLITE_NULL ? nil : Int(sqlite3_column_int(statement, 4))
            let to = sqlite3_column_type(statement, 5) == SQLITE_NULL ? nil : Int(sqlite3_column_int(statement, 5))
            rows.append(CompatibilityRecord(id: Int(sqlite3_column_int(statement, 0)),
                                            makeName: columnText(statement, 1), modelName: columnText(statement, 2),
                                            generationName: columnText(statement, 3), yearFrom: from, yearTo: to,
                                            fuel: columnText(statement, 6), engineCode: columnText(statement, 7),
                                            displacement: columnText(statement, 8), notes: columnText(statement, 9)))
        }
        return rows
    }

    func insertCompatibility(productID: Int, makeName: String, modelName: String,
                             generationName: String, yearFrom: Int?, yearTo: Int?,
                             fuel: String, engineCode: String, displacement: String, notes: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try run("INSERT OR IGNORE INTO vehicle_makes(name) VALUES (?);", values: [.text(makeName)])
            let makeID = try scalarID("SELECT id FROM vehicle_makes WHERE name=?;", values: [.text(makeName)])
            try run("INSERT OR IGNORE INTO vehicle_models(make_id,name) VALUES (?,?);",
                    values: [.integer(makeID), .text(modelName)])
            let modelID = try scalarID("SELECT id FROM vehicle_models WHERE make_id=? AND name=?;",
                                       values: [.integer(makeID), .text(modelName)])
            var generationID = try scalarID("""
                SELECT COALESCE((SELECT id FROM vehicle_generations WHERE model_id=? AND name=? LIMIT 1),0);
                """, values: [.integer(modelID), .text(generationName)])
            if generationID == 0 {
                try run("""
                    INSERT INTO vehicle_generations(model_id,name,year_from,year_to)
                    VALUES (?,?,?,?);
                    """, values: [.integer(modelID), .text(generationName),
                                   yearFrom.map(SQLValue.integer) ?? .null,
                                   yearTo.map(SQLValue.integer) ?? .null])
                generationID = Int(sqlite3_last_insert_rowid(db))
            }
            let engineFieldsPresent = !fuel.isEmpty || !engineCode.isEmpty || !displacement.isEmpty
            var engineValue: SQLValue = .null
            if engineFieldsPresent {
                var engineID = try scalarID("""
                    SELECT COALESCE((SELECT id FROM engine_variants
                    WHERE generation_id=? AND COALESCE(fuel,'')=? AND COALESCE(engine_code,'')=?
                    AND COALESCE(displacement,'')=? LIMIT 1),0);
                    """, values: [.integer(generationID), .text(fuel), .text(engineCode), .text(displacement)])
                if engineID == 0 {
                    try run("""
                        INSERT INTO engine_variants(generation_id,fuel,engine_code,displacement)
                        VALUES (?,?,?,?);
                        """, values: [.integer(generationID), optional(fuel), optional(engineCode), optional(displacement)])
                    engineID = Int(sqlite3_last_insert_rowid(db))
                }
                engineValue = .integer(engineID)
            }
            let existing = try scalarID("""
                SELECT COUNT(*) FROM part_compatibilities
                WHERE product_id=? AND vehicle_generation_id=? AND engine_variant_id IS ?;
                """, values: [.integer(productID), .integer(generationID), engineValue])
            if existing == 0 {
                try run("""
                    INSERT INTO part_compatibilities(product_id,vehicle_generation_id,engine_variant_id,notes)
                    VALUES (?,?,?,?);
                    """, values: [.integer(productID), .integer(generationID), engineValue, optional(notes)])
            }
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('compatibility','part_product',?,?);
                """, values: [.text(String(productID)),
                               .text(auditJSON(["make": makeName, "model": modelName,
                                                "generation": generationName, "engine_code": engineCode]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func search(_ query: String) throws -> [SearchResultRecord] {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return [] }
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let pattern = "%\(cleaned)%"
        let sql = """
        SELECT 'vehicle',v.id,TRIM(COALESCE(mk.name,'') || ' ' || COALESCE(md.name,'')),
               COALESCE(v.registration, '') || CASE WHEN COALESCE(v.vin,'')='' THEN '' ELSE ' · VIN ' || v.vin END
        FROM vehicles v
        LEFT JOIN vehicle_makes mk ON mk.id=v.make_id
        LEFT JOIN vehicle_models md ON md.id=v.model_id
        WHERE mk.name LIKE ? OR md.name LIKE ? OR v.registration LIKE ? OR v.vin LIKE ?
        UNION ALL
        SELECT 'product',id,name,COALESCE(reference,'') || CASE WHEN COALESCE(brand,'')='' THEN '' ELSE ' · ' || brand END
        FROM part_products WHERE name LIKE ? OR reference LIKE ? OR brand LIKE ?
        UNION ALL
        SELECT 'stock',u.id,p.name,u.public_id
        FROM part_units u JOIN part_products p ON p.id=u.product_id
        WHERE p.name LIKE ? OR u.public_id LIKE ?
        UNION ALL
        SELECT 'customer',id,name,COALESCE(phone,'') || CASE WHEN COALESCE(email,'')='' THEN '' ELSE ' · ' || email END
        FROM customers WHERE name LIKE ? OR phone LIKE ? OR email LIKE ?
        UNION ALL
        SELECT 'supplier',id,name,COALESCE(phone,'') || CASE WHEN COALESCE(email,'')='' THEN '' ELSE ' · ' || email END
        FROM suppliers WHERE name LIKE ? OR phone LIKE ? OR email LIKE ?
        UNION ALL
        SELECT 'order',id,order_number,status FROM orders WHERE order_number LIKE ?
        UNION ALL
        SELECT 'supplier_order',id,order_number,status FROM supplier_orders WHERE order_number LIKE ?
        LIMIT 100;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        bind(Array(repeating: SQLValue.text(pattern), count: 17), to: statement)
        var rows: [SearchResultRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(SearchResultRecord(entityType: columnText(statement, 0),
                                           entityID: Int(sqlite3_column_int(statement, 1)),
                                           title: columnText(statement, 2),
                                           subtitle: columnText(statement, 3)))
        }
        return rows
    }

    func fetchDashboardMetrics() throws -> DashboardMetrics {
        let vehicles = try scalarID("SELECT COUNT(*) FROM vehicles;", values: [])
        let available = try scalarID("SELECT COUNT(*) FROM part_units WHERE status='disponible';", values: [])
        let orders = try scalarID("SELECT COUNT(*) FROM orders;", values: [])
        let wrecks = try scalarID("SELECT COUNT(*) FROM wrecks WHERE status<>'termine';", values: [])
        let collected = try scalarID("SELECT COALESCE(SUM(amount_cents),0) FROM payments WHERE status='valide';", values: [])
        let outstanding = try scalarID("""
            SELECT COALESCE(SUM(MAX(o.total_amount_cents-COALESCE(p.paid,0),0)),0)
            FROM orders o
            LEFT JOIN (SELECT order_id,SUM(amount_cents) AS paid FROM payments WHERE status='valide' GROUP BY order_id) p
            ON p.order_id=o.id;
            """, values: [])
        let stockValue = try scalarID("""
            SELECT COALESCE(SUM(sale_price_cents),0) FROM part_units WHERE status IN ('disponible','reserve');
            """, values: [])
        let acquisitionCost = try scalarID("""
            SELECT COALESCE(SUM(purchase_price_cents+transport_cost_cents+other_costs_cents),0)
            FROM vehicle_purchases;
            """, values: [])
        return DashboardMetrics(vehicleCount: vehicles, availableStockCount: available,
                                orderCount: orders, openWreckCount: wrecks,
                                collectedCents: collected, outstandingCents: outstanding,
                                stockValueCents: stockValue, vehicleAcquisitionCostCents: acquisitionCost)
    }

    func fetchMedia(entityType: String, entityID: Int) throws -> [MediaAttachmentRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT m.id,m.storage_path,m.mime_type,COALESCE(m.file_size,0),COALESCE(m.checksum,''),
               COALESCE(l.purpose,'')
        FROM media_links l JOIN media m ON m.id=l.media_id
        WHERE l.entity_type=? AND l.entity_id=?
        ORDER BY m.created_at DESC,m.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        bind([.text(entityType), .integer(entityID)], to: statement)
        var rows: [MediaAttachmentRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(MediaAttachmentRecord(id: Int(sqlite3_column_int(statement, 0)),
                                              storagePath: columnText(statement, 1),
                                              mimeType: columnText(statement, 2),
                                              fileSize: Int(sqlite3_column_int64(statement, 3)),
                                              checksum: columnText(statement, 4),
                                              purpose: columnText(statement, 5)))
        }
        return rows
    }

    func insertMedia(storagePath: String, mimeType: String, fileSize: Int,
                     checksum: String, entityType: String, entityID: Int, purpose: String) throws {
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try run("""
                INSERT INTO media(storage_path,mime_type,file_size,checksum)
                VALUES (?,?,?,?);
                """, values: [.text(storagePath), .text(mimeType), .integer(fileSize), .text(checksum)])
            let mediaID = try scalarID("SELECT last_insert_rowid();", values: [])
            try run("""
                INSERT INTO media_links(media_id,entity_type,entity_id,purpose)
                VALUES (?,?,?,?);
                """, values: [.integer(mediaID), .text(entityType), .integer(entityID), optional(purpose)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('attach_media',?,?,?);
                """, values: [.text(entityType), .text(String(entityID)),
                               .text(auditJSON(["media_id": mediaID, "mime_type": mimeType, "purpose": purpose]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func deliverSalesOrder(orderID: Int) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let status = try scalarText("SELECT status FROM orders WHERE id=?;", values: [.integer(orderID)])
            guard status == "payee" else {
                throw StoreError.execute("La commande doit être intégralement encaissée avant la remise au client.")
            }
            let unitID = try scalarID("SELECT part_unit_id FROM order_items WHERE order_id=? AND part_unit_id IS NOT NULL LIMIT 1;",
                                      values: [.integer(orderID)])
            let unitStatus = try scalarText("SELECT status FROM part_units WHERE id=?;", values: [.integer(unitID)])
            guard unitStatus == "reserve" else {
                throw StoreError.execute("La pièce n'est plus réservée pour cette commande.")
            }
            let locationID = try scalarID("SELECT COALESCE(location_id,0) FROM part_units WHERE id=?;", values: [.integer(unitID)])
            try run("UPDATE part_units SET status='vendu' WHERE id=? AND status='reserve';",
                    values: [.integer(unitID)])
            guard sqlite3_changes(db) == 1 else { throw StoreError.execute("Impossible de finaliser la sortie de stock.") }
            try run("""
                INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
                VALUES (?,?,NULL,'sortie','Remise au client');
                """, values: [.integer(unitID), locationID == 0 ? .null : .integer(locationID)])
            try run("""
                INSERT INTO deliveries(order_id,delivery_method,status,dispatched_at,delivered_at)
                VALUES (?,'comptoir','livre',datetime('now'),datetime('now'));
                """, values: [.integer(orderID)])
            try run("UPDATE orders SET status='terminee' WHERE id=?;", values: [.integer(orderID)])
            try run("INSERT INTO audit_logs(action,entity_type,entity_id) VALUES ('deliver','order',?);",
                    values: [.text(String(orderID))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func fetchReturns(orderID: Int) throws -> [ReturnRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT r.id,r.reason,COALESCE(r.condition_on_return,''),r.status,r.created_at,
               COALESCE((SELECT SUM(f.amount_cents) FROM refunds f WHERE f.return_id=r.id),0)
        FROM returns r
        JOIN order_items i ON i.id=r.order_item_id
        WHERE i.order_id=?
        ORDER BY r.created_at DESC,r.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, sqlite3_int64(orderID))
        var rows: [ReturnRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(ReturnRecord(id: Int(sqlite3_column_int(statement, 0)),
                                     reason: columnText(statement, 1), condition: columnText(statement, 2),
                                     status: columnText(statement, 3), createdAt: columnText(statement, 4),
                                     refundCents: Int(sqlite3_column_int64(statement, 5))))
        }
        return rows
    }

    func recordReturn(orderID: Int, reason: String, condition: String,
                      decision: String, refundCents: Int) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        guard ["remise_en_stock", "rebut"].contains(decision), refundCents >= 0 else {
            throw StoreError.execute("Décision de retour ou montant de remboursement invalide.")
        }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let orderStatus = try scalarText("SELECT status FROM orders WHERE id=?;", values: [.integer(orderID)])
            guard orderStatus == "terminee" else {
                throw StoreError.execute("Le retour ne peut être enregistré qu'après la remise de la commande.")
            }
            let orderItemID = try scalarID("SELECT id FROM order_items WHERE order_id=? AND part_unit_id IS NOT NULL LIMIT 1;",
                                           values: [.integer(orderID)])
            let unitID = try scalarID("SELECT part_unit_id FROM order_items WHERE id=?;", values: [.integer(orderItemID)])
            let unitStatus = try scalarText("SELECT status FROM part_units WHERE id=?;", values: [.integer(unitID)])
            guard unitStatus == "vendu" else { throw StoreError.execute("Cette pièce n'est pas marquée comme vendue.") }
            let paid = try scalarID("SELECT COALESCE(SUM(amount_cents),0) FROM payments WHERE order_id=? AND status='valide';",
                                    values: [.integer(orderID)])
            guard refundCents <= paid else { throw StoreError.execute("Le remboursement dépasse le montant encaissé.") }
            try run("""
                INSERT INTO returns(order_item_id,reason,condition_on_return,status)
                VALUES (?,?,?,?);
                """, values: [.integer(orderItemID), .text(reason), optional(condition), .text(decision)])
            let returnID = Int(sqlite3_last_insert_rowid(db))
            if refundCents > 0 {
                try run("""
                    INSERT INTO refunds(return_id,amount_cents,refunded_at)
                    VALUES (?,?,datetime('now'));
                    """, values: [.integer(returnID), .integer(refundCents)])
            }
            let newUnitStatus = decision == "remise_en_stock" ? "disponible" : "retire"
            try run("UPDATE part_units SET status=? WHERE id=?;", values: [.text(newUnitStatus), .integer(unitID)])
            if decision == "remise_en_stock" {
                let locationID = try scalarID("SELECT COALESCE(location_id,0) FROM part_units WHERE id=?;", values: [.integer(unitID)])
                try run("""
                    INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
                    VALUES (?,NULL,?,'retour','Pièce contrôlée et remise en stock');
                    """, values: [.integer(unitID), locationID == 0 ? .null : .integer(locationID)])
            }
            try run("UPDATE orders SET status='retourne' WHERE id=?;", values: [.integer(orderID)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('return','order',?,?);
                """, values: [.text(String(orderID)),
                               .text(auditJSON(["return_id": returnID, "decision": decision,
                                                "refund_cents": refundCents]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func fetchSupplierOrders() throws -> [SupplierOrderRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT o.id,o.order_number,s.name,p.name,i.id,i.quantity_ordered,i.quantity_received,
               i.unit_cost_cents,o.status,COALESCE(o.ordered_at,'')
        FROM supplier_orders o
        JOIN suppliers s ON s.id=o.supplier_id
        JOIN supplier_order_items i ON i.supplier_order_id=o.id
        JOIN part_products p ON p.id=i.product_id
        ORDER BY o.ordered_at DESC,o.id DESC,i.id;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [SupplierOrderRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(SupplierOrderRecord(id: Int(sqlite3_column_int(statement, 0)),
                                            orderNumber: columnText(statement, 1),
                                            supplierName: columnText(statement, 2),
                                            productName: columnText(statement, 3),
                                            itemID: Int(sqlite3_column_int(statement, 4)),
                                            quantityOrdered: Int(sqlite3_column_int(statement, 5)),
                                            quantityReceived: Int(sqlite3_column_int(statement, 6)),
                                            unitCostCents: Int(sqlite3_column_int64(statement, 7)),
                                            status: columnText(statement, 8),
                                            orderedAt: columnText(statement, 9)))
        }
        return rows
    }

    func insertSupplierOrder(supplierID: Int, productID: Int, quantity: Int,
                             unitCostCents: Int) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        guard quantity > 0, unitCostCents >= 0 else {
            throw StoreError.execute("La quantité doit être positive et le coût ne peut pas être négatif.")
        }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let orderNumber = "ACH-" + String(UUID().uuidString.prefix(8)).uppercased()
            try run("""
                INSERT INTO supplier_orders(supplier_id,order_number,status,ordered_at)
                VALUES (?,?,'commande',datetime('now'));
                """, values: [.integer(supplierID), .text(orderNumber)])
            let orderID = Int(sqlite3_last_insert_rowid(db))
            try run("""
                INSERT INTO supplier_order_items(supplier_order_id,product_id,quantity_ordered,
                                                  quantity_received,unit_cost_cents)
                VALUES (?,?,?,0,?);
                """, values: [.integer(orderID), .integer(productID), .integer(quantity), .integer(unitCostCents)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','supplier_order',?,?);
                """, values: [.text(String(orderID)),
                               .text(auditJSON(["order_number": orderNumber, "quantity": quantity,
                                                "unit_cost_cents": unitCostCents]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func receiveSupplierOrderItem(itemID: Int, quantity: Int, salePriceCents: Int,
                                  locationID: Int?) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        guard quantity > 0, salePriceCents >= 0 else {
            throw StoreError.execute("La quantité reçue doit être positive et le prix ne peut pas être négatif.")
        }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let orderID = try scalarID("SELECT supplier_order_id FROM supplier_order_items WHERE id=?;", values: [.integer(itemID)])
            let productID = try scalarID("SELECT product_id FROM supplier_order_items WHERE id=?;", values: [.integer(itemID)])
            let ordered = try scalarID("SELECT quantity_ordered FROM supplier_order_items WHERE id=?;", values: [.integer(itemID)])
            let received = try scalarID("SELECT quantity_received FROM supplier_order_items WHERE id=?;", values: [.integer(itemID)])
            guard quantity <= ordered - received else {
                throw StoreError.execute("La quantité saisie dépasse le reste à recevoir.")
            }
            try run("UPDATE supplier_order_items SET quantity_received=quantity_received+? WHERE id=?;",
                    values: [.integer(quantity), .integer(itemID)])
            let newReceived = received + quantity
            let newStatus = newReceived == ordered ? "recu" : "partiellement_recu"
            try run("""
                UPDATE supplier_orders SET status=?,
                    received_at=CASE WHEN ?='recu' THEN datetime('now') ELSE received_at END
                WHERE id=?;
                """, values: [.text(newStatus), .text(newStatus), .integer(orderID)])

            for _ in 0..<quantity {
                try run("""
                    INSERT INTO part_units(public_id,product_id,source_supplier_order_item_id,
                                            condition,sale_price_cents,status,location_id)
                    VALUES (?,?,?,'Neuf',?,'disponible',?);
                    """, values: [.text(UUID().uuidString), .integer(productID), .integer(itemID),
                                   .integer(salePriceCents), locationID.map(SQLValue.integer) ?? .null])
                let unitID = Int(sqlite3_last_insert_rowid(db))
                try run("""
                    INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
                    VALUES (?,NULL,?,'entree','Réception fournisseur');
                    """, values: [.integer(unitID), locationID.map(SQLValue.integer) ?? .null])
            }
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('receive','supplier_order_item',?,?);
                """, values: [.text(String(itemID)),
                               .text(auditJSON(["quantity_received": quantity, "order_id": orderID,
                                                "sale_price_cents": salePriceCents]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func fetchPayments(orderID: Int) throws -> [PaymentRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT id,amount_cents,payment_method,COALESCE(paid_at,''),COALESCE(reference,'')
        FROM payments WHERE order_id=? ORDER BY paid_at DESC,id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, sqlite3_int64(orderID))
        var rows: [PaymentRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(PaymentRecord(id: Int(sqlite3_column_int(statement, 0)),
                                      amountCents: Int(sqlite3_column_int64(statement, 1)),
                                      method: columnText(statement, 2),
                                      paidAt: columnText(statement, 3),
                                      reference: columnText(statement, 4)))
        }
        return rows
    }

    func insertPayment(orderID: Int, amountCents: Int, method: String, reference: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        guard amountCents > 0 else { throw StoreError.execute("Le montant du paiement doit être supérieur à zéro.") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let total = try scalarID("SELECT total_amount_cents FROM orders WHERE id=?;", values: [.integer(orderID)])
            let alreadyPaid = try scalarID("""
                SELECT COALESCE(SUM(amount_cents),0) FROM payments WHERE order_id=? AND status='valide';
                """, values: [.integer(orderID)])
            let balance = total - alreadyPaid
            guard amountCents <= balance else {
                throw StoreError.execute("Le paiement dépasse le solde restant de \(balance) centimes.")
            }
            try run("""
                INSERT INTO payments(order_id,amount_cents,payment_method,paid_at,reference,status)
                VALUES (?,?,?,datetime('now'),?,'valide');
                """, values: [.integer(orderID), .integer(amountCents), .text(method), optional(reference)])
            let newPaid = alreadyPaid + amountCents
            let newStatus = newPaid >= total ? "payee" : "partiellement_payee"
            try run("UPDATE orders SET status=? WHERE id=?;", values: [.text(newStatus), .integer(orderID)])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('payment','order',?,?);
                """, values: [.text(String(orderID)),
                               .text(auditJSON(["amount_cents": amountCents, "method": method,
                                                "paid_total_cents": newPaid]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
        _ = db
    }

    func fetchWrecks() throws -> [WreckRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT w.id,w.vehicle_id,TRIM(COALESCE(mk.name,'') || ' ' || COALESCE(md.name,'')),
               w.status,w.opened_at,COALESCE(w.notes,'')
        FROM wrecks w
        JOIN vehicles v ON v.id=w.vehicle_id
        LEFT JOIN vehicle_makes mk ON mk.id=v.make_id
        LEFT JOIN vehicle_models md ON md.id=v.model_id
        ORDER BY w.opened_at DESC,w.id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        var rows: [WreckRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(WreckRecord(id: Int(sqlite3_column_int(statement, 0)),
                                    vehicleID: Int(sqlite3_column_int(statement, 1)),
                                    vehicleLabel: columnText(statement, 2),
                                    status: columnText(statement, 3),
                                    openedAt: columnText(statement, 4),
                                    notes: columnText(statement, 5)))
        }
        return rows
    }

    func insertWreck(vehicleID: Int, notes: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let previousStatus = try scalarText("SELECT status FROM vehicles WHERE id=?;", values: [.integer(vehicleID)])
            try run("INSERT INTO wrecks(vehicle_id,status,notes) VALUES (?,'a_traiter',?);",
                    values: [.integer(vehicleID), optional(notes)])
            let wreckID = Int(sqlite3_last_insert_rowid(db))
            try run("UPDATE vehicles SET status='a_demonter',updated_at=datetime('now') WHERE id=?;",
                    values: [.integer(vehicleID)])
            try run("""
                INSERT INTO vehicle_status_history(vehicle_id,old_status,new_status,reason)
                VALUES (?,?,?,'Ouverture du dossier d’épave');
                """, values: [.integer(vehicleID), .text(previousStatus), .text("a_demonter")])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','wreck',?,?);
                """, values: [.text(String(wreckID)), .text(auditJSON(["vehicle_id": vehicleID]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func fetchDismantlingOperations(wreckID: Int) throws -> [DismantlingOperationRecord] {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        let sql = """
        SELECT id,operation_type,COALESCE(description,''),COALESCE(performed_at,'')
        FROM dismantling_operations WHERE wreck_id=? ORDER BY performed_at DESC,id DESC;
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int(statement, 1, Int32(wreckID))
        var rows: [DismantlingOperationRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(DismantlingOperationRecord(id: Int(sqlite3_column_int(statement, 0)),
                                                   operationType: columnText(statement, 1),
                                                   description: columnText(statement, 2),
                                                   performedAt: columnText(statement, 3)))
        }
        return rows
    }

    func insertDismantlingOperation(wreckID: Int, operationType: String,
                                    description: String, performedAt: String) throws {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let vehicleID = try scalarID("SELECT vehicle_id FROM wrecks WHERE id=?;", values: [.integer(wreckID)])
            let previousStatus = try scalarText("SELECT status FROM vehicles WHERE id=?;", values: [.integer(vehicleID)])
            try run("""
                INSERT INTO dismantling_operations(wreck_id,operation_type,description,performed_at)
                VALUES (?,?,?,?);
                """, values: [.integer(wreckID), .text(operationType), optional(description), .text(performedAt)])
            let operationID = Int(sqlite3_last_insert_rowid(db))
            try run("UPDATE wrecks SET status='en_cours' WHERE id=?;", values: [.integer(wreckID)])
            try run("UPDATE vehicles SET status='en_cours_demontage',updated_at=datetime('now') WHERE id=?;",
                    values: [.integer(vehicleID)])
            try run("""
                INSERT INTO vehicle_status_history(vehicle_id,old_status,new_status,reason)
                VALUES (?,?,?,'Opération de démontage enregistrée');
                """, values: [.integer(vehicleID), .text(previousStatus), .text("en_cours_demontage")])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id,after_json)
                VALUES ('create','dismantling_operation',?,?);
                """, values: [.text(String(operationID)),
                               .text(auditJSON(["wreck_id": wreckID, "type": operationType]))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    func closeWreck(wreckID: Int) throws {
        try execute("BEGIN IMMEDIATE TRANSACTION;")
        do {
            let vehicleID = try scalarID("SELECT vehicle_id FROM wrecks WHERE id=?;", values: [.integer(wreckID)])
            let previousStatus = try scalarText("SELECT status FROM vehicles WHERE id=?;", values: [.integer(vehicleID)])
            try run("UPDATE wrecks SET status='termine',closed_at=datetime('now') WHERE id=?;",
                    values: [.integer(wreckID)])
            try run("UPDATE vehicles SET status='demonte',updated_at=datetime('now') WHERE id=?;",
                    values: [.integer(vehicleID)])
            try run("""
                INSERT INTO vehicle_status_history(vehicle_id,old_status,new_status,reason)
                VALUES (?,?,?,'Démontage terminé');
                """, values: [.integer(vehicleID), .text(previousStatus), .text("demonte")])
            try run("""
                INSERT INTO audit_logs(action,entity_type,entity_id)
                VALUES ('close','wreck',?);
                """, values: [.text(String(wreckID))])
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    private func auditJSON(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }

    private func optional(_ value: String) -> SQLValue {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .null : .text(trimmed)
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
        return Int(sqlite3_column_int64(statement, 0))
    }

    private func scalarText(_ sql: String, values: [SQLValue]) throws -> String {
        guard let db = connection else { throw StoreError.open("connexion fermée") }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.statement(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        bind(values, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else {
            throw StoreError.execute("Enregistrement introuvable.")
        }
        return columnText(statement, 0)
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
