import SwiftUI

// MARK: - Local record
//
// Only three things persist: two best scores, the days the desk was opened,
// and today's result so the card can show it back.

final class StackProgress: ObservableObject {
    @Published private(set) var bestDaily: Int
    @Published private(set) var bestEndless: Int
    @Published private(set) var daysOpened: Int
    @Published private(set) var lastDailyKey: String
    @Published private(set) var lastDailyScore: Int

    private let defaults = UserDefaults.standard

    private enum Key {
        static let bestDaily = "stack.best.daily"
        static let bestEndless = "stack.best.endless"
        static let days = "stack.days"
        static let lastKey = "stack.daily.key"
        static let lastScore = "stack.daily.score"
    }

    init() {
        bestDaily = defaults.integer(forKey: Key.bestDaily)
        bestEndless = defaults.integer(forKey: Key.bestEndless)
        daysOpened = defaults.integer(forKey: Key.days)
        lastDailyKey = defaults.string(forKey: Key.lastKey) ?? ""
        lastDailyScore = defaults.integer(forKey: Key.lastScore)
    }

    func record(mode: StackGame.Mode, score: Int, dayKey: String?) {
        if mode == .endless {
            if score > bestEndless {
                bestEndless = score
                defaults.set(score, forKey: Key.bestEndless)
            }
        } else {
            if score > bestDaily {
                bestDaily = score
                defaults.set(score, forKey: Key.bestDaily)
            }
            if let dayKey {
                if dayKey != lastDailyKey {
                    lastDailyKey = dayKey
                    lastDailyScore = score
                    daysOpened += 1
                    defaults.set(dayKey, forKey: Key.lastKey)
                    defaults.set(score, forKey: Key.lastScore)
                    defaults.set(daysOpened, forKey: Key.days)
                } else if score > lastDailyScore {
                    lastDailyScore = score
                    defaults.set(score, forKey: Key.lastScore)
                }
            }
        }
    }

    func score(for dayKey: String) -> Int? {
        guard dayKey == lastDailyKey, lastDailyScore > 0 else { return nil }
        return lastDailyScore
    }
}
