import SwiftUI
import Combine

/// The whole run lives here. The view only renders what this class exposes,
/// so gameplay stays testable and deterministic from a seed.
final class SweepGame: ObservableObject {

    enum Phase: Equatable {
        case idle
        case running
        case choice
        case cleared
        case lost
    }

    static let runLength: Double = 180
    static let fieldsPerPatch: Double = 45

    // MARK: Published (drives the HUD and overlays)

    @Published var phase: Phase = .idle
    @Published var score: Int = 0
    @Published var kills: Int = 0
    @Published var shield: Int = 3
    @Published var elapsed: Double = 0
    @Published var wave: Int = 1
    @Published var probes: [Probe] = []
    @Published var choiceOptions: [PatchKind] = []
    @Published var banner: String = ""
    @Published var fieldName: String = ""
    /// Bumped every simulation step so the canvas redraws.
    @Published var renderTick: Int = 0

    // MARK: Simulation state (read by the canvas)

    private(set) var player: Vec2 = Vec2(x: 0.5, y: 0.74)
    private(set) var playerTarget: Vec2 = Vec2(x: 0.5, y: 0.74)
    private(set) var errors: [ErrorBody] = []
    private(set) var darts: [Dart] = []
    private(set) var orbs: [Orb] = []
    private(set) var sparks: [Spark] = []
    private(set) var haloAngle: Double = 0
    private(set) var shake: Double = 0
    private(set) var fusionPulse: Double = 0
    /// Screenshot fixtures hold their authored state instead of simulating.
    private(set) var frozen = false

    var bestScore: Int = 0
    var runs: Int = 0

    // MARK: Tunables changed by patches

    private var fireRate: Double = 1.0
    private var damageScale: Double = 1.0
    private var magnetRange: Double = 0.05
    private var hasExtension = false

    // MARK: Private

    private var rng = SweepRandom(seed: 1)
    private var nextID = 1
    private var spawnClock: Double = 0
    private var burstClock: Double = 0
    private var bannerClock: Double = 0
    private var patchIndex = 0
    private var haloClock: Double = 0
    private var lastPhaseBeforeChoice: Phase = .running

    private func takeID() -> Int {
        defer { nextID += 1 }
        return nextID
    }

    // MARK: Run lifecycle

    func reset(fieldName: String, seed: UInt64, probeSeed: [ProbeKind] = [.tracer, .split]) {
        self.fieldName = fieldName
        rng = SweepRandom(seed: seed)
        nextID = 1
        phase = .running
        score = 0
        kills = 0
        shield = 3
        elapsed = 0
        wave = 1
        player = Vec2(x: 0.5, y: 0.75)
        playerTarget = player
        errors.removeAll()
        darts.removeAll()
        orbs.removeAll()
        sparks.removeAll()
        spawnClock = 0.6
        burstClock = 30
        bannerClock = 0
        banner = ""
        patchIndex = 0
        haloAngle = 0
        haloClock = 0
        fireRate = 1.0
        damageScale = 1.0
        magnetRange = 0.05
        hasExtension = false
        choiceOptions = []
        probes = probeSeed.enumerated().map { index, kind in
            Probe(id: index + 1, kind: kind, level: 1, cooldown: Double(index) * 0.2)
        }
        nextID = probes.count + 1
        renderTick += 1
    }

    func startRun(dayKey: String) {
        reset(fieldName: dayKey, seed: SweepSeed.value(for: "sweep-" + dayKey))
    }

    func resume(after choice: Bool = true) {
        phase = .running
        choiceOptions = []
        renderTick += 1
    }

    // MARK: Input

    func drag(by delta: Vec2, in size: CGSize) {
        guard phase == .running, size.width > 0, size.height > 0 else { return }
        let scale = 1.0 / min(size.width, size.height)
        playerTarget = Vec2(
            x: min(max(playerTarget.x + delta.x * scale, 0.05), 0.95),
            y: min(max(playerTarget.y + delta.y * scale, 0.10), 0.94)
        )
    }

    // MARK: Tick

