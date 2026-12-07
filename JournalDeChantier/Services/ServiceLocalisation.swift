import CoreLocation
import Observation

@MainActor
@Observable
final class ServiceLocalisation: NSObject, CLLocationManagerDelegate {
    private let gestionnaire = CLLocationManager()
    private(set) var position: PositionChantier?
    private(set) var message: String?
    private(set) var rechercheEnCours = false

    override init() {
        super.init()
        gestionnaire.delegate = self
        gestionnaire.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    func actualiser() {
        message = nil
        rechercheEnCours = true
        switch gestionnaire.authorizationStatus {
        case .notDetermined:
            gestionnaire.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            gestionnaire.requestLocation()
        case .restricted, .denied:
            rechercheEnCours = false
            message = "La localisation est indisponible. Vous pouvez placer le repère sur la carte."
        @unknown default:
            rechercheEnCours = false
            message = "Autorisation de localisation inconnue."
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard rechercheEnCours, manager.authorizationStatus != .notDetermined else {
            return
        }
        actualiser()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        rechercheEnCours = false
        guard let coordonnees = locations.last?.coordinate else {
            return
        }
        position = PositionChantier(latitude: coordonnees.latitude, longitude: coordonnees.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        rechercheEnCours = false
        message = "Position introuvable. Vous pouvez réessayer ou placer le repère sur la carte."
    }
}

extension ServiceLocalisation {
    static func adresse(pour position: PositionChantier) async throws -> String? {
        let point = CLLocation(latitude: position.latitude, longitude: position.longitude)
        let reperes = try await CLGeocoder().reverseGeocodeLocation(point)
        guard let repere = reperes.first else {
            return nil
        }

        let elementsRue = [repere.subThoroughfare, repere.thoroughfare].compactMap { $0 }
        let rue = elementsRue.joined(separator: " ")
        let lieu: String?
        if rue.isEmpty {
            lieu = repere.areasOfInterest?.first ?? repere.subLocality
        } else {
            lieu = rue
        }

        var elementsAdresse: [String] = []
        for element in [lieu, repere.locality, repere.administrativeArea] {
            if let element, !element.isEmpty {
                elementsAdresse.append(element)
            }
        }
        guard !elementsAdresse.isEmpty else {
            return nil
        }
        return elementsAdresse.joined(separator: ", ")
    }
}
