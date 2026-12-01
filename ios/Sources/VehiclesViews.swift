import SwiftUI

struct VehiclesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingForm = false
    @State private var loadError: String?

    var body: some View {
        Group {
            if store.vehicles.isEmpty {
                ContentUnavailableView(
                    "Aucun véhicule",
                    systemImage: "car",
                    description: Text("Ajoutez le premier véhicule pour commencer votre inventaire.")
                )
            } else {
                List(store.vehicles) { vehicle in
                    NavigationLink {
                        VehicleDetailView(vehicle: vehicle)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text([vehicle.make, vehicle.model].filter { !$0.isEmpty }.joined(separator: " "))
                                    .font(.headline)
                                Spacer()
                                Text(vehicle.status.replacingOccurrences(of: "_", with: " "))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            HStack(spacing: 10) {
                                if let year = vehicle.year { Text(String(year)) }
                                if !vehicle.registration.isEmpty { Text(vehicle.registration.uppercased()) }
                                if let mileage = vehicle.mileage { Text("\(mileage.formatted()) km") }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            if !vehicle.vin.isEmpty {
                                Text("VIN · \(vehicle.vin)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Véhicules")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    VehiclePurchasesView()
                } label: {
                    Label("Achats", systemImage: "eurosign.circle")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingForm = true
                } label: {
                    Label("Ajouter", systemImage: "plus")
                }
                .accessibilityHint("Ajouter un véhicule au parc")
            }
        }
        .sheet(isPresented: $showingForm) {
            NavigationStack {
                VehicleFormView()
            }
        }
        .alert("Impossible de charger les véhicules", isPresented: Binding(
            get: { loadError != nil },
            set: { if !$0 { loadError = nil } }
        )) {
            Button("OK", role: .cancel) { loadError = nil }
        } message: {
            Text(loadError ?? "")
        }
        .onAppear {
            do { try store.reloadVehicles() }
            catch { loadError = error.localizedDescription }
        }
    }
}

struct VehicleFormView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var make = ""
    @State private var model = ""
    @State private var year = ""
    @State private var registration = ""
    @State private var vin = ""
    @State private var mileage = ""
    @State private var fuel = "Diesel"
    @State private var errorMessage: String?

    private let fuels = ["Diesel", "Essence", "Hybride", "Électrique", "GPL", "Autre"]

    var body: some View {
        Form {
            Section("Identification") {
                TextField("Marque *", text: $make)
                    .textInputAutocapitalization(.words)
                TextField("Modèle *", text: $model)
                    .textInputAutocapitalization(.words)
                TextField("Année", text: $year)
                    .keyboardType(.numberPad)
                TextField("Immatriculation", text: $registration)
                    .textInputAutocapitalization(.characters)
                TextField("Numéro VIN", text: $vin)
                    .textInputAutocapitalization(.characters)
            }
            Section("Caractéristiques") {
                TextField("Kilométrage", text: $mileage)
                    .keyboardType(.numberPad)
                Picker("Carburant", selection: $fuel) {
                    ForEach(fuels, id: \.self) { Text($0) }
                }
            }
            Section {
                Text("Les champs marqués * sont obligatoires. Le véhicule sera enregistré uniquement sur cet iPhone.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nouveau véhicule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") { save() }
                    .disabled(make.trimmingCharacters(in: .whitespaces).isEmpty ||
                              model.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .alert("Enregistrement impossible", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func save() {
        let parsedYear = Int(year)
        let parsedMileage = Int(mileage)
        if (!year.isEmpty && parsedYear == nil) || (!mileage.isEmpty && parsedMileage == nil) {
            errorMessage = "L’année et le kilométrage doivent être des nombres entiers."
            return
        }
        if let parsedYear, !(1886...2100).contains(parsedYear) {
            errorMessage = "Vérifiez l’année du véhicule."
            return
        }
        if let parsedMileage, parsedMileage < 0 {
            errorMessage = "Le kilométrage ne peut pas être négatif."
            return
        }
        do {
            try store.addVehicle(
                make: make.trimmingCharacters(in: .whitespacesAndNewlines),
                model: model.trimmingCharacters(in: .whitespacesAndNewlines),
                year: parsedYear,
                registration: registration.trimmingCharacters(in: .whitespacesAndNewlines),
                vin: vin.trimmingCharacters(in: .whitespacesAndNewlines),
                mileage: parsedMileage,
                fuel: fuel
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}


struct VehicleDetailView: View {
    let vehicle: Vehicle

    var body: some View {
        List {
            Section("Identification") {
                LabeledContent("Marque", value: vehicle.make)
                LabeledContent("Modèle", value: vehicle.model)
                if let year = vehicle.year { LabeledContent("Année", value: String(year)) }
                if !vehicle.registration.isEmpty { LabeledContent("Immatriculation", value: vehicle.registration) }
                if !vehicle.vin.isEmpty { LabeledContent("VIN", value: vehicle.vin) }
            }
            Section("Caractéristiques") {
                if let mileage = vehicle.mileage { LabeledContent("Kilométrage", value: "\(mileage.formatted()) km") }
                if !vehicle.fuel.isEmpty { LabeledContent("Carburant", value: vehicle.fuel) }
                LabeledContent("Statut", value: vehicle.status.replacingOccurrences(of: "_", with: " "))
            }
            Section("Photos et documents") {
                NavigationLink {
                    MediaAttachmentsView(entityType: "vehicle", entityID: vehicle.id)
                } label: {
                    Label("Gérer les pièces jointes", systemImage: "photo.on.rectangle.angled")
                }
            }
        }
        .navigationTitle("\(vehicle.make) \(vehicle.model)")
        .navigationBarTitleDisplayMode(.inline)
    }
}
