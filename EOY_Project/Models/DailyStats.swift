import FirebaseFirestore

struct DailyStats: Codable {
    var steps: Int = 0
    var stepGoal: Int = 8000
    var rewardedWalkSteps: Int = 0
    var walkHappinessEarned: Int = 0
    var tasksCompleted: Int = 0
    var taskGoal: Int = 0 // number of tasks due today
    var careDone: Bool = false
    var ringsClosed: Rings = Rings()
    var bonusPointsEarned: Int = 0

    struct Rings: Codable {
        var walk: Bool = false
        var tasks: Bool = false
        var care: Bool = false
    }
}

// The walk screen's transaction creates today's doc with only a few fields. Strict decoding
// threw on the rest, fetchToday fell back to an empty DailyStats, and the next save reset
// steps to 0. Missing fields now fall back to their defaults instead.
extension DailyStats {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = DailyStats()
        steps = try c.decodeIfPresent(Int.self, forKey: .steps) ?? d.steps
        stepGoal = try c.decodeIfPresent(Int.self, forKey: .stepGoal) ?? d.stepGoal
        rewardedWalkSteps = try c.decodeIfPresent(Int.self, forKey: .rewardedWalkSteps) ?? d.rewardedWalkSteps
        walkHappinessEarned = try c.decodeIfPresent(Int.self, forKey: .walkHappinessEarned) ?? d.walkHappinessEarned
        tasksCompleted = try c.decodeIfPresent(Int.self, forKey: .tasksCompleted) ?? d.tasksCompleted
        taskGoal = try c.decodeIfPresent(Int.self, forKey: .taskGoal) ?? d.taskGoal
        careDone = try c.decodeIfPresent(Bool.self, forKey: .careDone) ?? d.careDone
        ringsClosed = try c.decodeIfPresent(Rings.self, forKey: .ringsClosed) ?? d.ringsClosed
        bonusPointsEarned = try c.decodeIfPresent(Int.self, forKey: .bonusPointsEarned) ?? d.bonusPointsEarned
    }
}
