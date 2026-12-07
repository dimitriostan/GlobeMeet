import Foundation
import CoreLocation

/// A location on the globe with the time zone used for all meeting calculations.
struct Place: Identifiable, Hashable, Codable, Sendable {
    var id: String { "\(name)|\(timeZoneIdentifier)" }
    let name: String
    let detail: String
    let timeZoneIdentifier: String
    let latitude: Double
    let longitude: Double

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? .current
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Short zone label such as "CST" or "GMT+8" for the given moment.
    func zoneAbbreviation(at date: Date) -> String {
        timeZone.abbreviation(for: date) ?? timeZoneIdentifier
    }

    /// Offset from UTC formatted like "UTC+8" or "UTC−5:30".
    func utcOffsetLabel(at date: Date) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        let sign = seconds >= 0 ? "+" : "−"
        let hours = abs(seconds) / 3600
        let minutes = (abs(seconds) % 3600) / 60
        return minutes == 0 ? "UTC\(sign)\(hours)" : "UTC\(sign)\(hours):\(String(format: "%02d", minutes))"
    }
}

extension Place {
    /// Popular business hubs available instantly, even without a network connection.
    static let popular: [Place] = [
        Place(name: "New York", detail: "United States", timeZoneIdentifier: "America/New_York", latitude: 40.7128, longitude: -74.0060),
        Place(name: "Cupertino", detail: "California, United States", timeZoneIdentifier: "America/Los_Angeles", latitude: 37.3230, longitude: -122.0322),
        Place(name: "Los Angeles", detail: "United States", timeZoneIdentifier: "America/Los_Angeles", latitude: 34.0522, longitude: -118.2437),
        Place(name: "Chicago", detail: "United States", timeZoneIdentifier: "America/Chicago", latitude: 41.8781, longitude: -87.6298),
        Place(name: "Denver", detail: "United States", timeZoneIdentifier: "America/Denver", latitude: 39.7392, longitude: -104.9903),
        Place(name: "Beijing", detail: "China", timeZoneIdentifier: "Asia/Shanghai", latitude: 39.9042, longitude: 116.4074),
        Place(name: "Shanghai", detail: "China", timeZoneIdentifier: "Asia/Shanghai", latitude: 31.2304, longitude: 121.4737),
        Place(name: "Shenzhen", detail: "China", timeZoneIdentifier: "Asia/Shanghai", latitude: 22.5431, longitude: 114.0579),
        Place(name: "Guangzhou", detail: "China", timeZoneIdentifier: "Asia/Shanghai", latitude: 23.1291, longitude: 113.2644),
        Place(name: "Hong Kong", detail: "China", timeZoneIdentifier: "Asia/Hong_Kong", latitude: 22.3193, longitude: 114.1694),
        Place(name: "Taipei", detail: "Taiwan", timeZoneIdentifier: "Asia/Taipei", latitude: 25.0330, longitude: 121.5654),
        Place(name: "Tokyo", detail: "Japan", timeZoneIdentifier: "Asia/Tokyo", latitude: 35.6762, longitude: 139.6503),
        Place(name: "Seoul", detail: "South Korea", timeZoneIdentifier: "Asia/Seoul", latitude: 37.5665, longitude: 126.9780),
        Place(name: "Singapore", detail: "Singapore", timeZoneIdentifier: "Asia/Singapore", latitude: 1.3521, longitude: 103.8198),
        Place(name: "Mumbai", detail: "India", timeZoneIdentifier: "Asia/Kolkata", latitude: 19.0760, longitude: 72.8777),
        Place(name: "Dubai", detail: "United Arab Emirates", timeZoneIdentifier: "Asia/Dubai", latitude: 25.2048, longitude: 55.2708),
        Place(name: "London", detail: "United Kingdom", timeZoneIdentifier: "Europe/London", latitude: 51.5074, longitude: -0.1278),
        Place(name: "Paris", detail: "France", timeZoneIdentifier: "Europe/Paris", latitude: 48.8566, longitude: 2.3522),
        Place(name: "Berlin", detail: "Germany", timeZoneIdentifier: "Europe/Berlin", latitude: 52.5200, longitude: 13.4050),
        Place(name: "Athens", detail: "Greece", timeZoneIdentifier: "Europe/Athens", latitude: 37.9838, longitude: 23.7275),
        Place(name: "São Paulo", detail: "Brazil", timeZoneIdentifier: "America/Sao_Paulo", latitude: -23.5505, longitude: -46.6333),
        Place(name: "Mexico City", detail: "Mexico", timeZoneIdentifier: "America/Mexico_City", latitude: 19.4326, longitude: -99.1332),
        Place(name: "Sydney", detail: "Australia", timeZoneIdentifier: "Australia/Sydney", latitude: -33.8688, longitude: 151.2093),
    ]

    static let newYork = popular[0]
    static let cupertino = popular[1]
    static let shanghai = popular.first { $0.name == "Shanghai" } ?? popular[0]
}
