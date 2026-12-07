import CoreLocation
import MapKit
import SwiftUI

struct PositionPicker: View {
    // Le formulaire reçoit la position seulement à la confirmation. La carte garde sa sélection provisoire.
    @Binding var position: PositionChantier?
    @Environment(\.dismiss) private var fermer
    @State private var localisation = ServiceLocalisation()
    @State private var selection: PositionChantier?
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        NavigationStack {
            MapReader { lecteur in
                Map(position: $camera) {
                    if let selection {
                        Marker("Position choisie", coordinate: coordonnees(selection))
                    }
                }
                .onTapGesture { point in
                    if let coordonnee = lecteur.convert(point, from: .local) {
                        selection = PositionChantier(
                            latitude: coordonnee.latitude,
                            longitude: coordonnee.longitude
                        )
                    }
                }
                .accessibilityIdentifier("projectLocationMap")
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if let selection {
                        LibellePositionChantier(position: selection)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                    } else {
                        Text("Touchez la carte pour choisir un emplacement.")
                            .font(.footnote)
                    }
                    Button("Utiliser ma position", systemImage: "location") {
                        localisation.actualiser()
                    }
                    .disabled(localisation.rechercheEnCours)
                    .accessibilityIdentifier("useGPSButton")
                    if let message = localisation.message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(.regularMaterial)
            }
            .navigationTitle("Position")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") {
                        fermer()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Choisir") {
                        position = selection
                        fermer()
                    }
                    .disabled(selection == nil)
                    .accessibilityIdentifier("confirmLocationButton")
                }
            }
            .onAppear {
                selection = position
                centrer(sur: position ?? PositionChantier(latitude: 45.5019, longitude: -73.5674))
            }
            .onChange(of: localisation.position) { _, nouvelle in
                if let nouvelle {
                    selection = nouvelle
                    centrer(sur: nouvelle)
                }
            }
        }
    }

    private func coordonnees(_ position: PositionChantier) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: position.latitude, longitude: position.longitude)
    }

    private func centrer(sur position: PositionChantier) {
        camera = .region(
            MKCoordinateRegion(
                center: coordonnees(position),
                span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
            )
        )
    }
}

struct LibellePositionChantier: View {
    let position: PositionChantier
    @State private var adresse: String?

    var body: some View {
        Label(adresse ?? "Emplacement repéré sur la carte", systemImage: "mappin.and.ellipse")
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("selectedLocationLabel")
            .task(id: position) {
                adresse = nil
                do {
                    try await Task.sleep(for: .milliseconds(250))
                    let resultat = try await ServiceLocalisation.adresse(pour: position)
                    if !Task.isCancelled {
                        adresse = resultat
                    }
                } catch {
                    // Le repère et les coordonnées restent utilisables hors ligne.
                }
            }
    }
}