    func tick(dt: Double) {
        guard phase == .running, !frozen else { return }
        let step = min(dt, 1.0 / 30.0)
        elapsed += step
        score = kills * 30 + Int(elapsed * 5)

        if elapsed >= Self.runLength {
            finish(cleared: true)
            return
        }

        if elapsed >= Self.fieldsPerPatch * Double(patchIndex + 1), patchIndex < 3 {
            patchIndex += 1
            openChoice()
            return
        }

        wave = Int(elapsed / 30) + 1
        if wave > 1, burstClock <= 0 {
            burstClock = 30
            spawnBurst(count: 4 + wave)
            banner = "FIELD " + String(format: "%02d", wave)
            bannerClock = 1.6
        }
        burstClock -= step

        movePlayer(step)
        moveErrors(step)
        fireProbes(step)
        moveDarts(step)
        resolveCollisions(step)
        moveOrbs(step)
        moveSparks(step)
        decayEffects(step)
        spawnLoop(step)

        if bannerClock > 0 {
            bannerClock -= step
            if bannerClock <= 0 { banner = "" }
        }
        renderTick += 1
    }

    private func movePlayer(_ step: Double) {
        let speed = (hasExtension ? 0.42 : 0.34) * step
        let delta = playerTarget - player
        let distance = delta.length
        if distance > 0.0001 {
            let take = min(distance, speed)
            player = player + delta.normalized() * take
        }
    }

    private func spawnLoop(_ step: Double) {
        spawnClock -= step
        guard spawnClock <= 0 else { return }
        let interval = max(0.30, 0.95 - elapsed * 0.0032)
        spawnClock = interval * rng.range(0.85, 1.15)

        let count = elapsed > 120 ? 2 : 1
        for _ in 0..<count { spawnError() }
    }

    private func spawnError() {
        let edge = rng.int(0, 3)
        var pos: Vec2
        switch edge {
        case 0: pos = Vec2(x: rng.range(0.04, 0.96), y: -0.04)
        case 1: pos = Vec2(x: 1.04, y: rng.range(0.05, 0.95))
        case 2: pos = Vec2(x: rng.range(0.04, 0.96), y: 1.04)
        default: pos = Vec2(x: -0.04, y: rng.range(0.05, 0.95))
        }
        let kindRoll = rng.unit()
        let kind: ErrorKind
        if elapsed > 100, kindRoll > 0.55 {
            kind = kindRoll > 0.8 ? .drift : .timer
        } else {
            kind = kindRoll > 0.5 ? .syntax : .nullref
        }
        errors.append(ErrorBody(id: takeID(), kind: kind, pos: pos, vel: .zero,
                                hp: kind.hp, age: 0, wobble: rng.range(0, 6.28)))
    }

    private func spawnBurst(count: Int) {
        for _ in 0..<count { spawnError() }
    }

    private func moveErrors(_ step: Double) {
        for index in errors.indices {
            errors[index].age += step
            let target = player
            let aim = (target - errors[index].pos).normalized()
            let weave = Vec2(x: cos(errors[index].age * 1.7 + errors[index].wobble) * 0.35,
                             y: sin(errors[index].age * 1.4 + errors[index].wobble) * 0.35)
            let direction = (aim + weave).normalized()
            let speed = errors[index].kind.speed * (1.0 + elapsed / 900.0)
            errors[index].pos = errors[index].pos + direction * (speed * step)
        }
    }

    private func fireProbes(_ step: Double) {
        guard !probes.isEmpty else { return }
        for index in probes.indices {
            probes[index].cooldown -= step * fireRate
            guard probes[index].cooldown <= 0 else { continue }
            let probe = probes[index]
            guard let target = nearestError(to: player, range: 0.75) else {
                probes[index].cooldown = 0.15
                continue
            }
            probes[index].cooldown = probe.interval
            shoot(probe: probe, index: index, target: target)
        }
    }

    private func nearestError(to point: Vec2, range: Double) -> ErrorBody? {
        var best: ErrorBody?
        var bestDistance = range
        for body in errors {
            let distance = body.pos.distance(to: point)
            if distance < bestDistance {
                bestDistance = distance
                best = body
            }
        }
        return best
    }

