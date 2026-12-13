import SwiftUI

// MARK: - Entry

@main
struct StackApp: App {
    @StateObject private var progress = StackProgress()

    var body: some Scene {
        WindowGroup {
            DeskRoot()
                .environmentObject(progress)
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

    var body: some View {
        switch name {
        case "play":
            PlayView(game: StackGame.previewMid())
        case "verdict":
            PlayView(game: StackGame.previewFinished())
        case "daily":
            PlayView(game: StackGame(daily: StackSeed.dayKey()))
        default:
            HomeView()
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var progress: StackProgress
    @State private var session: Session?

    struct Session: Identifiable {
        let id = UUID()
        let game: StackGame
    }

    private var dayKey: String { StackSeed.dayKey() }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                masthead
                dailyCard
                endlessCard
                runeLegend
                rules
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 30)
        }
        .background(Ink.ground)
        .fullScreenCover(item: $session) { item in
            PlayView(game: item.game) { session = nil }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("STACK")
                .font(Face.mono(32, weight: .bold))
                .tracking(3)
                .foregroundStyle(Ink.body)
            Text("COMPILE ERRORS · ARCHIVE SURFACE")
                .font(Face.label(10))
                .tracking(2)
                .foregroundStyle(Ink.dim)
            SheetRule().padding(.top, 4)
            HStack(spacing: 18) {
                stat("\(progress.bestDaily)", "BEST DAILY")
                stat("\(progress.bestEndless)", "BEST ENDLESS")
                stat("\(progress.daysOpened)", "DAYS OPEN")
            }
            .padding(.top, 6)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Face.mono(17, weight: .medium))
                .foregroundStyle(Ink.body)
            Text(label)
                .font(Face.label(9))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
        }
    }

    private var dailyCard: some View {
        let todayScore = progress.score(for: dayKey)
        return Button {
            session = Session(game: StackGame(daily: dayKey))
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Caption(text: "Daily grid")
                    Spacer()
                    Text(todayScore.map { "\($0)" } ?? "NEW")
                        .font(Face.label(10))
                        .foregroundStyle(todayScore == nil ? Ink.accent : Ink.ok)
                }
                Text(dayKey)
                    .font(Face.mono(20, weight: .semibold))
                    .foregroundStyle(Ink.body)
                Text("One board, one seed, same blocks for every player today.")
                    .font(Face.label(11))
                    .foregroundStyle(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.panelLift)
            .overlay(Rectangle().stroke(Ink.accent.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var endlessCard: some View {
        Button {
            session = Session(game: StackGame(endless: UInt64(Date().timeIntervalSince1970)))
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Caption(text: "Endless")
                    Text("Keep the surface open")
                        .font(Face.mono(15, weight: .medium))
                        .foregroundStyle(Ink.body)
                }
                Spacer()
                Image(systemName: "arrow.right")
                    .foregroundStyle(Ink.accent)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.panel)
            .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var runeLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "Runes")
            HStack(spacing: 12) {
                ForEach(Rune.allCases, id: \.self) { rune in
                    HStack(spacing: 5) {
                        Image(systemName: rune.glyph)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(rune.color)
                        Text(rune.label)
                            .font(Face.label(9))
                            .tracking(1)
                            .foregroundStyle(Ink.dim)
                    }
                }
                Spacer()
            }
        }
        .padding(.top, 4)
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            SheetRule()
            Text("Drag a block into the grid. Fill a row or a column and the layer compiles — it clears, and the chain pays more. Four or more runes of one kind inside a clear pay a patch bonus. The run ends when none of the three blocks fit.")
                .font(Face.label(10))
                .foregroundStyle(Ink.dim)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }

    private var footer: some View {
        HStack {
            Text("NO TIMER · NO ADS · NO NETWORK")
                .font(Face.label(9))
                .tracking(1.6)
                .foregroundStyle(Ink.dim.opacity(0.7))
            Spacer()
        }
    }
}
