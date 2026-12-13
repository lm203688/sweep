import Foundation

/// Local-only progress. Nothing leaves the device.
enum ProgressStore {
    private static let bestKey = "sweep.best"
    private static let runsKey = "sweep.runs"
    private static let clearsKey = "sweep.clears"
    private static let lastKey = "sweep.lastField"

    static var best: Int {
        UserDefaults.standard.integer(forKey: bestKey)
    }

    static var runs: Int {
        UserDefaults.standard.integer(forKey: runsKey)
    }

    static var clears: Int {
        UserDefaults.standard.integer(forKey: clearsKey)
    }

    static var lastField: String {
        UserDefaults.standard.string(forKey: lastKey) ?? ""
    }

    static func record(score: Int, cleared: Bool, seconds: Int) {
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: runsKey) + 1, forKey: runsKey)
        if cleared {
            defaults.set(defaults.integer(forKey: clearsKey) + 1, forKey: clearsKey)
        }
        if score > defaults.integer(forKey: bestKey) {
            defaults.set(score, forKey: bestKey)
        }
        defaults.set(SweepSeed.dayKey(), forKey: lastKey)
    }
}
