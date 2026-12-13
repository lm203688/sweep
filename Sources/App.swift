import SwiftUI

// MARK: - Entry

@main
struct SweepApp: App {
    var body: some Scene {
        WindowGroup {
            DeskRoot()
                .preferredColorScheme(.dark)
                .tint(Ink.accent)
        }
    }
}

// MARK: - Root

struct DeskRoot: View {
    private var route: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            if let route {
                PreviewRoute(name: route)
            } else {
                HomeView()
            }
        }
    }
}

struct PreviewRoute: View {
    let name: String
    @StateObject private var game = SweepGame()

    var body: some View {
        switch name {
        case "run":
            RunView(game: game)
                .onAppear { game.previewMid() }
        case "choice":
            RunView(game: game)
                .onAppear { game.previewChoice() }
        case "clear":
            RunView(game: game)
                .onAppear { game.previewClear() }
        case "lost":
            RunView(game: game)
                .onAppear { game.previewLost() }
        default:
            HomeView()
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @StateObject private var game = SweepGame()
    @State private var showRun = false
    @State private var lastRun: Int = ProgressStore.best

    private var dayKey: String { SweepSeed.dayKey() }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                masthead
                beginCard
                probeLegend
                errorLegend
                rules
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 30)
        }
        .background(Ink.ground)
        .fullScreenCover(isPresented: $showRun) {
            RunView(game: game) { showRun = false }
        }
        .onChange(of: showRun) { _, running in
            if running {
                game.startRun(dayKey: dayKey)
            } else {
                lastRun = ProgressStore.best
            }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("SWEEP")
                .font(Face.mono(34, weight: .bold))
                .tracking(1)
                .foregroundStyle(Ink.body)
            Caption(text: "Compile Errors · Barrage surface")
            SheetRule()
                .padding(.top, 8)
        }
    }

    private var beginCard: some View {
        Button {
            Tap.settle()
            showRun = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Caption(text: "Field " + String(format: "%02d", 1))
                    Spacer()
                    Caption(text: "Three minutes")
                        .foregroundStyle(Ink.accent)
                }
                Text("BEGIN RUN")
                    .font(Face.mono(22, weight: .semibold))
                    .foregroundStyle(Ink.accent)
                Text("Move anywhere on the field. Probes fire on their own and fuse when two of a kind meet.")
                    .font(Face.mono(12))
                    .foregroundStyle(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.panel)
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Ink.accent.opacity(0.55), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var probeLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "Probes")
            ForEach(ProbeKind.allCases) { kind in
                HStack(spacing: 10) {
                    Image(systemName: kind.glyph)
                        .font(.system(size: 12))
                        .foregroundStyle(kind.tint)
                        .frame(width: 18)
                    Text(kind.rawValue)
                        .font(Face.label(11))
                        .foregroundStyle(Ink.body)
                        .frame(width: 66, alignment: .leading)
                    Text(kind.note)
                        .font(Face.mono(11))
                        .foregroundStyle(Ink.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var errorLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "Error bodies")
            HStack(spacing: 16) {
                ForEach(ErrorKind.allCases, id: \.self) { kind in
                    HStack(spacing: 5) {
                        Image(systemName: kind.glyph)
                            .font(.system(size: 10))
                            .foregroundStyle(kind.tint)
                        Text(kind.rawValue.uppercased())
                            .font(Face.label(9))
                            .foregroundStyle(Ink.dim)
                    }
                }
            }
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "How it runs")
            Text("Three minutes, one shield bar of three, no upgrades outside the run. Every forty-five seconds the field recompiles and you take one patch: faster clocks, sharper probes, an extra shield, a wider pull, a new probe, or a deeper fusion. Survive 3:00 to clear the field.")
                .font(Face.mono(12))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            Text("Best \(max(lastRun, ProgressStore.best)) · Runs \(ProgressStore.runs) · Clears \(ProgressStore.clears) · No timer to buy, no ads, no network")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
                .padding(.top, 6)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            SheetRule()
            Text("Compile Errors · document 05")
                .font(Face.label(9))
                .foregroundStyle(Ink.dim)
                .padding(.top, 8)
        }
    }
}