    private func shoot(probe: Probe, index: Int, target: ErrorBody) {
        let origin = Vec2(x: player.x + cos(Double(index) * 1.9) * 0.028,
                          y: player.y + sin(Double(index) * 1.9) * 0.028)
        let aim = (target.pos - origin).normalized()
        let baseTint = probe.kind.tint

        switch probe.kind {
        case .tracer:
            darts.append(Dart(id: takeID(), pos: origin, vel: aim * 0.90,
                              damage: probe.damage * damageScale, pierce: probe.level >= 2 ? 2 : 1,
                              tint: baseTint, life: 1.4))
        case .split:
            let left = Vec2(x: aim.x * cos(0.22) - aim.y * sin(0.22), y: aim.x * sin(0.22) + aim.y * cos(0.22))
            let right = Vec2(x: aim.x * cos(-0.22) - aim.y * sin(-0.22), y: aim.x * sin(-0.22) + aim.y * cos(-0.22))
            darts.append(Dart(id: takeID(), pos: origin, vel: left * 0.78,
                              damage: probe.damage * damageScale, pierce: 1, tint: baseTint, life: 1.2))
            darts.append(Dart(id: takeID(), pos: origin, vel: right * 0.78,
                              damage: probe.damage * damageScale, pierce: 1, tint: baseTint, life: 1.2))
        case .spine:
            darts.append(Dart(id: takeID(), pos: origin, vel: aim * 1.15,
                              damage: probe.damage * damageScale, pierce: 2 + probe.level,
                              tint: baseTint, life: 0.9))
        case .halo:
            break // halo grinds by contact instead of firing
        }
    }

    private func moveDarts(_ step: Double) {
        for index in darts.indices {
            darts[index].pos = darts[index].pos + darts[index].vel * step
            darts[index].life -= step
        }
        darts.removeAll { dart in
            dart.life <= 0 || dart.pos.x < -0.08 || dart.pos.x > 1.08
                || dart.pos.y < -0.08 || dart.pos.y > 1.08
        }
    }

    private func resolveCollisions(_ step: Double) {
        // Halo grind
        haloAngle += step * 2.4
        haloClock -= step
        if let haloProbe = probes.first(where: { $0.kind == .halo }) {
            let orbit = Vec2(x: player.x + cos(haloAngle) * 0.070,
                             y: player.y + sin(haloAngle) * 0.070 * 1.15)
            if haloClock <= 0 {
                haloClock = 0.28
                for index in errors.indices {
                    if errors[index].pos.distance(to: orbit) < errors[index].kind.radius + 0.030 {
                        errors[index].hp -= haloProbe.damage * damageScale
                        sparks.append(Spark(id: takeID(), pos: errors[index].pos,
                                            vel: Vec2(x: rng.range(-0.05, 0.05), y: rng.range(-0.05, 0.05)),
                                            age: 0, life: 0.4, tint: Palette.quiet))
                    }
                }
            }
        }

        // Darts vs errors
        var deadErrors: Set<Int> = []
        var spentDarts: Set<Int> = []
        var pierceLeft = Dictionary(uniqueKeysWithValues: darts.map { ($0.id, $0.pierce) })
        for dIndex in darts.indices {
            let dart = darts[dIndex]
            guard pierceLeft[dart.id, default: 0] > 0 else { continue }
            for eIndex in errors.indices {
                guard errors[eIndex].hp > 0, pierceLeft[dart.id, default: 0] > 0 else { continue }
                if errors[eIndex].pos.distance(to: dart.pos) < errors[eIndex].kind.radius + 0.016 {
                    errors[eIndex].hp -= dart.damage
                    burstSparks(at: dart.pos, tint: dart.tint, count: 3)
                    pierceLeft[dart.id] = pierceLeft[dart.id, default: 1] - 1
                    if errors[eIndex].hp <= 0 { deadErrors.insert(errors[eIndex].id) }
                    if pierceLeft[dart.id, default: 0] <= 0 {
                        spentDarts.insert(dart.id)
                        break
                    }
                }
            }
        }

        // Errors vs player
        for eIndex in errors.indices where errors[eIndex].hp > 0 {
            if errors[eIndex].pos.distance(to: player) < errors[eIndex].kind.radius + 0.032 {
                deadErrors.insert(errors[eIndex].id)
                shield -= 1
                shake = 0.35
                burstSparks(at: player, tint: Palette.warn, count: 8)
                if shield <= 0 { finish(cleared: false); return }
            }
        }

        for id in deadErrors {
            guard let index = errors.firstIndex(where: { $0.id == id }) else { continue }
            let body = errors.remove(at: index)
            kills += 1
            burstSparks(at: body.pos, tint: body.kind.tint, count: 6)
            if rng.unit() < 0.26 { dropOrb(at: body.pos) }
        }
        darts.removeAll { spentDarts.contains($0.id) }
    }

