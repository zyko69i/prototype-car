import SwiftUI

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
