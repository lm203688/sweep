import SwiftUI

// MARK: - Desk theme
//
// Same bench as Field Notes, Drift and Intake: black ground, thin rules,
// monospaced labels. Sweep runs hot — an arena under load, so the accent is
// field cyan with alarm red reserved for shield loss.

enum Ink {
    static let ground = Color(red: 0.024, green: 0.027, blue: 0.031)
    static let panel = Color(red: 0.055, green: 0.063, blue: 0.071)
    static let panelLift = Color(red: 0.094, green: 0.106, blue: 0.118)
    static let rule = Color.white.opacity(0.12)
    static let dim = Color.white.opacity(0.45)
    static let body = Color.white.opacity(0.82)
    static let accent = Color(red: 0.42, green: 0.95, blue: 1.0)
    static let latent = Color(red: 1.0, green: 0.78, blue: 0.42)
    static let alarm = Color(red: 1.0, green: 0.37, blue: 0.64)
    static let warn = Color(red: 1.0, green: 0.38, blue: 0.46)
    static let ok = Color(red: 0.55, green: 1.0, blue: 0.69)
}

enum Face {
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func label(_ size: CGFloat = 11) -> Font {
        .system(size: size, weight: .medium, design: .monospaced)
    }
}

// MARK: - Small parts

struct SheetRule: View {
    var body: some View {
        Rectangle().fill(Ink.rule).frame(height: 1)
    }
}

struct Caption: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Face.label())
            .tracking(1.6)
            .foregroundStyle(Ink.dim)
    }
}

struct InstrumentButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Face.mono(15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(enabled ? Ink.accent.opacity(0.14) : Ink.panel)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(enabled ? Ink.accent.opacity(0.6) : Ink.rule, lineWidth: 1)
                )
                .foregroundStyle(enabled ? Ink.accent : Ink.dim)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct QuietButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Face.label(12))
                .foregroundStyle(Ink.dim)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Haptics

enum Tap {
    static func ok() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    static func settle() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    static func missed() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
        #endif
    }
}
