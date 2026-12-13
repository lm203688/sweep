import SwiftUI

// MARK: - Runes
//
// Four kinds of error. A rune is only a colour and a mark; the rules live in
// the board, not on the block.

enum Rune: String, CaseIterable, Codable, Hashable {
    case signal
    case latent
    case fault
    case nulled

    var label: String {
        switch self {
        case .signal: return "SIGNAL"
        case .latent: return "LATENT"
        case .fault: return "FAULT"
        case .nulled: return "NULL"
        }
    }

    var color: Color {
        switch self {
        case .signal: return Color(red: 0.42, green: 0.95, blue: 1.0)
        case .latent: return Color(red: 1.0, green: 0.78, blue: 0.42)
        case .fault: return Color(red: 1.0, green: 0.37, blue: 0.64)
        case .nulled: return Color(red: 0.81, green: 0.79, blue: 0.73)
        }
    }

    var glyph: String {
        switch self {
        case .signal: return "waveform.path"
        case .latent: return "diamond"
        case .fault: return "xmark"
        case .nulled: return "square"
        }
    }

    static func from(_ symbol: Character) -> Rune? {
        switch symbol {
        case "S": return .signal
        case "L": return .latent
        case "F": return .fault
        case "N": return .nulled
        default: return nil
        }
    }
}

// MARK: - Geometry

struct GridPoint: Hashable {
    let x: Int
    let y: Int
}

struct Piece: Identifiable, Hashable {
    let id = UUID()
    let cells: [GridPoint]
    let rune: Rune
    let width: Int
    let height: Int

    init(cells: [GridPoint], rune: Rune) {
        self.cells = cells
        self.rune = rune
        self.width = (cells.map { $0.x }.max() ?? 0) + 1
        self.height = (cells.map { $0.y }.max() ?? 0) + 1
    }

    /// The shape catalogue. Eleven small shapes plus the two-heavy ones; the
    /// 3x2 slab shows up rarely because it eats a third of the board.
    static let catalogue: [[GridPoint]] = [
        [GridPoint(x: 0, y: 0)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 0, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 2, y: 0)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 0, y: 1), GridPoint(x: 0, y: 2)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 2, y: 0), GridPoint(x: 2, y: 1)],
        [GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1), GridPoint(x: 2, y: 1), GridPoint(x: 2, y: 0)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 0, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 1, y: 1)],
        [GridPoint(x: 1, y: 0), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 2, y: 0), GridPoint(x: 1, y: 1)],
        [GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1), GridPoint(x: 1, y: 0), GridPoint(x: 1, y: 2)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1), GridPoint(x: 1, y: 2)],
        [GridPoint(x: 1, y: 0), GridPoint(x: 1, y: 1), GridPoint(x: 0, y: 1), GridPoint(x: 0, y: 2)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 2, y: 0),
         GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 1), GridPoint(x: 2, y: 1)],
        [GridPoint(x: 0, y: 0), GridPoint(x: 1, y: 0), GridPoint(x: 1, y: 1), GridPoint(x: 2, y: 1)]
    ]
}

// MARK: - Determinism

struct StackRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum StackSeed {
    /// FNV-1a, same construction as the prototypes so the web build and the
    /// native build hand out the same daily grid.
    static func hash(_ text: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in Array(text.utf8) {
            h ^= UInt64(byte)
            h = h &* 0x0000_0100_0000_01B3
        }
        return h
    }

    static func dayKey(for date: Date = Date()) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt.string(from: date)
    }

    static func dailySeed(dayKey: String) -> UInt64 {
        hash("STACK" + dayKey)
    }

    static func hex(_ seed: UInt64) -> String {
        let text = String(seed, radix: 16, uppercase: true)
        return String(text.suffix(6))
    }
}
