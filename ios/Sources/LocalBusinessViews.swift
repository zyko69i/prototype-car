import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

struct SuppliersView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false

    var body: some View {
        Group {
            if store.suppliers.isEmpty {
                ContentUnavailableView("Aucun fournisseur", systemImage: "building.2",
                                       description: Text("Ajoutez vos fournisseurs pour suivre les achats de pièces."))
            } else {
                List(store.suppliers) { supplier in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(supplier.name).font(.headline)
                        if !supplier.contactName.isEmpty { Text(supplier.contactName).font(.subheadline) }
                        HStack(spacing: 12) {
                            if !supplier.phone.isEmpty { Label(supplier.phone, systemImage: "phone") }
                            if !supplier.email.isEmpty { Label(supplier.email, systemImage: "envelope") }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Fournisseurs")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { SupplierOrdersView() } label: {
                    Label("Commandes", systemImage: "doc.text")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Ajouter", systemImage: "plus") }
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack { SupplierFormView() }
        }
    }
}

private struct SupplierFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var contact = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var address = ""
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Fournisseur") {
                TextField("Nom de l'entreprise *", text: $name)
                TextField("Contact", text: $contact)
                TextField("Téléphone", text: $phone).keyboardType(.phonePad)
                TextField("E-mail", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                TextField("Adresse", text: $address, axis: .vertical)
            }
            Section("Notes") { TextField("Informations complémentaires", text: $notes, axis: .vertical) }
        }
        .navigationTitle("Nouveau fournisseur")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        do {
            try store.addSupplier(name: name, contactName: contact, email: email, phone: phone, address: address, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}

struct CustomersView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false

    var body: some View {
        Group {
            if store.customers.isEmpty {
                ContentUnavailableView("Aucun client", systemImage: "person.2",
                                       description: Text("Les fiches clients et leur historique seront enregistrés sur cet iPhone."))
            } else {
                List(store.customers) { customer in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(customer.name).font(.headline)
                        HStack(spacing: 12) {
                            if !customer.phone.isEmpty { Label(customer.phone, systemImage: "phone") }
                            if !customer.email.isEmpty { Label(customer.email, systemImage: "envelope") }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Clients")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { SalesOrdersView() } label: {
                    Label("Ventes", systemImage: "cart")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Ajouter", systemImage: "plus") }
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack { CustomerFormView() }
        }
    }
}

private struct CustomerFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var address = ""
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Client") {
                TextField("Nom / raison sociale *", text: $name)
                TextField("Téléphone", text: $phone).keyboardType(.phonePad)
                TextField("E-mail", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                TextField("Adresse de facturation", text: $address, axis: .vertical)
            }
            Section("Notes") { TextField("Notes", text: $notes, axis: .vertical) }
        }
        .navigationTitle("Nouveau client")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        do {
            try store.addCustomer(name: name, email: email, phone: phone, billingAddress: address, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}

struct VehiclePurchasesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false

    var body: some View {
        Group {
            if store.purchases.isEmpty {
                ContentUnavailableView("Aucun achat enregistré", systemImage: "eurosign.circle",
                                       description: Text("Chaque achat est rattaché à un véhicule et son coût total inclut transport et frais annexes."))
            } else {
                List(store.purchases) { purchase in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(purchase.vehicleLabel).font(.headline)
                        Text("Vendeur : \(purchase.sellerName.isEmpty ? "Non renseigné" : purchase.sellerName)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        HStack {
                            Text(purchase.purchaseDate)
                            Spacer()
                            Text(Self.euros(purchase.totalCostCents)).fontWeight(.semibold)
                        }
                        .font(.caption)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Achats de véhicules")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Ajouter", systemImage: "plus") }
                    .disabled(store.vehicles.isEmpty)
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack { VehiclePurchaseFormView() }
        }
    }

    static func euros(_ cents: Int) -> String {
        let amount = Decimal(cents) / 100
        return amount.formatted(.currency(code: "EUR").locale(Locale(identifier: "fr_FR")))
    }
}

private struct VehiclePurchaseFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var vehicleID = 0
    @State private var seller = ""
    @State private var date = Date()
    @State private var purchasePrice = ""
    @State private var transport = ""
    @State private var otherCosts = ""
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Véhicule concerné") {
                Picker("Véhicule", selection: $vehicleID) {
                    ForEach(store.vehicles) { vehicle in
                        Text("\(vehicle.make) \(vehicle.model) · #\(vehicle.id)").tag(vehicle.id)
                    }
                }
            }
            Section("Achat") {
                TextField("Vendeur", text: $seller)
                DatePicker("Date d'achat", selection: $date, displayedComponents: .date)
                TextField("Prix d'achat (€) *", text: $purchasePrice).keyboardType(.decimalPad)
                TextField("Transport (€)", text: $transport).keyboardType(.decimalPad)
                TextField("Autres frais (€)", text: $otherCosts).keyboardType(.decimalPad)
            }
            Section("Notes et justificatifs") {
                TextField("Notes", text: $notes, axis: .vertical)
                Text("Les montants sont enregistrés en centimes dans SQLite. Les justificatifs et pièces jointes seront ajoutés dans le module médias.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouvel achat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() }.disabled(store.vehicles.isEmpty) }
        }
        .onAppear { if vehicleID == 0 { vehicleID = store.vehicles.first?.id ?? 0 } }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func cents(_ raw: String, required: Bool = false) -> Int? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        if value.isEmpty { return required ? nil : 0 }
        guard let decimal = Decimal(string: value), decimal >= 0 else { return nil }
        return NSDecimalNumber(decimal: decimal * 100).intValue
    }

    private func save() {
        guard let price = cents(purchasePrice, required: true),
              let transportCents = cents(transport),
              let otherCents = cents(otherCosts) else {
            error = "Saisissez des montants valides et positifs. Le prix d'achat est obligatoire."
            return
        }
        do {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            try store.addVehiclePurchase(vehicleID: vehicleID, sellerName: seller,
                                         purchaseDate: formatter.string(from: date),
                                         purchasePriceCents: price, transportCostCents: transportCents,
                                         otherCostsCents: otherCents, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


struct InventoryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingProductForm = false
    @State private var showingUnitForm = false
    @State private var loadError: String?

    var body: some View {
        List {
            Section("Catalogue — types de pièces") {
                if store.products.isEmpty {
                    Text("Aucune référence catalogue. Créez d'abord un type de pièce.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.products) { product in
                        NavigationLink {
                            ProductDetailView(product: product)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(product.name).font(.headline)
                                Text([product.brand, product.reference].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                                if !product.category.isEmpty {
                                    Text(product.category).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }

            Section("Exemplaires physiques") {
                if store.stockUnits.isEmpty {
                    Text("Aucune pièce physique en stock.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.stockUnits) { unit in
                        NavigationLink {
                            StockUnitDetailView(unit: unit)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(unit.productName).font(.headline)
                                    Spacer()
                                    Text(unit.status.replacingOccurrences(of: "_", with: " "))
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(unit.status == "disponible" ? .green : .secondary)
                                }
                                HStack {
                                    Text(unit.condition.isEmpty ? "État non renseigné" : unit.condition)
                                    Spacer()
                                    Text(VehiclePurchasesView.euros(unit.salePriceCents))
                                        .fontWeight(.semibold)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                if !unit.sourceVehicleLabel.isEmpty {
                                    Label("Provenance : \(unit.sourceVehicleLabel)", systemImage: "car")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Label(unit.locationLabel, systemImage: "mappin.and.ellipse")
                                    .font(.caption2).foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Pièces & stock")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Créer une référence catalogue", systemImage: "tag") { showingProductForm = true }
                    Button("Ajouter un exemplaire physique", systemImage: "shippingbox") { showingUnitForm = true }
                        .disabled(store.products.isEmpty)
                } label: {
                    Label("Ajouter", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingProductForm) {
            NavigationStack { ProductFormView() }
        }
        .sheet(isPresented: $showingUnitForm) {
            NavigationStack { StockUnitFormView() }
        }
        .onAppear {
            do { try store.reloadInventory() }
            catch { loadError = error.localizedDescription }
        }
        .alert("Impossible de charger le stock", isPresented: Binding(
            get: { loadError != nil },
            set: { if !$0 { loadError = nil } }
        )) {
            Button("OK", role: .cancel) { loadError = nil }
        } message: {
            Text(loadError ?? "")
        }
    }
}

private struct ProductFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var category = ""
    @State private var brand = ""
    @State private var reference = ""
    @State private var details = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Référence catalogue") {
                TextField("Désignation *", text: $name)
                TextField("Catégorie", text: $category)
                TextField("Marque", text: $brand)
                TextField("Référence constructeur", text: $reference)
                TextField("Description", text: $details, axis: .vertical)
            }
            Section {
                Text("Cette fiche décrit un type de pièce. Elle ne représente pas un exemplaire physique en stock.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouvelle référence")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        do {
            try store.addProduct(name: name, category: category, brand: brand,
                                 reference: reference, description: details)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}

private struct StockUnitFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var productID = 0
    @State private var vehicleID = 0
    @State private var locationID = 0
    @State private var condition = "Occasion"
    @State private var price = "0,00"
    @State private var error: String?

    var body: some View {
        Form {
            Section("Pièce physique") {
                Picker("Référence catalogue", selection: $productID) {
                    ForEach(store.products) { product in
                        Text(product.name).tag(product.id)
                    }
                }
                Picker("Véhicule d'origine", selection: $vehicleID) {
                    Text("Non renseigné").tag(0)
                    ForEach(store.vehicles) { vehicle in
                        Text("\(vehicle.make) \(vehicle.model) · #\(vehicle.id)").tag(vehicle.id)
                    }
                }
                TextField("État", text: $condition)
                TextField("Prix de vente (€)", text: $price).keyboardType(.decimalPad)
                Picker("Emplacement", selection: $locationID) {
                    Text("Non rangé").tag(0)
                    ForEach(store.stockLocations) { location in
                        Text("\(location.code) · \(location.name)").tag(location.id)
                    }
                }
            }
            Section {
                Text("Chaque exemplaire est enregistré comme une unité distincte, avec sa provenance et son emplacement.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouvel exemplaire")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }.disabled(store.products.isEmpty)
            }
        }
        .onAppear {
            if productID == 0 { productID = store.products.first?.id ?? 0 }
            if locationID == 0 { locationID = store.stockLocations.first?.id ?? 0 }
        }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let raw = price.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let amount = Decimal(string: raw), amount >= 0 else {
            error = "Saisissez un prix valide et positif."
            return
        }
        let cents = NSDecimalNumber(decimal: amount * 100).intValue
        do {
            try store.addStockUnit(productID: productID, sourceVehicleID: vehicleID == 0 ? nil : vehicleID,
                                   condition: condition, salePriceCents: cents,
                                   locationID: locationID == 0 ? nil : locationID)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


struct DismantlingView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingWreckForm = false
    @State private var loadError: String?

    private var vehiclesWithoutWreck: [Vehicle] {
        store.vehicles.filter { vehicle in
            !store.wrecks.contains(where: { $0.vehicleID == vehicle.id })
        }
    }

    var body: some View {
        Group {
            if store.wrecks.isEmpty {
                ContentUnavailableView("Aucun dossier d'épave", systemImage: "wrench.and.screwdriver",
                                       description: Text("Ouvrez un dossier depuis un véhicule à démonter."))
            } else {
                List(store.wrecks) { wreck in
                    NavigationLink {
                        WreckDetailView(wreck: wreck)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(wreck.vehicleLabel).font(.headline)
                                Spacer()
                                Text(wreck.status.replacingOccurrences(of: "_", with: " "))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(wreck.status == "termine" ? .green : .secondary)
                            }
                            Text("Ouvert le \(wreck.openedAt)")
                                .font(.caption).foregroundStyle(.secondary)
                            if !wreck.notes.isEmpty {
                                Text(wreck.notes).font(.caption).foregroundStyle(.tertiary).lineLimit(2)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Épaves & démontage")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingWreckForm = true } label: { Label("Ouvrir", systemImage: "plus") }
                    .disabled(vehiclesWithoutWreck.isEmpty)
            }
        }
        .sheet(isPresented: $showingWreckForm) {
            NavigationStack { WreckFormView(vehicles: vehiclesWithoutWreck) }
        }
        .onAppear {
            do { try store.reloadDismantling() }
            catch { loadError = error.localizedDescription }
        }
        .alert("Impossible de charger les dossiers", isPresented: Binding(
            get: { loadError != nil }, set: { if !$0 { loadError = nil } }
        )) {
            Button("OK", role: .cancel) { loadError = nil }
        } message: { Text(loadError ?? "") }
    }
}

private struct WreckFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let vehicles: [Vehicle]
    @State private var vehicleID = 0
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Véhicule d'origine") {
                Picker("Véhicule", selection: $vehicleID) {
                    ForEach(vehicles) { vehicle in
                        Text("\(vehicle.make) \(vehicle.model) · #\(vehicle.id)").tag(vehicle.id)
                    }
                }
            }
            Section("Dossier d'épave") {
                TextField("Notes initiales", text: $notes, axis: .vertical)
                Text("L'ouverture crée le dossier d'épave et fait passer le véhicule au statut « à démonter ».")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouveau dossier")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Ouvrir") { save() }.disabled(vehicles.isEmpty)
            }
        }
        .onAppear { vehicleID = vehicles.first?.id ?? 0 }
        .alert("Ouverture impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        do {
            try store.addWreck(vehicleID: vehicleID, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}

private struct WreckDetailView: View {
    @EnvironmentObject private var store: AppStore
    let wreck: WreckRecord
    @State private var operations: [DismantlingOperationRecord] = []
    @State private var showingOperationForm = false
    @State private var confirmingClose = false
    @State private var error: String?

    private var currentStatus: String {
        store.wrecks.first(where: { $0.id == wreck.id })?.status ?? wreck.status
    }

    var body: some View {
        List {
            Section("Véhicule") {
                LabeledContent("Véhicule", value: wreck.vehicleLabel)
                LabeledContent("Statut", value: currentStatus.replacingOccurrences(of: "_", with: " "))
                LabeledContent("Ouverture", value: wreck.openedAt)
                if !wreck.notes.isEmpty { Text(wreck.notes) }
            }
            Section("Opérations de démontage") {
                if operations.isEmpty {
                    Text("Aucune opération enregistrée.").foregroundStyle(.secondary)
                } else {
                    ForEach(operations) { operation in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(operation.operationType).font(.headline)
                            if !operation.description.isEmpty { Text(operation.description).font(.subheadline) }
                            Text(operation.performedAt).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                    }
                }
                if currentStatus != "termine" {
                    Button { showingOperationForm = true } label: {
                        Label("Ajouter une opération", systemImage: "plus")
                    }
                }
            }
            if currentStatus != "termine" {
                Section {
                    Button("Clôturer le démontage", role: .destructive) {
                        confirmingClose = true
                    }
                }
            }
        }
        .navigationTitle("Dossier d'épave")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if currentStatus != "termine" {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingOperationForm = true } label: { Image(systemName: "plus") }
                }
            }
        }
        .sheet(isPresented: $showingOperationForm, onDismiss: { reload() }) {
            NavigationStack { DismantlingOperationFormView(wreckID: wreck.id) }
        }
        .confirmationDialog("Clôturer ce démontage ?", isPresented: $confirmingClose, titleVisibility: .visible) {
            Button("Clôturer et marquer le véhicule démonté", role: .destructive) { close() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le véhicule passera au statut « démonté ». Cette action sera inscrite dans l'historique.")
        }
        .alert("Opération impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        .onAppear { reload() }
        .onChange(of: store.wrecks.map(\.status)) { _, _ in reload() }
    }

    private func reload() {
        do { operations = try store.databaseOperations(wreckID: wreck.id) }
        catch { error = error.localizedDescription }
    }

    private func close() {
        do { try store.closeWreck(wreckID: wreck.id) }
        catch { error = error.localizedDescription }
    }
}

private struct DismantlingOperationFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let wreckID: Int
    @State private var operationType = "Démontage"
    @State private var details = ""
    @State private var date = Date()
    @State private var error: String?

    private let operationTypes = ["Démontage", "Contrôle", "Dépollution", "Évacuation", "Autre"]

    var body: some View {
        Form {
            Section("Opération") {
                Picker("Type", selection: $operationType) {
                    ForEach(operationTypes, id: \.self) { Text($0) }
                }
                DatePicker("Date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                TextField("Description / pièces traitées", text: $details, axis: .vertical)
            }
        }
        .navigationTitle("Nouvelle opération")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() } }
        }
        .alert("Enregistrement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let formatter = ISO8601DateFormatter()
        do {
            try store.addDismantlingOperation(wreckID: wreckID, operationType: operationType,
                                              description: details, performedAt: formatter.string(from: date))
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


struct SalesOrdersView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false
    @State private var loadError: String?

    private var availableUnits: [StockUnitRecord] {
        store.stockUnits.filter { $0.status == "disponible" }
    }

    var body: some View {
        Group {
            if store.salesOrders.isEmpty {
                ContentUnavailableView("Aucune commande", systemImage: "cart",
                                       description: Text("Créez une vente pour réserver un exemplaire physique à un client."))
            } else {
                List(store.salesOrders) { order in
                    NavigationLink {
                        SalesOrderDetailView(order: order)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(order.orderNumber).font(.headline)
                                Spacer()
                                Text(order.status.replacingOccurrences(of: "_", with: " "))
                                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            }
                            Text(order.customerName).font(.subheadline)
                            if !order.itemDescription.isEmpty {
                                Text(order.itemDescription).font(.caption).foregroundStyle(.secondary)
                            }
                            HStack {
                                Text("Solde : \(VehiclePurchasesView.euros(order.balanceCents))")
                                Spacer()
                                Text(VehiclePurchasesView.euros(order.totalAmountCents))
                                    .fontWeight(.semibold)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Commandes et ventes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Nouvelle vente", systemImage: "plus") }
                    .disabled(store.customers.isEmpty || availableUnits.isEmpty)
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack { SalesOrderFormView() }
        }
        .onAppear {
            do {
                try store.reloadSalesOrders()
                try store.reloadInventory()
            } catch { loadError = error.localizedDescription }
        }
        .alert("Impossible de charger les commandes", isPresented: Binding(
            get: { loadError != nil }, set: { if !$0 { loadError = nil } }
        )) {
            Button("OK", role: .cancel) { loadError = nil }
        } message: { Text(loadError ?? "") }
    }
}

private struct SalesOrderFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var customerID = 0
    @State private var stockUnitID = 0
    @State private var discount = "0,00"
    @State private var notes = ""
    @State private var error: String?

    private var availableUnits: [StockUnitRecord] {
        store.stockUnits.filter { $0.status == "disponible" }
    }

    private var selectedUnit: StockUnitRecord? {
        availableUnits.first(where: { $0.id == stockUnitID })
    }

    var body: some View {
        Form {
            Section("Client") {
                Picker("Client", selection: $customerID) {
                    ForEach(store.customers) { customer in
                        Text(customer.name).tag(customer.id)
                    }
                }
            }
            Section("Pièce à vendre") {
                Picker("Exemplaire", selection: $stockUnitID) {
                    ForEach(availableUnits) { unit in
                        Text("\(unit.productName) · \(VehiclePurchasesView.euros(unit.salePriceCents)) · #\(unit.id)")
                            .tag(unit.id)
                    }
                }
                if let unit = selectedUnit {
                    LabeledContent("Prix catalogue", value: VehiclePurchasesView.euros(unit.salePriceCents))
                    TextField("Remise (€)", text: $discount).keyboardType(.decimalPad)
                }
            }
            Section("Commande") {
                TextField("Notes", text: $notes, axis: .vertical)
                Text("La pièce est réservée dans une transaction SQLite. Une seconde commande ne peut pas réserver le même exemplaire.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouvelle vente")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Créer") { save() }.disabled(store.customers.isEmpty || availableUnits.isEmpty)
            }
        }
        .onAppear {
            if customerID == 0 { customerID = store.customers.first?.id ?? 0 }
            if stockUnitID == 0 { stockUnitID = availableUnits.first?.id ?? 0 }
        }
        .alert("Création impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let raw = discount.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: raw), decimal >= 0 else {
            error = "Saisissez une remise valide."
            return
        }
        let discountCents = NSDecimalNumber(decimal: decimal * 100).intValue
        do {
            try store.addSalesOrder(customerID: customerID, stockUnitID: stockUnitID,
                                    discountCents: discountCents, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


private struct SalesOrderDetailView: View {
    @EnvironmentObject private var store: AppStore
    let order: SalesOrderRecord
    @State private var payments: [PaymentRecord] = []
    @State private var returns: [ReturnRecord] = []
    @State private var showingPaymentForm = false
    @State private var showingReturnForm = false
    @State private var confirmingDelivery = false
    @State private var error: String?

    private var currentOrder: SalesOrderRecord {
        store.salesOrders.first(where: { $0.id == order.id }) ?? order
    }

    var body: some View {
        List {
            Section("Commande") {
                LabeledContent("Numéro", value: currentOrder.orderNumber)
                LabeledContent("Client", value: currentOrder.customerName)
                LabeledContent("Date", value: currentOrder.orderDate)
                LabeledContent("Statut", value: currentOrder.status.replacingOccurrences(of: "_", with: " "))
                LabeledContent("Total", value: VehiclePurchasesView.euros(currentOrder.totalAmountCents))
                LabeledContent("Déjà encaissé", value: VehiclePurchasesView.euros(currentOrder.paidAmountCents))
                LabeledContent("Reste à payer", value: VehiclePurchasesView.euros(currentOrder.balanceCents))
                if !currentOrder.itemDescription.isEmpty { Text(currentOrder.itemDescription) }
            }
            Section("Paiements") {
                if payments.isEmpty {
                    Text("Aucun paiement enregistré.").foregroundStyle(.secondary)
                } else {
                    ForEach(payments) { payment in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(payment.method).font(.headline)
                                Spacer()
                                Text(VehiclePurchasesView.euros(payment.amountCents)).fontWeight(.semibold)
                            }
                            Text(payment.paidAt).font(.caption).foregroundStyle(.secondary)
                            if !payment.reference.isEmpty {
                                Text("Référence : \(payment.reference)").font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
                if currentOrder.balanceCents > 0 {
                    Button { showingPaymentForm = true } label: {
                        Label("Enregistrer un paiement", systemImage: "plus")
                    }
                }
            }
            Section("Livraison et retours") {
                if currentOrder.status == "payee" {
                    Button { confirmingDelivery = true } label: {
                        Label("Remettre au client au comptoir", systemImage: "shippingbox")
                    }
                } else if currentOrder.status == "terminee" {
                    Button { showingReturnForm = true } label: {
                        Label("Enregistrer un retour", systemImage: "arrow.uturn.backward")
                    }
                }
                if returns.isEmpty {
                    Text("Aucun retour enregistré.").foregroundStyle(.secondary)
                } else {
                    ForEach(returns) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.reason).font(.headline)
                            Text(item.status.replacingOccurrences(of: "_", with: " "))
                                .font(.caption).foregroundStyle(.secondary)
                            if !item.condition.isEmpty { Text("État : \(item.condition)").font(.caption) }
                            Text("Remboursé : \(VehiclePurchasesView.euros(item.refundCents))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .navigationTitle(currentOrder.orderNumber)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPaymentForm, onDismiss: { reload() }) {
            NavigationStack { PaymentFormView(order: currentOrder) }
        }
        .sheet(isPresented: $showingReturnForm, onDismiss: { reload() }) {
            NavigationStack { ReturnFormView(order: currentOrder) }
        }
        .confirmationDialog("Confirmer la remise au client ?", isPresented: $confirmingDelivery, titleVisibility: .visible) {
            Button("Confirmer la livraison", role: .destructive) { deliver() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("La commande doit être intégralement encaissée. La pièce passera au statut vendu et sortira du stock.")
        }
        .onAppear { reload() }
        .onChange(of: currentOrder.paidAmountCents) { _, _ in reload() }
        .onChange(of: currentOrder.status) { _, _ in reload() }
        .alert("Impossible de charger les paiements", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func reload() {
        do {
            try store.reloadSalesOrders()
            payments = try store.paymentRecords(orderID: order.id)
            returns = try store.returnRecords(orderID: order.id)
        } catch { error = error.localizedDescription }
    }

    private func deliver() {
        do { try store.deliverSalesOrder(orderID: order.id) }
        catch { error = error.localizedDescription }
    }
}

private struct PaymentFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let order: SalesOrderRecord
    @State private var amount = ""
    @State private var method = "Carte bancaire"
    @State private var reference = ""
    @State private var error: String?

    private let methods = ["Carte bancaire", "Espèces", "Virement", "Chèque", "Autre"]

    var body: some View {
        Form {
            Section("Encaissement") {
                TextField("Montant reçu (€)", text: $amount).keyboardType(.decimalPad)
                Picker("Mode de paiement", selection: $method) {
                    ForEach(methods, id: \.self) { Text($0) }
                }
                TextField("Référence (facultatif)", text: $reference)
                LabeledContent("Solde actuel", value: VehiclePurchasesView.euros(order.balanceCents))
            }
            Section {
                Text("Le montant encaissé est distinct du montant commandé. Les paiements partiels sont conservés séparément.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouveau paiement")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { save() } }
        }
        .onAppear {
            if amount.isEmpty { amount = String(Decimal(order.balanceCents) / 100) }
        }
        .alert("Paiement impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let raw = amount.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: raw), decimal > 0 else {
            error = "Saisissez un montant supérieur à zéro."
            return
        }
        let cents = NSDecimalNumber(decimal: decimal * 100).intValue
        do {
            try store.addPayment(orderID: order.id, amountCents: cents, method: method, reference: reference)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


struct SupplierOrdersView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false
    @State private var loadError: String?

    var body: some View {
        Group {
            if store.supplierOrders.isEmpty {
                ContentUnavailableView("Aucune commande fournisseur", systemImage: "shippingbox",
                                       description: Text("Créez une commande fournisseur pour enregistrer les réceptions en stock."))
            } else {
                List(store.supplierOrders) { order in
                    NavigationLink {
                        SupplierOrderDetailView(order: order)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(order.orderNumber).font(.headline)
                                Spacer()
                                Text(order.status.replacingOccurrences(of: "_", with: " "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Text("\(order.supplierName) · \(order.productName)").font(.subheadline)
                            Text("Reçu : \(order.quantityReceived) / \(order.quantityOrdered)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Commandes fournisseurs")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Nouvelle commande", systemImage: "plus") }
                    .disabled(store.suppliers.isEmpty || store.products.isEmpty)
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack { SupplierOrderFormView() }
        }
        .onAppear {
            do {
                try store.reloadSupplierOrders()
                try store.reloadInventory()
            } catch { loadError = error.localizedDescription }
        }
        .alert("Impossible de charger les commandes", isPresented: Binding(
            get: { loadError != nil }, set: { if !$0 { loadError = nil } }
        )) {
            Button("OK", role: .cancel) { loadError = nil }
        } message: { Text(loadError ?? "") }
    }
}

private struct SupplierOrderFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var supplierID = 0
    @State private var productID = 0
    @State private var quantity = "1"
    @State private var unitCost = "0,00"
    @State private var error: String?

    var body: some View {
        Form {
            Section("Fournisseur et référence") {
                Picker("Fournisseur", selection: $supplierID) {
                    ForEach(store.suppliers) { supplier in Text(supplier.name).tag(supplier.id) }
                }
                Picker("Produit catalogue", selection: $productID) {
                    ForEach(store.products) { product in Text(product.name).tag(product.id) }
                }
            }
            Section("Ligne commandée") {
                TextField("Quantité commandée", text: $quantity).keyboardType(.numberPad)
                TextField("Coût unitaire d'achat (€)", text: $unitCost).keyboardType(.decimalPad)
            }
            Section {
                Text("La réception créera une unité de stock distincte pour chaque exemplaire reçu, avec le lien vers cette ligne fournisseur.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouvelle commande")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Créer") { save() }.disabled(store.suppliers.isEmpty || store.products.isEmpty)
            }
        }
        .onAppear {
            if supplierID == 0 { supplierID = store.suppliers.first?.id ?? 0 }
            if productID == 0 { productID = store.products.first?.id ?? 0 }
        }
        .alert("Création impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        guard let quantityValue = Int(quantity), quantityValue > 0 else {
            error = "La quantité doit être un entier supérieur à zéro."
            return
        }
        let raw = unitCost.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: raw), decimal >= 0 else {
            error = "Saisissez un coût unitaire valide."
            return
        }
        let cents = NSDecimalNumber(decimal: decimal * 100).intValue
        do {
            try store.addSupplierOrder(supplierID: supplierID, productID: productID,
                                       quantity: quantityValue, unitCostCents: cents)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}

private struct SupplierOrderDetailView: View {
    @EnvironmentObject private var store: AppStore
    let order: SupplierOrderRecord
    @State private var showingReceipt = false
    @State private var error: String?

    private var currentOrder: SupplierOrderRecord {
        store.supplierOrders.first(where: { $0.id == order.id }) ?? order
    }

    private var remaining: Int {
        max(0, currentOrder.quantityOrdered - currentOrder.quantityReceived)
    }

    var body: some View {
        List {
            Section("Commande") {
                LabeledContent("Numéro", value: currentOrder.orderNumber)
                LabeledContent("Fournisseur", value: currentOrder.supplierName)
                LabeledContent("Produit", value: currentOrder.productName)
                LabeledContent("Statut", value: currentOrder.status.replacingOccurrences(of: "_", with: " "))
                LabeledContent("Quantité commandée", value: String(currentOrder.quantityOrdered))
                LabeledContent("Quantité reçue", value: String(currentOrder.quantityReceived))
                LabeledContent("Coût unitaire", value: VehiclePurchasesView.euros(currentOrder.unitCostCents))
            }
            if remaining > 0 {
                Section {
                    Button { showingReceipt = true } label: {
                        Label("Enregistrer une réception", systemImage: "shippingbox")
                    }
                    Text("Reste à recevoir : \(remaining)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(currentOrder.orderNumber)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingReceipt, onDismiss: {
            do { try store.reloadSupplierOrders() }
            catch { error = error.localizedDescription }
        }) {
            NavigationStack { SupplierReceiptFormView(order: currentOrder, remaining: remaining) }
        }
        .alert("Erreur", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }
}

private struct SupplierReceiptFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let order: SupplierOrderRecord
    let remaining: Int
    @State private var quantity = "1"
    @State private var salePrice = ""
    @State private var locationID = 0
    @State private var error: String?

    var body: some View {
        Form {
            Section("Quantité reçue") {
                TextField("Exemplaires reçus (max. \(remaining))", text: $quantity).keyboardType(.numberPad)
                TextField("Prix de vente par exemplaire (€)", text: $salePrice).keyboardType(.decimalPad)
                Picker("Emplacement", selection: $locationID) {
                    Text("Non rangé").tag(0)
                    ForEach(store.stockLocations) { location in
                        Text("\(location.code) · \(location.name)").tag(location.id)
                    }
                }
            }
            Section {
                Text("Chaque exemplaire reçu sera créé séparément dans le stock, avec sa provenance fournisseur et son mouvement d'entrée.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Réception fournisseur")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Réceptionner") { save() } }
        }
        .onAppear {
            quantity = String(remaining)
            if salePrice.isEmpty { salePrice = String(Decimal(order.unitCostCents) / 100) }
            locationID = store.stockLocations.first?.id ?? 0
        }
        .alert("Réception impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        guard let quantityValue = Int(quantity), quantityValue > 0, quantityValue <= remaining else {
            error = "La quantité reçue doit être comprise entre 1 et \(remaining)."
            return
        }
        let raw = salePrice.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: raw), decimal >= 0 else {
            error = "Saisissez un prix de vente valide."
            return
        }
        let cents = NSDecimalNumber(decimal: decimal * 100).intValue
        do {
            try store.receiveSupplierOrderItem(itemID: order.itemID, quantity: quantityValue,
                                               salePriceCents: cents, locationID: locationID == 0 ? nil : locationID)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


private struct ReturnFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let order: SalesOrderRecord
    @State private var reason = ""
    @State private var condition = ""
    @State private var decision = "remise_en_stock"
    @State private var refund = "0,00"
    @State private var error: String?

    var body: some View {
        Form {
            Section("Retour client") {
                TextField("Motif du retour *", text: $reason, axis: .vertical)
                TextField("État de la pièce au retour", text: $condition)
                Picker("Décision", selection: $decision) {
                    Text("Contrôlée et remise en stock").tag("remise_en_stock")
                    Text("Mise au rebut").tag("rebut")
                }
                TextField("Montant remboursé (€)", text: $refund).keyboardType(.decimalPad)
            }
            Section {
                Text("Le remboursement ne peut pas dépasser les encaissements de la commande. La décision de stock et le remboursement sont conservés dans l'historique.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Retour de pièce")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Valider le retour") { save() }
                    .disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Retour impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let raw = refund.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: raw), decimal >= 0 else {
            error = "Saisissez un montant de remboursement valide."
            return
        }
        let refundCents = NSDecimalNumber(decimal: decimal * 100).intValue
        do {
            try store.recordReturn(orderID: order.id, reason: reason, condition: condition,
                                   decision: decision, refundCents: refundCents)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}


struct MediaAttachmentsView: View {
    @EnvironmentObject private var store: AppStore
    let entityType: String
    let entityID: Int
    @State private var attachments: [MediaAttachmentRecord] = []
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingFileImporter = false
    @State private var error: String?

    var body: some View {
        List {
            Section("Ajouter un fichier") {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("Importer une photo", systemImage: "photo")
                }
                Button {
                    showingFileImporter = true
                } label: {
                    Label("Importer un document", systemImage: "doc")
                }
            }
            Section("Fichiers attachés") {
                if attachments.isEmpty {
                    Text("Aucune photo ni document enregistré.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(attachments) { attachment in
                        HStack(spacing: 12) {
                            Image(systemName: attachment.mimeType.hasPrefix("image/") ? "photo" : "doc.text")
                                .font(.title2).foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(URL(fileURLWithPath: attachment.storagePath).lastPathComponent)
                                    .font(.subheadline.weight(.medium))
                                Text("\(attachment.mimeType) · \(max(1, attachment.fileSize / 1024)) Ko")
                                    .font(.caption).foregroundStyle(.secondary)
                                if !attachment.purpose.isEmpty {
                                    Text(attachment.purpose).font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            Section {
                Text("Les fichiers sont conservés dans le stockage local de l'application. Leur empreinte SHA-256 et leur lien métier sont enregistrés dans SQLite.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Photos et documents")
        .onAppear { reload() }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task { await importPhoto(item) }
        }
        .fileImporter(isPresented: $showingFileImporter,
                      allowedContentTypes: [.image, .pdf],
                      allowsMultipleSelection: true,
                      onCompletion: importDocuments)
        .alert("Import impossible", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func reload() {
        do { attachments = try store.mediaAttachments(entityType: entityType, entityID: entityID) }
        catch { error = error.localizedDescription }
    }

    @MainActor
    private func importPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let source = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: source),
                  let jpeg = image.jpegData(compressionQuality: 0.9) else {
                throw StoreError.execute("La photo sélectionnée ne peut pas être lue.")
            }
            try store.addMedia(data: jpeg, mimeType: "image/jpeg", fileExtension: "jpg",
                               entityType: entityType, entityID: entityID, purpose: "Photo")
            selectedPhoto = nil
            reload()
        } catch { error = error.localizedDescription }
    }

    private func importDocuments(_ result: Result<[URL], Error>) {
        do {
            for url in try result.get() {
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let fileExtension = url.pathExtension.isEmpty ? "bin" : url.pathExtension
                let mimeType = UTType(filenameExtension: fileExtension)?.preferredMIMEType ?? "application/octet-stream"
                try store.addMedia(data: data, mimeType: mimeType, fileExtension: fileExtension,
                                   entityType: entityType, entityID: entityID, purpose: "Document")
            }
            reload()
        } catch { error = error.localizedDescription }
    }
}


private struct StockUnitDetailView: View {
    let unit: StockUnitRecord

    var body: some View {
        List {
            Section("Exemplaire physique") {
                LabeledContent("Référence", value: unit.productName)
                LabeledContent("Statut", value: unit.status.replacingOccurrences(of: "_", with: " "))
                LabeledContent("État", value: unit.condition.isEmpty ? "Non renseigné" : unit.condition)
                LabeledContent("Prix de vente", value: VehiclePurchasesView.euros(unit.salePriceCents))
                LabeledContent("Emplacement", value: unit.locationLabel)
                if !unit.sourceVehicleLabel.isEmpty {
                    LabeledContent("Véhicule source", value: unit.sourceVehicleLabel)
                }
                LabeledContent("Identifiant", value: unit.publicID)
            }
            Section("Code QR") {
                if let qrImage = StockUnitQRCode.make(for: unit.publicID) {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 180, height: 180)
                        .frame(maxWidth: .infinity)
                }
                Text("Le QR code contient uniquement l'identifiant opaque de cet exemplaire.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Photos et documents") {
                NavigationLink {
                    MediaAttachmentsView(entityType: "part_unit", entityID: unit.id)
                } label: {
                    Label("Gérer les pièces jointes", systemImage: "photo.on.rectangle.angled")
                }
            }
        }
        .navigationTitle(unit.productName)
        .navigationBarTitleDisplayMode(.inline)
    }
}


private enum StockUnitQRCode {
    static func make(for identifier: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(identifier.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else {
            return nil
        }
        return UIImage(ciImage: output)
    }
}


struct SearchView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var results: [SearchResultRecord] = []
    @State private var error: String?

    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ContentUnavailableView("Recherche locale", systemImage: "magnifyingglass",
                                       description: Text("Recherchez un véhicule, une pièce, un client, un fournisseur ou une commande."))
            } else if results.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                ForEach(results) { result in
                    NavigationLink {
                        destination(for: result)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(result.title).font(.headline)
                            Text(result.subtitle.isEmpty ? result.entityType : result.subtitle)
                                .font(.caption).foregroundStyle(.secondary)
                            Text(label(for: result.entityType))
                                .font(.caption2).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .navigationTitle("Recherche")
        .searchable(text: $query, prompt: "Immatriculation, VIN, référence, nom…")
        .onChange(of: query) { _, _ in search() }
        .alert("Recherche impossible", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func search() {
        do { results = try store.searchRecords(query) }
        catch { error = error.localizedDescription }
    }

    private func label(for type: String) -> String {
        switch type {
        case "vehicle": return "Véhicule"
        case "product": return "Référence catalogue"
        case "stock": return "Exemplaire en stock"
        case "customer": return "Client"
        case "supplier": return "Fournisseur"
        case "order": return "Commande client"
        case "supplier_order": return "Commande fournisseur"
        default: return type
        }
    }

    @ViewBuilder
    private func destination(for result: SearchResultRecord) -> some View {
        if result.entityType == "vehicle",
           let vehicle = store.vehicles.first(where: { $0.id == result.entityID }) {
            VehicleDetailView(vehicle: vehicle)
        } else if result.entityType == "stock",
                  let unit = store.stockUnits.first(where: { $0.id == result.entityID }) {
            StockUnitDetailView(unit: unit)
        } else if result.entityType == "order",
                  let order = store.salesOrders.first(where: { $0.id == result.entityID }) {
            SalesOrderDetailView(order: order)
        } else if result.entityType == "supplier_order",
                  let order = store.supplierOrders.first(where: { $0.id == result.entityID }) {
            SupplierOrderDetailView(order: order)
        } else {
            SearchResultDetailView(result: result)
        }
    }
}

private struct SearchResultDetailView: View {
    let result: SearchResultRecord

    var body: some View {
        List {
            Section("Résultat") {
                LabeledContent("Type", value: result.entityType)
                LabeledContent("Identifiant", value: String(result.entityID))
                LabeledContent("Désignation", value: result.title)
                if !result.subtitle.isEmpty { LabeledContent("Détail", value: result.subtitle) }
            }
        }
        .navigationTitle(result.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}


private struct ProductDetailView: View {
    @EnvironmentObject private var store: AppStore
    let product: ProductRecord
    @State private var compatibilities: [CompatibilityRecord] = []
    @State private var showingForm = false
    @State private var error: String?

    var body: some View {
        List {
            Section("Référence catalogue") {
                LabeledContent("Désignation", value: product.name)
                if !product.category.isEmpty { LabeledContent("Catégorie", value: product.category) }
                if !product.brand.isEmpty { LabeledContent("Marque", value: product.brand) }
                if !product.reference.isEmpty { LabeledContent("Référence", value: product.reference) }
                if !product.description.isEmpty { Text(product.description) }
            }
            Section("Compatibilités véhicules") {
                if compatibilities.isEmpty {
                    Text("Aucune compatibilité enregistrée.").foregroundStyle(.secondary)
                } else {
                    ForEach(compatibilities) { compatibility in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(compatibility.makeName) \(compatibility.modelName) · \(compatibility.generationName)")
                                .font(.headline)
                            let years = [compatibility.yearFrom.map { String($0) }, compatibility.yearTo.map { String($0) }]
                                .compactMap { $0 }
                            if !years.isEmpty { Text("Années : \(years.joined(separator: "–"))").font(.caption) }
                            let engine = [compatibility.fuel, compatibility.engineCode, compatibility.displacement]
                                .filter { !$0.isEmpty }.joined(separator: " · ")
                            if !engine.isEmpty { Text(engine).font(.caption).foregroundStyle(.secondary) }
                            if !compatibility.notes.isEmpty { Text(compatibility.notes).font(.caption2) }
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .navigationTitle(product.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingForm = true } label: { Label("Ajouter", systemImage: "plus") }
            }
        }
        .sheet(isPresented: $showingForm, onDismiss: { reload() }) {
            NavigationStack { CompatibilityFormView(productID: product.id) }
        }
        .onAppear { reload() }
        .alert("Compatibilités indisponibles", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func reload() {
        do { compatibilities = try store.productCompatibilities(productID: product.id) }
        catch { error = error.localizedDescription }
    }
}

private struct CompatibilityFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let productID: Int
    @State private var make = ""
    @State private var model = ""
    @State private var generation = ""
    @State private var yearFrom = ""
    @State private var yearTo = ""
    @State private var fuel = ""
    @State private var engineCode = ""
    @State private var displacement = ""
    @State private var notes = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Véhicule compatible") {
                TextField("Marque *", text: $make)
                TextField("Modèle *", text: $model)
                TextField("Génération / phase *", text: $generation)
                TextField("Année début", text: $yearFrom).keyboardType(.numberPad)
                TextField("Année fin", text: $yearTo).keyboardType(.numberPad)
            }
            Section("Motorisation (facultatif)") {
                TextField("Carburant", text: $fuel)
                TextField("Code moteur", text: $engineCode)
                TextField("Cylindrée", text: $displacement)
            }
            Section("Notes") { TextField("Précisions", text: $notes, axis: .vertical) }
        }
        .navigationTitle("Nouvelle compatibilité")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }
                    .disabled(make.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              generation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .alert("Compatibilité invalide", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func save() {
        let from = Int(yearFrom)
        let to = Int(yearTo)
        if (!yearFrom.isEmpty && from == nil) || (!yearTo.isEmpty && to == nil) {
            error = "Les années doivent être des nombres entiers."
            return
        }
        if let from, let to, to < from {
            error = "L'année de fin doit être supérieure ou égale à l'année de début."
            return
        }
        do {
            try store.addCompatibility(productID: productID, makeName: make, modelName: model,
                                        generationName: generation, yearFrom: from, yearTo: to,
                                        fuel: fuel, engineCode: engineCode,
                                        displacement: displacement, notes: notes)
            dismiss()
        } catch { error = error.localizedDescription }
    }
}
