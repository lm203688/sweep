import SwiftUI

// MARK: - Engine
//
// One board, three pieces, no clock. The run ends when nothing in the tray
// fits — that is the only failure state the game has.

final class StackGame: ObservableObject {
    static let size = 8
    static let traySlots = 3

    enum Mode: String {
        case daily
        case endless
        case preview
    }

    private(set) var mode: Mode
    private(set) var seed: UInt64
    private(set) var dayKey: String?

    @Published private(set) var board: [Rune?]
    @Published private(set) var tray: [Piece?]
    @Published private(set) var score: Int = 0
    @Published private(set) var lines: Int = 0
    @Published private(set) var chain: Int = 0
    @Published private(set) var over: Bool = false
    @Published private(set) var clearTick: Int = 0
    @Published private(set) var lastClearCount: Int = 0
    @Published private(set) var bonusLabel: String?
    @Published private(set) var lastGain: Int = 0

    private var queue: [Piece] = []
    private var rng: StackRandom

    init(mode: Mode, seed: UInt64, dayKey: String? = nil) {
        self.mode = mode
        self.seed = seed
        self.dayKey = dayKey
        self.rng = StackRandom(seed: seed)
        self.board = Array(repeating: nil, count: StackGame.size * StackGame.size)
        self.tray = Array(repeating: nil, count: StackGame.traySlots)
        for _ in 0..<9 { queue.append(makePiece()) }
        refill(force: true)
    }

    convenience init(daily dayKey: String) {
        self.init(mode: .daily, seed: StackSeed.dailySeed(dayKey: dayKey), dayKey: dayKey)
    }

    convenience init(endless seed: UInt64 = UInt64(Date().timeIntervalSince1970)) {
        self.init(mode: .endless, seed: seed, dayKey: nil)
    }

    // MARK: Pieces

    private func makePiece() -> Piece {
        let shapes = Piece.catalogue
        let shape = shapes[Int.random(in: 0..<shapes.count, using: &rng)]
        let runes = Rune.allCases
        let rune = runes[Int.random(in: 0..<runes.count, using: &rng)]
        return Piece(cells: shape, rune: rune)
    }

    private func refill(force: Bool) {
        if force { tray = Array(repeating: nil, count: StackGame.traySlots) }
        for slot in 0..<StackGame.traySlots where tray[slot] == nil {
            if queue.isEmpty {
                for _ in 0..<9 { queue.append(makePiece()) }
            }
            tray[slot] = queue.removeFirst()
        }
    }

    // MARK: Queries

    func rune(row: Int, col: Int) -> Rune? {
        guard row >= 0, row < StackGame.size, col >= 0, col < StackGame.size else { return nil }
        return board[row * StackGame.size + col]
    }

    func canPlace(_ piece: Piece, row: Int, col: Int) -> Bool {
        guard row >= 0, col >= 0,
              row + piece.height <= StackGame.size,
              col + piece.width <= StackGame.size else { return false }
        for cell in piece.cells where rune(row: row + cell.y, col: col + cell.x) != nil {
            return false
        }
        return true
    }

    func hasPlacement(_ piece: Piece) -> Bool {
        for row in 0..<(StackGame.size - piece.height + 1) {
            for col in 0..<(StackGame.size - piece.width + 1) where canPlace(piece, row: row, col: col) {
                return true
            }
        }
        return false
    }

    // MARK: Play

    @discardableResult
    func place(slot: Int, row: Int, col: Int) -> Bool {
        guard slot >= 0, slot < tray.count, let piece = tray[slot] else { return false }
        guard canPlace(piece, row: row, col: col) else { return false }

        for cell in piece.cells {
            board[(row + cell.y) * StackGame.size + (col + cell.x)] = piece.rune
        }
        tray[slot] = nil

        var gain = piece.cells.count * 2

        var fullRows: [Int] = []
        for r in 0..<StackGame.size {
            var full = true
            for c in 0..<StackGame.size {
                if board[r * StackGame.size + c] == nil { full = false; break }
            }
            if full { fullRows.append(r) }
        }

        var fullCols: [Int] = []
        for c in 0..<StackGame.size {
            var full = true
            for r in 0..<StackGame.size {
                if board[r * StackGame.size + c] == nil { full = false; break }
            }
            if full { fullCols.append(c) }
        }

        var cleared = Set<Int>()
        for r in fullRows {
            for c in 0..<StackGame.size { cleared.insert(r * StackGame.size + c) }
        }
        for c in fullCols {
            for r in 0..<StackGame.size { cleared.insert(r * StackGame.size + c) }
        }

        if cleared.isEmpty {
            chain = 0
            lastClearCount = 0
            bonusLabel = nil
            Tap.settle()
        } else {
            chain += 1
            lines += fullRows.count + fullCols.count

            var census: [Rune: Int] = [:]
            for index in cleared {
                if let rn = board[index] { census[rn, default: 0] += 1 }
            }
            var bonus = 0
            var bonusRune: Rune?
            for (rn, count) in census where count >= 4 {
                bonus += count * 18
                bonusRune = rn
            }

            gain += (fullRows.count * 80 + fullCols.count * 80) * chain + bonus

            for index in cleared { board[index] = nil }
            lastClearCount = cleared.count
            clearTick += 1
            bonusLabel = bonusRune.map { "PATCH · \($0.label) · +\(bonus)" }
            Tap.ok()
        }

        lastGain = gain
        score += gain

        if tray.allSatisfy({ $0 == nil }) { refill(force: false) }
        checkOver()
        return true
    }

