import SwiftUI

// MARK: - Board

struct BoardFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero

    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct BoardGrid: View {
    let board: [Rune?]
    let ghost: [GridPoint: Bool]

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(StackGame.size)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.022))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Ink.rule, lineWidth: 1)
                    )
                ForEach(0..<(StackGame.size * StackGame.size), id: \.self) { index in
                    CellTile(
                        rune: board[index],
                        ghost: ghost[GridPoint(x: index % StackGame.size, y: index / StackGame.size)]
                    )
                    .frame(width: cell - 4, height: cell - 4)
                    .position(
                        x: cell * (CGFloat(index % StackGame.size) + 0.5),
                        y: cell * (CGFloat(index / StackGame.size) + 0.5)
                    )
                }
            }
            .frame(width: side, height: side)
        }
    }
}

struct CellTile: View {
    let rune: Rune?
    let ghost: Bool?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(rune.map { $0.color.opacity(0.20) } ?? Color.white.opacity(0.035))
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(rune.map { $0.color.opacity(0.55) } ?? Ink.rule.opacity(0.55), lineWidth: 1)
            if let rune {
                Image(systemName: rune.glyph)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(rune.color)
            }
            if let ghost {
                let tint = ghost ? Ink.accent : Ink.alarm
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(tint.opacity(0.16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(tint.opacity(0.85), lineWidth: 1.2)
                    )
            }
        }
    }
}

// MARK: - Piece

struct PieceMini: View {
    let piece: Piece
    let cell: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(piece.cells.indices, id: \.self) { index in
                let point = piece.cells[index]
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(piece.rune.color.opacity(0.22))
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(piece.rune.color.opacity(0.7), lineWidth: 1)
                    Image(systemName: piece.rune.glyph)
                        .font(.system(size: cell * 0.46, weight: .semibold))
                        .foregroundStyle(piece.rune.color)
                }
                .frame(width: cell - 2, height: cell - 2)
                .offset(x: CGFloat(point.x) * cell, y: CGFloat(point.y) * cell)
            }
        }
        .frame(width: CGFloat(piece.width) * cell,
               height: CGFloat(piece.height) * cell,
               alignment: .topLeading)
    }
}
