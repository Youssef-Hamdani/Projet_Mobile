import Foundation

protocol MeteoService {
    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie
}

struct OpenMeteoService: MeteoService {
    func obtenir(position: PositionChantier, jour: String, fuseau: String) async throws -> MeteoSaisie {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: fuseau) ?? .gmt
        let limite = calendrier.date(byAdding: .day, value: -7, to: .now) ?? .distantPast
        let premierJourRecent = JourChantier.cle(pour: limite, fuseau: fuseau)

        // Le point d’accès dépend du jour civil demandé dans le fuseau du chantier.
        var composants = URLComponents()
        composants.scheme = "https"
        if jour < premierJourRecent {
            composants.host = "archive-api.open-meteo.com"
            composants.path = "/v1/archive"
        } else {
            composants.host = "api.open-meteo.com"
            composants.path = "/v1/forecast"
        }
        composants.queryItems = [
            URLQueryItem(name: "latitude", value: String(position.latitude)),
            URLQueryItem(name: "longitude", value: String(position.longitude)),
            URLQueryItem(name: "daily", value: "temperature_2m_mean,precipitation_sum,weather_code"),
            URLQueryItem(name: "timezone", value: fuseau),
            URLQueryItem(name: "start_date", value: jour),
            URLQueryItem(name: "end_date", value: jour)
        ]
        guard let url = composants.url else {
            throw ErreurService.meteoIndisponible
        }

        let requete = URLRequest(url: url, timeoutInterval: 10)
        let (donnees, reponse) = try await URLSession.shared.data(for: requete)
        guard let reponseHTTP = reponse as? HTTPURLResponse, (200..<300).contains(reponseHTTP.statusCode) else {
            throw ErreurService.meteoIndisponible
        }

        let reponseMeteo = try JSONDecoder().decode(Reponse.self, from: donnees)
        let valeurs = reponseMeteo.daily
        // L’API renvoie un tableau par mesure, même pour un seul jour. La première valeur peut être nulle.
        let temperature = valeurs.temperature.first ?? nil
        let precipitations = valeurs.precipitations.first ?? nil
        let code = valeurs.code.first ?? nil
        guard temperature != nil || precipitations != nil || code != nil else {
            throw ErreurService.meteoIndisponible
        }
        return MeteoSaisie(
            temperature: temperature,
            precipitations: precipitations,
            conditions: code.map(description),
            source: .api,
            modifieeManuellement: false
        )
    }

    private func description(_ code: Int) -> String {
        switch code {
        case 0:
            "Ciel dégagé"
        case 1...3:
            "Nuageux"
        case 45, 48:
            "Brouillard"
        case 51...57:
            "Bruine"
        case 61...67, 80...82:
            "Pluie"
        case 71...77, 85, 86:
            "Neige"
        case 95...99:
            "Orage"
        default:
            "Conditions inconnues"
        }
    }

    private struct Reponse: Decodable {
        let daily: Valeurs
    }

    private struct Valeurs: Decodable {
        let temperature: [Double?]
        let precipitations: [Double?]
        let code: [Int?]

        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m_mean"
            case precipitations = "precipitation_sum"
            case code = "weather_code"
        }
    }
}