    private func checkOver() {
        let remaining = tray.compactMap { $0 }
        guard !remaining.isEmpty else { return }
        if !remaining.contains(where: { hasPlacement($0) }) {
            over = true
            Tap.missed()
        }
    }

    // MARK: Reset

    func reset(mode newMode: Mode, seed newSeed: UInt64, dayKey newDayKey: String?) {
        mode = newMode
        seed = newSeed
        dayKey = newDayKey
        rng = StackRandom(seed: newSeed)
        board = Array(repeating: nil, count: StackGame.size * StackGame.size)
        tray = Array(repeating: nil, count: StackGame.traySlots)
        queue = []
        for _ in 0..<9 { queue.append(makePiece()) }
        refill(force: true)
        score = 0
        lines = 0
        chain = 0
        over = false
        clearTick = 0
        lastClearCount = 0
        bonusLabel = nil
        lastGain = 0
    }

    // MARK: Share

    var shareText: String {
        let tag: String
        switch mode {
        case .daily: tag = "STACK \(dayKey ?? "")"
        case .endless: tag = "STACK ENDLESS"
        case .preview: tag = "STACK"
        }
        return "\(tag) · \(score) · \(lines)L"
    }

    // MARK: Preview fixtures
    //
    // Screenshots need a board that looks like a real run without waiting for
    // one. The fixture writes the same structures the engine would.

    static func previewMid() -> StackGame {
        let game = StackGame(mode: .preview, seed: 7)
        game.loadPreview(
            rows: [
                "........",
                ".S...L..",
                ".S..LNN.",
                "SS..LL.N",
                "..F..LL.",
                ".FFF...N",
                "..F..N..",
                "........"
            ],
            pieces: [
                Piece(cells: Piece.catalogue[5], rune: .signal),
                Piece(cells: Piece.catalogue[6], rune: .latent),
                Piece(cells: Piece.catalogue[11], rune: .fault)
            ],
            score: 1640,
            lines: 6,
            chain: 1,
            over: false
        )
        return game
    }

    static func previewFinished() -> StackGame {
        let game = StackGame(mode: .preview, seed: 9)
        game.loadPreview(
            rows: [
                "SNFLSNFL",
                "FLSNFLSN",
                "SNFLSNFL",
                "LFNSLFNS",
                "SNFLSNFL",
                "NFLSNFLS",
                "SNFLSNF.",
                "FLSNFLS."
            ],
            pieces: [
                Piece(cells: Piece.catalogue[5], rune: .latent),
                Piece(cells: Piece.catalogue[16], rune: .fault),
                Piece(cells: Piece.catalogue[3], rune: .nulled)
            ],
            score: 4820,
            lines: 23,
            chain: 3,
            over: true
        )
        return game
    }

    private func loadPreview(rows: [String], pieces: [Piece],
                             score: Int, lines: Int, chain: Int, over: Bool) {
        var board: [Rune?] = Array(repeating: nil, count: StackGame.size * StackGame.size)
        for (r, row) in rows.enumerated() where r < StackGame.size {
            let chars = Array(row)
            for c in 0..<StackGame.size where c < chars.count {
                board[r * StackGame.size + c] = Rune.from(chars[c])
            }
        }
        self.board = board
        var tray: [Piece?] = Array(repeating: nil, count: StackGame.traySlots)
        for (i, piece) in pieces.enumerated() where i < StackGame.traySlots { tray[i] = piece }
        self.tray = tray
        self.score = score
        self.lines = lines
        self.chain = chain
        self.over = over
    }
}
