import Foundation

struct JournalEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var date: Date
    var siteName: String
    var summary: String
    var weather: Weather

    enum Weather: String, Codable, CaseIterable, Identifiable {
        case sunny = "Ensoleillé"
        case cloudy = "Nuageux"
        case rainy = "Pluvieux"

        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .sunny: "sun.max.fill"
            case .cloudy: "cloud.fill"
            case .rainy: "cloud.rain.fill"
            }
        }
    }
}
