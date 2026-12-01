import SwiftUI
import LocalAuthentication

@main
struct MagasinPiecesAutoApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
        }
    }
}

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var vehicles: [Vehicle] = []
    @Published private(set) var suppliers: [SupplierRecord] = []
    @Published private(set) var customers: [CustomerRecord] = []
    @Published private(set) var purchases: [VehiclePurchaseRecord] = []
    @Published private(set) var products: [ProductRecord] = []
    @Published private(set) var stockUnits: [StockUnitRecord] = []
    @Published private(set) var stockLocations: [StockLocationRecord] = []
    @Published private(set) var wrecks: [WreckRecord] = []
    @Published private(set) var salesOrders: [SalesOrderRecord] = []
    @Published private(set) var supplierOrders: [SupplierOrderRecord] = []
    @Published private(set) var metrics: DashboardMetrics = .empty
    @Published private(set) var isLockEnabled = UserDefaults.standard.bool(forKey: "appLockEnabled")
    @Published private(set) var isLocked = UserDefaults.standard.bool(forKey: "appLockEnabled")
    @Published var databaseError: String?

    private let database: SQLiteStore

    init() {
        do {
            let openedDatabase = try SQLiteStore()
            database = openedDatabase
            do {
                vehicles = try openedDatabase.fetchVehicles()
                suppliers = try openedDatabase.fetchSuppliers()
                customers = try openedDatabase.fetchCustomers()
                purchases = try openedDatabase.fetchVehiclePurchases()
                products = try openedDatabase.fetchProducts()
                stockUnits = try openedDatabase.fetchStockUnits()
                stockLocations = try openedDatabase.fetchStockLocations()
                wrecks = try openedDatabase.fetchWrecks()
                salesOrders = try openedDatabase.fetchSalesOrders()
                supplierOrders = try openedDatabase.fetchSupplierOrders()
                metrics = try openedDatabase.fetchDashboardMetrics()
            } catch {
                databaseError = error.localizedDescription
            }
        } catch {
            // A failed database setup is surfaced in the UI rather than silently
            // falling back to fictitious or in-memory business data.
            database = SQLiteStore.unavailable
            databaseError = error.localizedDescription
        }
    }

    func reloadVehicles() throws {
        vehicles = try database.fetchVehicles()
        try reloadDashboardMetrics()
    }

    func reloadDashboardMetrics() throws {
        metrics = try database.fetchDashboardMetrics()
    }

    func searchRecords(_ query: String) throws -> [SearchResultRecord] {
        try database.search(query)
    }

    func productCompatibilities(productID: Int) throws -> [CompatibilityRecord] {
        try database.fetchCompatibilities(productID: productID)
    }

    func addCompatibility(productID: Int, makeName: String, modelName: String,
                          generationName: String, yearFrom: Int?, yearTo: Int?,
                          fuel: String, engineCode: String, displacement: String, notes: String) throws {
        try database.insertCompatibility(productID: productID, makeName: makeName,
                                         modelName: modelName, generationName: generationName,
                                         yearFrom: yearFrom, yearTo: yearTo, fuel: fuel,
                                         engineCode: engineCode, displacement: displacement, notes: notes)
    }

    var canUseBiometrics: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    func setLockEnabled(_ enabled: Bool) {
        isLockEnabled = enabled && canUseBiometrics
        UserDefaults.standard.set(isLockEnabled, forKey: "appLockEnabled")
        if !isLockEnabled { isLocked = false }
    }

    func lockIfEnabled() {
        if isLockEnabled { isLocked = true }
    }

    func unlock() async -> Bool {
        guard isLockEnabled else {
            isLocked = false
            return true
        }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                            localizedReason: "Déverrouiller Magasin Pièces Auto")
            if success { isLocked = false }
            return success
        } catch {
            return false
        }
    }

    func reloadBusinessRecords() throws {
        suppliers = try database.fetchSuppliers()
        customers = try database.fetchCustomers()
        purchases = try database.fetchVehiclePurchases()
        try reloadDashboardMetrics()
    }

    func reloadInventory() throws {
        products = try database.fetchProducts()
        stockUnits = try database.fetchStockUnits()
        stockLocations = try database.fetchStockLocations()
        try reloadDashboardMetrics()
    }

    func reloadDismantling() throws {
        wrecks = try database.fetchWrecks()
        try reloadDashboardMetrics()
    }

    func addWreck(vehicleID: Int, notes: String) throws {
        try database.insertWreck(vehicleID: vehicleID, notes: notes)
        try reloadDismantling()
        try reloadVehicles()
    }

    func addDismantlingOperation(wreckID: Int, operationType: String,
                                 description: String, performedAt: String) throws {
        try database.insertDismantlingOperation(wreckID: wreckID, operationType: operationType,
                                                description: description, performedAt: performedAt)
        try reloadDismantling()
        try reloadVehicles()
    }

    func closeWreck(wreckID: Int) throws {
        try database.closeWreck(wreckID: wreckID)
        try reloadDismantling()
        try reloadVehicles()
    }

    func databaseOperations(wreckID: Int) throws -> [DismantlingOperationRecord] {
        try database.fetchDismantlingOperations(wreckID: wreckID)
    }

    func reloadSalesOrders() throws {
        salesOrders = try database.fetchSalesOrders()
        try reloadDashboardMetrics()
    }

    func addSalesOrder(customerID: Int, stockUnitID: Int, discountCents: Int, notes: String) throws {
        try database.insertSalesOrder(customerID: customerID, stockUnitID: stockUnitID,
                                      discountCents: discountCents, notes: notes)
        try reloadSalesOrders()
        try reloadInventory()
    }

    func paymentRecords(orderID: Int) throws -> [PaymentRecord] {
        try database.fetchPayments(orderID: orderID)
    }

    func addPayment(orderID: Int, amountCents: Int, method: String, reference: String) throws {
        try database.insertPayment(orderID: orderID, amountCents: amountCents,
                                   method: method, reference: reference)
        try reloadSalesOrders()
    }

    func deliverSalesOrder(orderID: Int) throws {
        try database.deliverSalesOrder(orderID: orderID)
        try reloadSalesOrders()
        try reloadInventory()
    }

    func returnRecords(orderID: Int) throws -> [ReturnRecord] {
        try database.fetchReturns(orderID: orderID)
    }

    func recordReturn(orderID: Int, reason: String, condition: String,
                      decision: String, refundCents: Int) throws {
        try database.recordReturn(orderID: orderID, reason: reason, condition: condition,
                                  decision: decision, refundCents: refundCents)
        try reloadSalesOrders()
        try reloadInventory()
    }

    func mediaAttachments(entityType: String, entityID: Int) throws -> [MediaAttachmentRecord] {
        try database.fetchMedia(entityType: entityType, entityID: entityID)
    }

    func addMedia(data: Data, mimeType: String, fileExtension: String,
                  entityType: String, entityID: Int, purpose: String) throws {
        let saved = try LocalMediaStore.save(data, fileExtension: fileExtension)
        do {
            try database.insertMedia(storagePath: saved.path, mimeType: mimeType,
                                      fileSize: data.count, checksum: saved.checksum,
                                      entityType: entityType, entityID: entityID, purpose: purpose)
        } catch {
            try? LocalMediaStore.remove(saved.path)
            throw error
        }
    }

    func loadMedia(_ attachment: MediaAttachmentRecord) throws -> Data {
        try LocalMediaStore.load(attachment.storagePath)
    }

    func createBackupData() throws -> Data {
        try LocalBackupService.create(database: database)
    }

    func restoreBackupData(_ data: Data) throws {
        try LocalBackupService.restore(data, database: database)
        vehicles = try database.fetchVehicles()
        suppliers = try database.fetchSuppliers()
        customers = try database.fetchCustomers()
        purchases = try database.fetchVehiclePurchases()
        products = try database.fetchProducts()
        stockUnits = try database.fetchStockUnits()
        stockLocations = try database.fetchStockLocations()
        wrecks = try database.fetchWrecks()
        salesOrders = try database.fetchSalesOrders()
        supplierOrders = try database.fetchSupplierOrders()
        metrics = try database.fetchDashboardMetrics()
    }

    func reloadSupplierOrders() throws {
        supplierOrders = try database.fetchSupplierOrders()
        try reloadDashboardMetrics()
    }

    func addSupplierOrder(supplierID: Int, productID: Int, quantity: Int,
                          unitCostCents: Int) throws {
        try database.insertSupplierOrder(supplierID: supplierID, productID: productID,
                                          quantity: quantity, unitCostCents: unitCostCents)
        try reloadSupplierOrders()
    }

    func receiveSupplierOrderItem(itemID: Int, quantity: Int, salePriceCents: Int,
                                   locationID: Int?) throws {
        try database.receiveSupplierOrderItem(itemID: itemID, quantity: quantity,
                                              salePriceCents: salePriceCents, locationID: locationID)
        try reloadSupplierOrders()
        try reloadInventory()
    }

    func addProduct(name: String, category: String, brand: String,
                    reference: String, description: String) throws {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { throw StoreError.execute("La désignation est obligatoire.") }
        try database.insertProduct(name: cleanedName, category: category, brand: brand,
                                   reference: reference, description: description)
        try reloadInventory()
    }

    func addStockUnit(productID: Int, sourceVehicleID: Int?, condition: String,
                      salePriceCents: Int, locationID: Int?) throws {
        try database.insertStockUnit(productID: productID, sourceVehicleID: sourceVehicleID,
                                     sourceSupplierOrderItemID: nil, condition: condition,
                                     salePriceCents: salePriceCents, locationID: locationID)
        try reloadInventory()
    }

    func addSupplier(name: String, contactName: String, email: String, phone: String,
                     address: String, notes: String) throws {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { throw StoreError.execute("Le nom du fournisseur est obligatoire.") }
        try database.insertSupplier(name: cleanedName, contactName: contactName, email: email,
                                     phone: phone, address: address, notes: notes)
        try reloadBusinessRecords()
    }

    func addCustomer(name: String, email: String, phone: String,
                     billingAddress: String, notes: String) throws {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty else { throw StoreError.execute("Le nom du client est obligatoire.") }
        try database.insertCustomer(name: cleanedName, email: email, phone: phone,
                                    billingAddress: billingAddress, notes: notes)
        try reloadBusinessRecords()
    }

    func addVehiclePurchase(vehicleID: Int, sellerName: String, purchaseDate: String,
                            purchasePriceCents: Int, transportCostCents: Int,
                            otherCostsCents: Int, notes: String) throws {
        try database.insertVehiclePurchase(vehicleID: vehicleID, sellerName: sellerName,
                                           purchaseDate: purchaseDate, purchasePriceCents: purchasePriceCents,
                                           transportCostCents: transportCostCents, otherCostsCents: otherCostsCents,
                                           notes: notes)
        try reloadBusinessRecords()
    }

    func addVehicle(make: String, model: String, year: Int?, registration: String,
                    vin: String, mileage: Int?, fuel: String) throws {
        try database.insertVehicle(make: make, model: model, year: year,
                                   registration: registration, vin: vin,
                                   mileage: mileage, fuel: fuel)
        try reloadVehicles()
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedModule: Module?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        Group {
            if store.isLocked {
                AppLockView()
            } else {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("MAGASIN PIÈCES AUTO")
                                    .font(.caption.weight(.bold))
                                    .tracking(1.2)
                                    .foregroundStyle(.secondary)
                                Text("Votre magasin,\nen un coup d’œil")
                                    .font(.largeTitle.bold())
                                Text("Gestion locale sur iPhone · utilisable hors connexion")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if let error = store.databaseError {
                                Label("Base locale indisponible : \(error)", systemImage: "exclamationmark.triangle.fill")
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                                    .padding()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                            }

                            LazyVGrid(columns: columns, spacing: 12) {
                                MetricCard(title: "Véhicules", value: "\(store.metrics.vehicleCount)", symbol: "car")
                                MetricCard(title: "Pièces disponibles", value: "\(store.metrics.availableStockCount)", symbol: "shippingbox")
                                MetricCard(title: "Commandes", value: "\(store.metrics.orderCount)", symbol: "cart")
                                MetricCard(title: "À encaisser", value: VehiclePurchasesView.euros(store.metrics.outstandingCents), symbol: "wallet.bifold")
                            }

                            Text("Rubriques principales").font(.title2.bold())

                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Module.all) { module in
                                    Button { selectedModule = module } label: {
                                        VStack(alignment: .leading, spacing: 9) {
                                            Image(systemName: module.symbol)
                                                .font(.title2).foregroundStyle(.tint)
                                            Text(module.title).font(.headline).foregroundStyle(.primary)
                                            Text(module.subtitle).font(.caption).foregroundStyle(.secondary)
                                                .multilineTextAlignment(.leading)
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                                        .padding(14)
                                        .background(.background, in: RoundedRectangle(cornerRadius: 16))
                                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.quaternary))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding()
                    }
                    .background(Color(uiColor: .systemGroupedBackground))
                    .navigationTitle("Accueil")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink { SearchView() } label: {
                                Image(systemName: "magnifyingglass")
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            NavigationLink { SettingsView() } label: {
                                Image(systemName: "gearshape")
                            }
                        }
                    }
                    .sheet(item: $selectedModule) { module in
                        ModuleView(module: module)
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { store.lockIfEnabled() }
        }
    }
}

