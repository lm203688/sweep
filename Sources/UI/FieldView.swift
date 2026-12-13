import SwiftUI

/// Renders the arena. Pure drawing: every position comes from the engine in
/// normalized 0...1 coordinates.
struct FieldCanvas: View {
    @ObservedObject var game: SweepGame

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                Canvas { context, canvasSize in
                    draw(context: &context, size: canvasSize)
                }
                .background(Ink.ground)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Ink.rule, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .applyShake(game.shake)
        }
    }

    private func point(_ v: Vec2, _ size: CGSize) -> CGPoint {
        CGPoint(x: v.x * size.width, y: v.y * size.height)
    }

    private func draw(context: inout GraphicsContext, size: CGSize) {
        drawGrid(&context, size)
        drawArenaGlow(&context, size)
        drawOrbs(&context, size)
        drawErrors(&context, size)
        drawDarts(&context, size)
        drawSparks(&context, size)
        drawHalo(&context, size)
        drawPlayer(&context, size)
    }

    private func drawGrid(_ context: inout GraphicsContext, _ size: CGSize) {
        var grid = Path()
        for step in 1..<10 {
            let x = size.width * Double(step) / 10.0
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
            let y = size.height * Double(step) / 10.0
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(grid, with: .color(Color.white.opacity(0.045)), lineWidth: 1)
    }

    private func drawArenaGlow(_ context: inout GraphicsContext, _ size: CGSize) {
        let center = point(game.player, size)
        let radius = min(size.width, size.height) * 0.42
        let glow = Gradient(colors: [Ink.accent.opacity(0.10), Ink.accent.opacity(0.0)])
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                   width: radius * 2, height: radius * 2)),
            with: .radialGradient(glow, center: center, startRadius: 0, endRadius: radius)
        )
    }

    private func drawOrbs(_ context: inout GraphicsContext, _ size: CGSize) {
        for orb in game.orbs {
            let p = point(orb.pos, size)
            let r: CGFloat = 7
            let pulse = 1.0 + 0.18 * sin(orb.age * 4.0)
            var diamond = Path()
            diamond.move(to: CGPoint(x: p.x, y: p.y - r * pulse))
            diamond.addLine(to: CGPoint(x: p.x + r * pulse, y: p.y))
            diamond.addLine(to: CGPoint(x: p.x, y: p.y + r * pulse))
            diamond.addLine(to: CGPoint(x: p.x - r * pulse, y: p.y))
            diamond.closeSubpath()
            context.stroke(diamond, with: .color(orb.kind.tint), lineWidth: 1.6)
            context.fill(diamond, with: .color(orb.kind.tint.opacity(0.25)))
        }
    }

    private func drawErrors(_ context: inout GraphicsContext, _ size: CGSize) {
        for body in game.errors {
            let p = point(body.pos, size)
            let r = CGFloat(body.kind.radius) * min(size.width, size.height) * 1.55
            let ring = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            context.stroke(ring, with: .color(body.kind.tint.opacity(0.9)), lineWidth: 1.5)
            context.fill(ring, with: .color(body.kind.tint.opacity(0.16)))

            let mark = Path()
            switch body.kind {
            case .syntax:
                mark.move(to: CGPoint(x: p.x - r * 0.45, y: p.y - r * 0.45))
                mark.addLine(to: CGPoint(x: p.x + r * 0.45, y: p.y + r * 0.45))
                mark.move(to: CGPoint(x: p.x + r * 0.45, y: p.y - r * 0.45))
                mark.addLine(to: CGPoint(x: p.x - r * 0.45, y: p.y + r * 0.45))
            case .timer:
                mark.move(to: CGPoint(x: p.x - r * 0.4, y: p.y - r * 0.4))
                mark.addLine(to: CGPoint(x: p.x + r * 0.4, y: p.y - r * 0.4))
                mark.addLine(to: CGPoint(x: p.x, y: p.y + r * 0.45))
                mark.closeSubpath()
            case .drift:
                mark.move(to: CGPoint(x: p.x - r * 0.5, y: p.y - r * 0.15))
                mark.addLine(to: CGPoint(x: p.x + r * 0.5, y: p.y - r * 0.15))
                mark.move(to: CGPoint(x: p.x + r * 0.3, y: p.y - r * 0.42))
                mark.addLine(to: CGPoint(x: p.x + r * 0.5, y: p.y - r * 0.15))
                mark.move(to: CGPoint(x: p.x - r * 0.3, y: p.y + r * 0.35))
                mark.addLine(to: CGPoint(x: p.x - r * 0.5, y: p.y + r * 0.15))
            default:
                mark.move(to: CGPoint(x: p.x - r * 0.3, y: p.y - r * 0.2))
                mark.addQuadCurve(to: CGPoint(x: p.x + r * 0.3, y: p.y - r * 0.2),
                                  control: CGPoint(x: p.x, y: p.y - r * 0.65))
                mark.addLine(to: CGPoint(x: p.x, y: p.y + r * 0.2))
                mark.move(to: CGPoint(x: p.x, y: p.y + r * 0.45))
                mark.addLine(to: CGPoint(x: p.x, y: p.y + r * 0.52))
            }
            context.stroke(mark, with: .color(body.kind.tint), lineWidth: 1.4)
        }
    }

    private func drawDarts(_ context: inout GraphicsContext, _ size: CGSize) {
        for dart in game.darts {
            let p = point(dart.pos, size)
            let tail = point(Vec2(x: dart.pos.x - dart.vel.x * 0.012,
                                  y: dart.pos.y - dart.vel.y * 0.012), size)
            var shot = Path()
            shot.move(to: tail)
            shot.addLine(to: p)
            context.stroke(shot, with: .color(dart.tint), lineWidth: 2.2)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 2.2, y: p.y - 2.2, width: 4.4, height: 4.4)),
                         with: .color(dart.tint))
        }
    }

    private func drawSparks(_ context: inout GraphicsContext, _ size: CGSize) {
        for spark in game.sparks {
            let p = point(spark.pos, size)
            let fade = max(0, 1 - spark.age / spark.life)
            let r: CGFloat = 2.6 * fade
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(spark.tint.opacity(0.85 * fade)))
        }
    }

    private func drawHalo(_ context: inout GraphicsContext, _ size: CGSize) {
        guard let halo = game.probes.first(where: { $0.kind == .halo }) else { return }
        let center = point(game.player, size)
        let radius = min(size.width, size.height) * 0.075
        let orbit = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius * 1.15,
                                           width: radius * 2, height: radius * 2.3))
        context.stroke(orbit, with: .color(Palette.quiet.opacity(0.25)), lineWidth: 1)
        let node = point(Vec2(x: game.player.x + cos(game.haloAngle) * 0.070,
                              y: game.player.y + sin(game.haloAngle) * 0.070 * 1.15), size)
        let nodeR: CGFloat = CGFloat(4 + halo.level)
        context.fill(Path(ellipseIn: CGRect(x: node.x - nodeR, y: node.y - nodeR,
                                            width: nodeR * 2, height: nodeR * 2)),
                     with: .color(Palette.quiet))
    }

    private func drawPlayer(_ context: inout GraphicsContext, _ size: CGSize) {
        let p = point(game.player, size)
        let core: CGFloat = 9
        let ring = Path(ellipseIn: CGRect(x: p.x - core, y: p.y - core, width: core * 2, height: core * 2))
        context.fill(ring, with: .color(Ink.accent.opacity(0.9)))
        let outer = Path(ellipseIn: CGRect(x: p.x - core * 2.1, y: p.y - core * 2.1,
                                          width: core * 4.2, height: core * 4.2))
        context.stroke(outer, with: .color(Ink.accent.opacity(0.35)), lineWidth: 1)
    }
}

private extension View {
    @ViewBuilder
    func applyShake(_ amount: Double) -> some View {
        if amount > 0 {
            self.offset(x: CGFloat(sin(amount * 42) * amount * 6),
                        y: CGFloat(cos(amount * 37) * amount * 6))
        } else {
            self
        }
    }
}
