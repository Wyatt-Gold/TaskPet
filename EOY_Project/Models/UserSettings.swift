import Foundation

struct UserSettings: Codable {
    var darkMode: Bool = false
    var notificationsEnabled: Bool = true
    var stepGoal: Int = 8000
    var taskGoal: Int = 5
}

// Missing fields (e.g. on accounts made before taskGoal existed) use the defaults
// instead of failing the whole profile read.
extension UserSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = UserSettings()
        darkMode = try c.decodeIfPresent(Bool.self, forKey: .darkMode) ?? d.darkMode
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? d.notificationsEnabled
        stepGoal = try c.decodeIfPresent(Int.self, forKey: .stepGoal) ?? d.stepGoal
        taskGoal = try c.decodeIfPresent(Int.self, forKey: .taskGoal) ?? d.taskGoal
    }
}
