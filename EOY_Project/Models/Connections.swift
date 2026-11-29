import Foundation

// Calendar connection only stores a boolean + provider here.
struct Connections: Codable {
    var calendarConnected: Bool = false
    var calendarProvider: String? // "apple" | "google" | "outlook"
}
