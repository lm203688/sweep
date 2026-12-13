import SwiftUI

// MARK: - Play

struct PlayView: View {
    @StateObject private var game: StackGame
    @EnvironmentObject private var progress: StackProgress
    private let onExit: (() -> Void)?

    @State private var drag: DragState?
    @State private var boardFrame: CGRect = .zero
    @State private var showOver = false
    @State private var flash = false

    struct DragState {
        let slot: Int
        let piece: Piece
        var location: CGPoint
    }

    init(game: StackGame, onExit: (() -> Void)? = nil) {
        _game = StateObject(wrappedValue: game)
        self.onExit = onExit
    }

    var body: some View {
        GeometryReader { geo in
            let contentWidth = min(geo.size.width, 560) - 32
            VStack(spacing: 12) {
                header
                hud
                boardArea
                trayArea
                hintRow
                Spacer(minLength: 0)
                if onExit != nil {
                    QuietButton(title: "Leave the desk") { onExit?() }
                }
            }
            .frame(width: contentWidth)
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(Ink.ground)
        .coordinateSpace(name: "stack")
        .overlay {
            ZStack {
                if flash {
                    Color.white.opacity(0.09).allowsHitTesting(false)
                }
                if let drag {
                    PieceMini(piece: drag.piece, cell: floatCell)
                        .opacity(0.92)
                        .position(x: drag.location.x, y: drag.location.y - 26)
                        .allowsHitTesting(false)
                }
                if showOver {
                    overPanel
                }
            }
        }
        .onAppear {
            if game.over { showOver = true }
        }
        .onChange(of: game.over) { _, newValue in
            guard newValue else { return }
            progress.record(mode: game.mode, score: game.score, dayKey: game.dayKey)
            withAnimation(.easeOut(duration: 0.25)) { showOver = true }
        }
        .onChange(of: game.clearTick) { _, _ in
            flash = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { flash = false }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text("COMPILE ERRORS")
                    .font(Face.label(9))
                    .tracking(3)
                    .foregroundStyle(Ink.dim)
                Text("STACK")
                    .font(Face.mono(28, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(Ink.body)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(modeLabel)
                    .font(Face.label(10))
                    .foregroundStyle(Ink.accent)
                Text("SEED \(StackSeed.hex(game.seed))")
                    .font(Face.label(9))
                    .foregroundStyle(Ink.dim)
            }
        }
    }

    private var modeLabel: String {
        switch game.mode {
        case .daily: return "DAILY \(game.dayKey ?? StackSeed.dayKey())"
        case .endless: return "ENDLESS RUN"
        case .preview: return "DAILY \(game.dayKey ?? StackSeed.dayKey())"
        }
    }

    // MARK: HUD

    private var hud: some View {
        HStack(spacing: 8) {
            hudCell("SCORE", "\(game.score)", Ink.body)
            hudCell("CHAIN", "×\(max(1, game.chain))", game.chain >= 2 ? Ink.latent : Ink.body)
            hudCell("LINES", "\(game.lines)", Ink.body)
        }
    }

    private func hudCell(_ key: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(key)
                .font(Face.label(9))
                .tracking(2)
                .foregroundStyle(Ink.dim)
            Text(value)
                .font(Face.mono(20, weight: .semibold))
                .foregroundStyle(color)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.panel)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Ink.rule, lineWidth: 1)
        )
    }

    // MARK: Board

    private var boardArea: some View {
        BoardGrid(board: game.board, ghost: ghostCells)
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: BoardFrameKey.self,
                        value: proxy.frame(in: .named("stack"))
                    )
                }
            )
            .onPreferenceChange(BoardFrameKey.self) { rect in
                boardFrame = rect
            }
            .overlay(alignment: .top) {
                if let label = game.bonusLabel {
                    Text(label)
                        .font(Face.mono(12, weight: .semibold))
                        .foregroundStyle(Ink.latent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Ink.panelLift)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Ink.latent.opacity(0.5), lineWidth: 1))
                        .offset(y: 10)
                }
            }
    }

    private var floatCell: CGFloat {
        boardFrame.width > 8 ? boardFrame.width / CGFloat(StackGame.size) : 34
    }

    private var ghostCells: [GridPoint: Bool] {        guard let drag, let target = targetCell(for: drag.piece, at: drag.location) else { return [:] }
        let valid = game.canPlace(drag.piece, row: target.row, col: target.col)
        var map: [GridPoint: Bool] = [:]
        for cell in drag.piece.cells {
            map[GridPoint(x: target.col + cell.x, y: target.row + cell.y)] = valid
        }
        return map
    }

    // MARK: Tray

    private var trayArea: some View {
        HStack(spacing: 10) {
            ForEach(0..<StackGame.traySlots, id: \.self) { slot in
                traySlot(slot)
            }
        }
        .frame(height: 92)
    }

    private func traySlot(_ slot: Int) -> some View {
        let piece = game.tray[slot]
        let hidden = drag?.slot == slot
        return ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Ink.panel)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(piece == nil ? Ink.rule.opacity(0.4) : Ink.rule, lineWidth: 1)
                )
            if let piece, !hidden {
                PieceMini(piece: piece, cell: 17)
            }
        }
        .contentShape(Rectangle())
        .gesture(pieceGesture(slot))
        .opacity(piece == nil ? 0.5 : 1)
    }

    private func pieceGesture(_ slot: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("stack"))
            .onChanged { value in
                guard let piece = game.tray[slot], !game.over else { return }
                if drag == nil { Tap.ok() }
                drag = DragState(slot: slot, piece: piece, location: value.location)
            }
            .onEnded { value in
                guard let active = drag, active.slot == slot else {
                    drag = nil
                    return
                }
                let target = targetCell(for: active.piece, at: value.location)
                drag = nil
                if let target, game.place(slot: slot, row: target.row, col: target.col) {
                    return
                }
                Tap.settle()
            }
    }

    // MARK: Hint

    private var hintRow: some View {
        HStack {
            Text("Drag blocks into the grid")
                .font(Face.label(10))
                .foregroundStyle(Ink.dim)
            Spacer()
            Text("Runes cleared together pay double")
                .font(Face.label(10))
                .foregroundStyle(Ink.dim)
        }
    }

    // MARK: Geometry

    private func targetCell(for piece: Piece, at location: CGPoint) -> (row: Int, col: Int)? {
        guard boardFrame.width > 8 else { return nil }
        let cell = boardFrame.width / CGFloat(StackGame.size)
        let originX = location.x - CGFloat(piece.width) * cell / 2
        let originY = location.y - CGFloat(piece.height) * cell / 2 - 26
        let rawCol = (originX - boardFrame.minX) / cell
        let rawRow = (originY - boardFrame.minY) / cell
        guard rawCol > -1.3, rawRow > -1.3 else { return nil }
        guard rawCol < CGFloat(StackGame.size - piece.width) + 1.3,
              rawRow < CGFloat(StackGame.size - piece.height) + 1.3 else { return nil }
        let col = min(max(Int(rawCol.rounded()), 0), StackGame.size - piece.width)
        let row = min(max(Int(rawRow.rounded()), 0), StackGame.size - piece.height)
        return (row, col)
    }

    // MARK: Game over

    private var overPanel: some View {
        ZStack {
            Ink.ground.opacity(0.95).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("ARCHIVE SURFACE EXHAUSTED")
                    .font(Face.label(10))
                    .tracking(3)
                    .foregroundStyle(Ink.alarm)
                Text("STACK")
                    .font(Face.mono(38, weight: .bold))
                    .tracking(3)
                    .foregroundStyle(Ink.body)
                Text("Score \(game.score) · \(game.lines) lines")
                    .font(Face.mono(15, weight: .medium))
                    .foregroundStyle(Ink.body)
                Text(game.shareText)
                    .font(Face.mono(13))
                    .foregroundStyle(Ink.accent)
                Text("Same grid for everyone today. Keep the order clean and the next layer opens.")
                    .font(Face.label(11))
                    .foregroundStyle(Ink.dim)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
                InstrumentButton(title: "Play again") { restart() }
                QuietButton(title: "Copy result") { copyResult() }
                if let onExit {
                    QuietButton(title: "Back to desk", action: onExit)
                }
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(Ink.panel)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Ink.rule, lineWidth: 1))
        }
    }

    private func restart() {
        showOver = false
        drag = nil
        switch game.mode {
        case .daily, .preview:
            let key = StackSeed.dayKey()
            game.reset(mode: .daily, seed: StackSeed.dailySeed(dayKey: key), dayKey: key)
        case .endless:
            game.reset(mode: .endless, seed: UInt64(Date().timeIntervalSince1970), dayKey: nil)
        }
    }

    private func copyResult() {
        #if canImport(UIKit)
        UIPasteboard.general.string = game.shareText
        #endif
        Tap.ok()
    }
}