    private func dropOrb(at point: Vec2) {
        let kinds = ProbeKind.allCases
        var kind = kinds[rng.int(0, kinds.count - 1)]
        // Bias toward probes already owned so fusion actually happens.
        if !probes.isEmpty, rng.unit() < 0.6 {
            kind = probes[rng.int(0, probes.count - 1)].kind
        }
        orbs.append(Orb(id: takeID(), kind: kind, pos: point,
                        drift: Vec2(x: rng.range(-0.03, 0.03), y: rng.range(-0.03, 0.03)), age: 0))
    }

    private func moveOrbs(_ step: Double) {
        for index in orbs.indices {
            orbs[index].age += step
            let pull = (player - orbs[index].pos)
            let distance = pull.length
            if distance < magnetRange, distance > 0.0001 {
                orbs[index].pos = orbs[index].pos + pull.normalized() * (0.11 * step)
            } else {
                orbs[index].pos = orbs[index].pos + orbs[index].drift * step
            }
        }
        var eaten: Set<Int> = []
        for orb in orbs where orb.pos.distance(to: player) < 0.030 {
            applyOrb(orb.kind)
            eaten.insert(orb.id)
        }
        orbs.removeAll { eaten.contains($0.id) }
    }

    private func applyOrb(_ kind: ProbeKind) {
        if let index = probes.firstIndex(where: { $0.kind == kind && $0.level < 3 }) {
            probes[index].level += 1
            banner = kind.rawValue + " FUSED " + roman(probes[index].level)
            bannerClock = 1.5
            fusionPulse = 0.6
        } else if probes.count < 4 {
            probes.append(Probe(id: takeID(), kind: kind, level: 1, cooldown: 0.2))
            banner = kind.rawValue + " ONLINE"
            bannerClock = 1.5
        } else if let weakest = probes.indices.min(by: { probes[$0].level < probes[$1].level }) {
            probes[weakest].level = min(3, probes[weakest].level + 1)
            banner = "FUSED " + probes[weakest].kind.rawValue + " " + roman(probes[weakest].level)
            bannerClock = 1.5
        }
        renderTick += 1
    }

    private func roman(_ value: Int) -> String {
        switch value {
        case 1: return "I"
        case 2: return "II"
        default: return "III"
        }
    }

    private func burstSparks(at point: Vec2, tint: Color, count: Int) {
        for _ in 0..<count {
            sparks.append(Spark(id: takeID(), pos: point,
                                vel: Vec2(x: rng.range(-0.08, 0.08), y: rng.range(-0.08, 0.08)),
                                age: 0, life: rng.range(0.25, 0.55), tint: tint))
        }
    }

    private func moveSparks(_ step: Double) {
        for index in sparks.indices {
            sparks[index].pos = sparks[index].pos + sparks[index].vel * step
            sparks[index].age += step
        }
        sparks.removeAll { $0.age >= $0.life }
    }

    private func decayEffects(_ step: Double) {
        if shake > 0 { shake = max(0, shake - step * 3.1) }
        if fusionPulse > 0 { fusionPulse = max(0, fusionPulse - step * 2.2) }
    }

    // MARK: Choice + end

    private func openChoice() {
        lastPhaseBeforeChoice = .running
        choiceOptions = pickPatches()
        phase = .choice
        renderTick += 1
    }

    private func pickPatches() -> [PatchKind] {
        var pool = PatchKind.allCases
        var picked: [PatchKind] = []
        while picked.count < 3, !pool.isEmpty {
            let index = rng.int(0, pool.count - 1)
            picked.append(pool.remove(at: index))
        }
        return picked
    }

