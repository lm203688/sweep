import SwiftUI
import Combine

struct RunView: View {
    @ObservedObject var game: SweepGame
    var onExit: () -> Void = {}
    @State private var lastTick: Date = Date()

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private var timeLeft: Int {
        max(0, Int(SweepGame.runLength - game.elapsed))
    }

    private var clock: String {
        String(format: "%d:%02d", timeLeft / 60, timeLeft % 60)
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()

            VStack(spacing: 0) {
                hud
                SheetRule()
                arena
                SheetRule()
                tray
            }

            if !game.banner.isEmpty {
                bannerText
            }

            switch game.phase {
            case .choice:
                ChoiceOverlay(game: game)
            case .cleared, .lost:
                ResultOverlay(game: game, onField: onExit)
            default:
                EmptyView()
            }
        }
        .onReceive(ticker) { now in
            let dt = now.timeIntervalSince(lastTick)
            lastTick = now
            if game.phase == .running { game.tick(dt: dt) }
        }
    }

    // MARK: HUD

    private var hud: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Caption(text: "Compile Errors")
                    Text("SWEEP")
                        .font(Face.mono(30, weight: .bold))
                        .foregroundStyle(Ink.body)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Caption(text: "Field " + String(format: "%02d", game.wave))
                    Text(clock)
                        .font(Face.mono(20, weight: .medium))
                        .foregroundStyle(game.elapsed > SweepGame.runLength - 30 ? Ink.latent : Ink.body)
                }
            }

            HStack(spacing: 10) {
                metric(title: "Score", value: String(game.score))
                metric(title: "Errors", value: String(game.kills))
                shieldMeter
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Caption(text: title)
            Text(value)
                .font(Face.mono(19, weight: .medium))
                .foregroundStyle(Ink.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
    }

    private var shieldMeter: some View {
        VStack(alignment: .leading, spacing: 3) {
            Caption(text: "Shield")
            HStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { index in
                    Circle()
                        .fill(index < game.shield ? Ink.warn : Ink.rule)
                        .frame(width: 9, height: 9)
                }
            }
            .frame(height: 22)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
    }

    // MARK: Arena

    private var arena: some View {
        GeometryReader { geo in
            FieldCanvas(game: game)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            game.drag(by: Vec2(x: Double(value.translation.width),
                                               y: Double(value.translation.height)),
                                      in: geo.size)
                        }
                )
                .padding(.vertical, 8)
                .padding(.horizontal, 14)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: Tray

    private var tray: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(game.probes) { probe in
                    probeChip(probe)
                }
                Spacer(minLength: 0)
            }

            HStack {
                Caption(text: "Drag anywhere")
                Spacer()
                Caption(text: "Probes fuse on contact")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private func probeChip(_ probe: Probe) -> some View {
        HStack(spacing: 6) {
            Image(systemName: probe.kind.glyph)
                .font(.system(size: 11))
                .foregroundStyle(probe.kind.tint)
            Text(probe.kind.rawValue)
                .font(Face.label(10))
                .foregroundStyle(Ink.body)
            Text(roman(probe.level))
                .font(Face.label(10))
                .foregroundStyle(probe.kind.tint)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Ink.panel)
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(probe.kind.tint.opacity(0.45), lineWidth: 1))
    }

    private func roman(_ level: Int) -> String {
        switch level {
        case 1: return "I"
        case 2: return "II"
        default: return "III"
        }
    }

    private var bannerText: some View {
        VStack {
            Spacer().frame(height: 130)
            Text(game.banner)
                .font(Face.mono(13, weight: .semibold))
                .tracking(2)
                .foregroundStyle(Ink.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Ink.panel.opacity(0.9))
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.accent.opacity(0.5), lineWidth: 1))
            Spacer()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Patch choice

struct ChoiceOverlay: View {
    @ObservedObject var game: SweepGame

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 0) {
                Caption(text: "Field recompiles")
                    .padding(.top, 22)
                Text("TAKE ONE PATCH")
                    .font(Face.mono(22, weight: .bold))
                    .foregroundStyle(Ink.body)
                    .padding(.top, 8)
                Text("The next field opens harder. One modification carries over.")
                    .font(Face.mono(12))
                    .foregroundStyle(Ink.dim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 18)

                ForEach(game.choiceOptions) { patch in
                    Button {
                        Tap.settle()
                        game.apply(patch)
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: patch.glyph)
                                .font(.system(size: 16))
                                .foregroundStyle(Ink.accent)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(patch.title)
                                    .font(Face.mono(15, weight: .medium))
                                    .foregroundStyle(Ink.body)
                                Text(patch.detail)
                                    .font(Face.mono(11))
                                    .foregroundStyle(Ink.dim)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(Ink.panel)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.rule, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 10)
                }
            }
            .padding(.bottom, 20)
            .background(Ink.ground)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Ink.rule, lineWidth: 1))
            .padding(.horizontal, 16)
        }
    }
}

// MARK: - Result

struct ResultOverlay: View {
    @ObservedObject var game: SweepGame
    var onAgain: () -> Void = {}
    var onField: () -> Void = {}

    private var cleared: Bool { game.phase == .cleared }

    var body: some View {
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
            VStack(spacing: 0) {
                Caption(text: cleared ? "Field cleared" : "Signal lost")
                    .padding(.top, 20)
                Text(cleared ? "SWEEP COMPLETE" : "SHIELD BREACHED")
                    .font(Face.mono(24, weight: .bold))
                    .foregroundStyle(cleared ? Ink.ok : Ink.warn)
                    .padding(.top, 10)

                Text("Score \(game.score) · \(game.kills) errors · \(Int(game.elapsed))s")
                    .font(Face.mono(14))
                    .foregroundStyle(Ink.body)
                    .padding(.top, 14)

                Text(cleared
                     ? "Every field is seeded by the day. Come back tomorrow for a new board."
                     : "The intake bar failed at field \(String(format: "%02d", game.wave)). Probes keep their fusion next run.")
                    .font(Face.mono(12))
                    .foregroundStyle(Ink.dim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 10)

                HStack(spacing: 14) {
                    stat(title: "Best", value: String(max(ProgressStore.best, game.score)))
                    stat(title: "Runs", value: String(ProgressStore.runs))
                    stat(title: "Clears", value: String(ProgressStore.clears))
                }
                .padding(.top, 18)

                InstrumentButton(title: "RUN AGAIN") {
                    Tap.ok()
                    game.startRun(dayKey: SweepSeed.dayKey())
                }
                .padding(.top, 22)
                .padding(.horizontal, 22)

                QuietButton(title: "Back to the surface") {
                    onField()
                }
                .padding(.horizontal, 22)
                .padding(.top, 6)
            }
            .padding(.bottom, 18)
            .background(Ink.ground)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Ink.rule, lineWidth: 1))
            .padding(.horizontal, 18)
        }
    }

    private func stat(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Caption(text: title)
            Text(value)
                .font(Face.mono(16, weight: .medium))
                .foregroundStyle(Ink.body)
        }
        .frame(maxWidth: .infinity)
    }
}