struct AppLockView: View {
    @EnvironmentObject private var store: AppStore
    @State private var failed = false
    @State private var isUnlocking = false

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 42)).foregroundStyle(.tint)
            Text("Application verrouillée").font(.title2.bold())
            Text("Authentifiez-vous avec Face ID ou Touch ID pour accéder aux données locales.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button {
                Task { await unlockNow() }
            } label: {
                Label(isUnlocking ? "Vérification…" : "Déverrouiller", systemImage: "faceid")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isUnlocking)
        }
        .padding(28)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .task { await unlockNow() }
        .alert("Authentification impossible", isPresented: $failed) {
            Button("Réessayer") { Task { await unlockNow() } }
        } message: {
            Text("Face ID ou Touch ID n'a pas validé l'accès. Vous pouvez réessayer.")
        }
    }

    @MainActor
    private func unlockNow() async {
        guard !isUnlocking else { return }
        isUnlocking = true
        let success = await store.unlock()
        isUnlocking = false
        failed = !success
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var error: String?
    @State private var backupDocument: BackupFileDocument?
    @State private var isExportingBackup = false
    @State private var isImportingBackup = false
    @State private var pendingRestoreData: Data?
    @State private var showingRestoreConfirmation = false
    @State private var alertTitle = "Sauvegarde"
    @State private var alertMessage: String?

    var body: some View {
        Form {
            Section("Sécurité locale") {
                Toggle("Verrouillage biométrique", isOn: Binding(
                    get: { store.isLockEnabled },
                    set: { enabled in
                        if enabled && !store.canUseBiometrics {
                            error = "Aucune biométrie n'est configurée sur cet iPhone."
                        } else {
                            store.setLockEnabled(enabled)
                        }
                    }
                ))
                if store.isLockEnabled {
                    Button("Verrouiller maintenant", systemImage: "lock") {
                        store.lockIfEnabled()
                    }
                }
                Text("Le verrouillage biométrique protège l'accès à l'interface. Il ne chiffre pas à lui seul le fichier SQLite.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Sauvegarde locale") {
                Button {
                    createBackup()
                } label: {
                    Label("Créer une sauvegarde ZIP", systemImage: "archivebox")
                }
                Button {
                    isImportingBackup = true
                } label: {
                    Label("Restaurer une sauvegarde ZIP", systemImage: "arrow.clockwise")
                }
                Text("La sauvegarde comprend la base SQLite et les photos/documents locaux. Le ZIP est exporté dans Fichiers ou vers l'emplacement choisi. La restauration remplace les données locales après vérification de l'archive, de l'intégrité SQLite et des empreintes des médias.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Stockage") {
                LabeledContent("Mode", value: "Local uniquement")
                Text("Aucun compte distant, serveur ou synchronisation cloud. Les sauvegardes restent sous votre contrôle.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Paramètres")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $isExportingBackup,
                      document: backupDocument,
                      contentType: .zip,
                      defaultFilename: backupFilename) { result in
            switch result {
            case .success:
                showBackupAlert(title: "Sauvegarde exportée", message: "Le fichier ZIP a été enregistré à l'emplacement choisi.")
            case .failure(let exportError):
                showBackupAlert(title: "Export impossible", message: exportError.localizedDescription)
            }
        }
        .fileImporter(isPresented: $isImportingBackup,
                      allowedContentTypes: [.zip],
                      allowsMultipleSelection: false) { result in
            importBackup(result)
        }
        .confirmationDialog("Remplacer les données de cet iPhone ?", isPresented: $showingRestoreConfirmation,
                            titleVisibility: .visible) {
            Button("Restaurer et remplacer les données", role: .destructive) {
                restoreBackup()
            }
            Button("Annuler", role: .cancel) { pendingRestoreData = nil }
        } message: {
            Text("La sauvegarde vérifiée remplacera la base SQLite et les médias actuellement présents sur cet iPhone.")
        }
        .alert(alertTitle, isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: { Text(alertMessage ?? "") }
        .alert("Sécurité indisponible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private var backupFilename: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return "magasin-pieces-auto-\(formatter.string(from: Date()))"
    }

    private func createBackup() {
        do {
            backupDocument = BackupFileDocument(data: try store.createBackupData())
            isExportingBackup = true
        } catch {
            showBackupAlert(title: "Sauvegarde impossible", message: error.localizedDescription)
        }
    }

    private func importBackup(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize, size > SimpleZIPArchive.maximumArchiveSize {
                throw SimpleZIPError.archiveTooLarge
            }
            pendingRestoreData = try Data(contentsOf: url)
            showingRestoreConfirmation = true
        } catch {
            showBackupAlert(title: "Import impossible", message: error.localizedDescription)
        }
    }

    private func restoreBackup() {
        guard let data = pendingRestoreData else { return }
        do {
            try store.restoreBackupData(data)
            pendingRestoreData = nil
            showBackupAlert(title: "Restauration terminée", message: "La base locale et les médias ont été restaurés.")
        } catch {
            showBackupAlert(title: "Restauration impossible", message: error.localizedDescription)
        }
    }

    private func showBackupAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.tint)
            Text(value).font(.title.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct Module: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let items: [String]

    static let all: [Module] = [
        .init(id: "dashboard", title: "Tableau de bord", subtitle: "Activité et alertes", symbol: "chart.bar", items: ["Vue générale", "Alertes de stock", "Chiffre d’affaires"]),
        .init(id: "vehicles", title: "Véhicules", subtitle: "Parc et achats", symbol: "car", items: ["Liste des véhicules", "Ajouter un véhicule", "Achats et historique"]),
        .init(id: "dismantling", title: "Épaves & démontage", subtitle: "Suivi des opérations", symbol: "wrench.and.screwdriver", items: ["Dossiers d’épaves", "Opérations", "Pièces récupérées"]),
        .init(id: "catalog", title: "Catalogue & compatibilités", subtitle: "Références automobiles", symbol: "list.bullet.rectangle", items: ["Catalogue des pièces", "Compatibilités véhicules"]),
        .init(id: "stock", title: "Pièces & stock", subtitle: "Exemplaires physiques", symbol: "shippingbox", items: ["Recherche de pièces", "Pièces disponibles", "Réservations", "Emplacements"]),
        .init(id: "sales", title: "Clients & ventes", subtitle: "Commandes et paiements", symbol: "person.2", items: ["Clients", "Nouvelle vente", "Commandes", "Paiements", "Retours"]),
        .init(id: "suppliers", title: "Fournisseurs", subtitle: "Achats et réceptions", symbol: "building.2", items: ["Répertoire", "Commandes fournisseurs", "Réceptions"]),
        .init(id: "stats", title: "Statistiques", subtitle: "Indicateurs et rapports", symbol: "chart.xyaxis.line", items: ["Chiffre d’affaires", "Marges", "Valeur du stock"]),
        .init(id: "settings", title: "Paramètres & sauvegardes", subtitle: "Données et sécurité", symbol: "gearshape", items: ["Sauvegarder", "Restaurer", "Journal des actions", "Sécurité"])
    ]
}

struct ModuleView: View {
    let module: Module

    var body: some View {
        NavigationStack {
            if module.id == "vehicles" {
                VehiclesView()
            } else if module.id == "suppliers" {
                SuppliersView()
            } else if module.id == "sales" {
                CustomersView()
            } else if module.id == "stock" {
                InventoryView()
            } else if module.id == "dismantling" {
                DismantlingView()
            } else if module.id == "stats" {
                StatisticsView()
            } else if module.id == "settings" {
                SettingsView()
            } else {
                List {
                    ForEach(module.items, id: \.self) { item in
                        NavigationLink(item) {
                            ModulePlaceholderView(title: item)
                        }
                    }
                }
                .navigationTitle(module.title)
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

struct ModulePlaceholderView: View {
    let title: String

    var body: some View {
        ContentUnavailableView(
            title,
            systemImage: "hammer",
            description: Text("Cet écran est planifié dans le dossier fonctionnel V1. Son formulaire métier sera ajouté dans une prochaine étape.")
        )
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}


struct StatisticsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var error: String?

    var body: some View {
        List {
            Section("Activité") {
                LabeledContent("Véhicules", value: String(store.metrics.vehicleCount))
                LabeledContent("Pièces disponibles", value: String(store.metrics.availableStockCount))
                LabeledContent("Commandes clients", value: String(store.metrics.orderCount))
                LabeledContent("Dossiers d'épave ouverts", value: String(store.metrics.openWreckCount))
            }
            Section("Finances") {
                LabeledContent("Encaissements validés", value: VehiclePurchasesView.euros(store.metrics.collectedCents))
                LabeledContent("Reste à encaisser", value: VehiclePurchasesView.euros(store.metrics.outstandingCents))
                LabeledContent("Valeur de vente du stock disponible/réservé", value: VehiclePurchasesView.euros(store.metrics.stockValueCents))
                LabeledContent("Coût d'acquisition des véhicules", value: VehiclePurchasesView.euros(store.metrics.vehicleAcquisitionCostCents))
            }
            Section {
                Text("Ces indicateurs sont calculés depuis SQLite locale. Ils ne remplacent pas un bilan comptable et ne comprennent pas encore les frais, remboursements et marges détaillées.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Statistiques")
        .onAppear {
            do { try store.reloadDashboardMetrics() }
            catch { error = error.localizedDescription }
        }
        .alert("Calcul impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }
}