    func apply(_ patch: PatchKind) {
        switch patch {
        case .fireRate: fireRate *= 1.15
        case .damage: damageScale *= 1.2
        case .shield: shield = min(6, shield + 1)
        case .magnet: magnetRange = min(0.16, magnetRange + 0.035)
        case .extraProbe:
            let kinds = ProbeKind.allCases
            let kind = kinds[rng.int(0, kinds.count - 1)]
            if probes.count < 4 {
                probes.append(Probe(id: takeID(), kind: kind, level: 1, cooldown: 0.3))
            } else if let weakest = probes.indices.min(by: { probes[$0].level < probes[$1].level }) {
                probes[weakest].level = min(3, probes[weakest].level + 1)
            }
        case .fuse:
            if let weakest = probes.indices.min(by: { probes[$0].level < probes[$1].level }) {
                probes[weakest].level = min(3, probes[weakest].level + 1)
            }
        }
        banner = patch.title.uppercased()
        bannerClock = 1.4
        resume()
    }

    private func finish(cleared: Bool) {
        phase = cleared ? .cleared : .lost
        score = kills * 30 + Int(elapsed * 5) + (cleared ? 400 : 0)
        renderTick += 1
        ProgressStore.record(score: score, cleared: cleared, seconds: Int(elapsed))
    }

    // MARK: Fixtures for the screenshot pipeline

    func previewMid() {
        reset(fieldName: "2026-12-13", seed: 42)
        elapsed = 96
        patchIndex = 2
        frozen = true
        wave = 4
        kills = 47
        score = kills * 30 + Int(elapsed * 5)
        shield = 2
        probes = [
            Probe(id: 1, kind: .tracer, level: 3, cooldown: 0.2),
            Probe(id: 2, kind: .split, level: 2, cooldown: 0.4),
            Probe(id: 3, kind: .halo, level: 1, cooldown: 0.1),
        ]
        player = Vec2(x: 0.5, y: 0.72)
        playerTarget = player
        errors = [
            ErrorBody(id: 11, kind: .syntax, pos: Vec2(x: 0.28, y: 0.30), vel: .zero, hp: 1.4, age: 2, wobble: 0.3),
            ErrorBody(id: 12, kind: .timer, pos: Vec2(x: 0.62, y: 0.26), vel: .zero, hp: 1.0, age: 3, wobble: 1.1),
            ErrorBody(id: 13, kind: .drift, pos: Vec2(x: 0.80, y: 0.46), vel: .zero, hp: 3.2, age: 1, wobble: 2.2),
            ErrorBody(id: 14, kind: .nullref, pos: Vec2(x: 0.18, y: 0.52), vel: .zero, hp: 1.2, age: 4, wobble: 3.0),
            ErrorBody(id: 15, kind: .syntax, pos: Vec2(x: 0.44, y: 0.14), vel: .zero, hp: 1.4, age: 5, wobble: 4.1),
        ]
        darts = [
            Dart(id: 21, pos: Vec2(x: 0.40, y: 0.52), vel: Vec2(x: 0, y: -0.9), damage: 1, pierce: 2, tint: Palette.signal, life: 0.6),
            Dart(id: 22, pos: Vec2(x: 0.56, y: 0.44), vel: Vec2(x: 0, y: -0.9), damage: 1, pierce: 1, tint: Palette.patch, life: 0.5),
        ]
        orbs = [
            Orb(id: 31, kind: .spine, pos: Vec2(x: 0.38, y: 0.62), drift: Vec2(x: 0.01, y: 0), age: 1),
            Orb(id: 32, kind: .tracer, pos: Vec2(x: 0.66, y: 0.58), drift: Vec2(x: -0.01, y: 0), age: 2),
        ]
        banner = "TRACER FUSED III"
        bannerClock = 1.2
        phase = .running
        renderTick += 1
    }

    func previewChoice() {
        previewMid()
        choiceOptions = [.shield, .fireRate, .magnet]
        phase = .choice
        renderTick += 1
    }

    func previewClear() {
        previewMid()
        elapsed = Self.runLength
        kills = 118
        score = kills * 30 + 900 + 400
        shield = 3
        phase = .cleared
        renderTick += 1
    }

    func previewLost() {
        previewMid()
        elapsed = 71
        kills = 33
        score = kills * 30 + Int(elapsed * 5)
        shield = 0
        phase = .lost
        renderTick += 1
    }
}
