import SwiftUI

// MARK: - Field geometry

/// Everything in the arena is expressed in normalized 0...1 space so the same
/// simulation renders on any screen size.
struct Vec2: Equatable {
    var x: Double
    var y: Double

    static let zero = Vec2(x: 0, y: 0)

    var length: Double { (x * x + y * y).squareRoot() }

    func distance(to other: Vec2) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return (dx * dx + dy * dy).squareRoot()
    }

    func normalized() -> Vec2 {
        let l = length
        guard l > 0.000001 else { return .zero }
        return Vec2(x: x / l, y: y / l)
    }

    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec2, s: Double) -> Vec2 { Vec2(x: a.x * s, y: a.y * s) }
}

// MARK: - Probes (the player's weapons)

enum ProbeKind: String, CaseIterable, Identifiable {
    case tracer = "TRACER"
    case split = "SPLIT"
    case spine = "SPINE"
    case halo = "HALO"

    var id: String { rawValue }

    var tint: Color {
        switch self {
        case .tracer: return Palette.signal
        case .split: return Palette.patch
        case .spine: return Palette.warn
        default: return Palette.quiet
        }
    }

    var glyph: String {
        switch self {
        case .tracer: return "arrow.up.right"
        case .split: return "arrow.triangle.branch"
        case .spine: return "line.diagonal"
        default: return "circle.dashed"
        }
    }

    var note: String {
        switch self {
        case .tracer: return "Single hard shot"
        case .split: return "Twin shots, short reach"
        case .spine: return "Pierces three errors"
        default: return "Orbits and grinds"
        }
    }
}

struct Probe: Identifiable, Equatable {
    let id: Int
    var kind: ProbeKind
    var level: Int          // 1...3
    var cooldown: Double    // seconds until next shot

    var interval: Double {
        switch kind {
        case .tracer: return 0.62 - Double(level) * 0.09
        case .split: return 0.78 - Double(level) * 0.10
        case .spine: return 0.95 - Double(level) * 0.12
        default: return 0.42 - Double(level) * 0.05
        }
    }

    var damage: Double {
        switch kind {
        case .tracer: return 1.0 + Double(level) * 0.45
        case .split: return 0.7 + Double(level) * 0.35
        case .spine: return 0.9 + Double(level) * 0.40
        default: return 0.25 + Double(level) * 0.18
        }
    }
}

// MARK: - Errors (the enemies)

enum ErrorKind: String, CaseIterable {
    case syntax
    case timer
    case drift
    case nullref

    var tint: Color {
        switch self {
        case .syntax: return Palette.warn
        case .timer: return Palette.patch
        case .drift: return Palette.signal
        default: return Palette.quiet
        }
    }

    var glyph: String {
        switch self {
        case .syntax: return "xmark"
        case .timer: return "hourglass.bottomhalf.filled"
        case .drift: return "arrow.left.arrow.right"
        default: return "questionmark"
        }
    }

    var radius: Double {
        switch self {
        case .syntax: return 0.022
        case .timer: return 0.020
        case .drift: return 0.026
        default: return 0.019
        }
    }

    var speed: Double {
        switch self {
        case .syntax: return 0.055
        case .timer: return 0.072
        case .drift: return 0.038
        default: return 0.061
        }
    }

    var hp: Double {
        switch self {
        case .syntax: return 1.4
        case .timer: return 1.0
        case .drift: return 3.2
        default: return 1.2
        }
    }
}

struct ErrorBody: Identifiable {
    let id: Int
    var kind: ErrorKind
    var pos: Vec2
    var vel: Vec2
    var hp: Double
    var age: Double
    var wobble: Double
}

// MARK: - Shots, orbs and sparks

struct Dart: Identifiable {
    let id: Int
    var pos: Vec2
    var vel: Vec2
    var damage: Double
    var pierce: Int
    var tint: Color
    var life: Double
}

struct Orb: Identifiable {
    let id: Int
    var kind: ProbeKind
    var pos: Vec2
    var drift: Vec2
    var age: Double
}

struct Spark: Identifiable {
    let id: Int
    var pos: Vec2
    var vel: Vec2
    var age: Double
    var life: Double
    var tint: Color
}

// MARK: - Patches (the between-wave choices)

enum PatchKind: String, CaseIterable, Identifiable {
    case fireRate
    case damage
    case shield
    case magnet
    case extraProbe
    case fuse

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fireRate: return "Faster clocks"
        case .damage: return "Sharper probes"
        case .shield: return "One more shield"
        case .magnet: return "Field pull"
        case .extraProbe: return "Spawn a probe"
        case .fuse: return "Deep fusion"
        }
    }

    var detail: String {
        switch self {
        case .fireRate: return "All probes fire 15% sooner."
        case .damage: return "+20% probe damage for this run."
        case .shield: return "Restores one shield, up to six."
        case .magnet: return "Orbs drift toward you from further out."
        case .extraProbe: return "Adds a random probe at level one."
        case .fuse: return "Your weakest probe gains a level."
        }
    }

    var glyph: String {
        switch self {
        case .fireRate: return "timer"
        case .damage: return "bolt.fill"
        case .shield: return "shield.lefthalf.filled"
        case .magnet: return "target"
        case .extraProbe: return "plus.circle"
        case .fuse: return "square.stack.3d.up"
        }
    }
}

// MARK: - Determinism

/// Small deterministic generator so a run can be replayed from a seed.
struct SweepRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double {
        Double(next() % 1_000_000) / 1_000_000.0
    }

    mutating func range(_ lo: Double, _ hi: Double) -> Double {
        lo + unit() * (hi - lo)
    }

    mutating func int(_ lo: Int, _ hi: Int) -> Int {
        guard hi > lo else { return lo }
        return lo + Int(next() % UInt64(hi - lo + 1))
    }
}

enum SweepSeed {
    /// FNV-1a over the calendar day, so every player meets the same field today.
    static func dayKey(for date: Date = Date(), calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
        return day
    }

    static func value(for key: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for scalar in key.unicodeScalars {
            hash ^= UInt64(scalar.value)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}

// MARK: - Palette

enum Palette {
    static let ink = Ink.ground
    static let face = Ink.panel
    static let rule = Ink.rule
    static let signal = Ink.accent
    static let patch = Ink.latent
    static let warn = Color(red: 1.0, green: 0.38, blue: 0.46)
    static let quiet = Color(red: 0.72, green: 0.75, blue: 0.80)
    static let paper = Ink.body
}
