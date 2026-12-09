import AppKit
import SwiftUI

// Basic design system components. All values come from Tokens.swift.

/// Icon-only button (28pt)
struct IconButton: View {
    let symbol: String
    var size: CGFloat = DeckToken.iconBtn
    var iconSize: CGFloat = 14
    var tint: Color = .deck.textSecondary
    var disabled = false
    var help: String? = nil
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(disabled ? Color.deck.textTertiary.opacity(0.6) : tint)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: DeckToken.rXs + 2, style: .continuous).fill(hover && !disabled ? Color.deck.bgHover : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .disabled(disabled)
        .onHover { hover = $0 }
        .help(help ?? "")
    }
}

/// Dims slightly while pressed
struct PressFade: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct DeckButton: ButtonStyle {
    enum Kind { case primary, secondary, ghost, danger }
    var kind: Kind = .secondary
    var height: CGFloat = DeckToken.btnHeightMd
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .deckText(height <= DeckToken.btnHeightSm ? DeckType.small : DeckType.bodyStrong, weight: 600)
            .padding(.horizontal, height <= DeckToken.btnHeightSm ? DeckToken.s2_5 : DeckToken.s3)
            .frame(height: height)
            .foregroundStyle(fg)
            .background(RoundedRectangle(cornerRadius: DeckToken.btnRadius, style: .continuous).fill(bg(pressed)))
            .overlay {
                if kind == .secondary {
                    RoundedRectangle(cornerRadius: DeckToken.btnRadius, style: .continuous).strokeBorder(Color.deck.borderDefault, lineWidth: 1)
                }
            }
            .onHover { hover = $0 }
            .contentShape(Rectangle())
    }

    private var fg: Color {
        switch kind {
        case .primary: .deck.primaryFg
        case .danger: .deck.danger
        default: .deck.textPrimary
        }
    }

    private func bg(_ pressed: Bool) -> Color {
        switch kind {
        case .primary: pressed ? .deck.primaryPressed : hover ? .deck.primaryHover : .deck.primary
        case .secondary: pressed ? .deck.bgPressed : hover ? .deck.bgHover : .deck.bgRaised
        case .ghost: pressed ? .deck.bgPressed : hover ? .deck.bgHover : .clear
        case .danger: pressed ? .deck.bgPressed : hover ? .deck.dangerSubtle : .clear
        }
    }
}

/// Site icon. Falls back to a globe placeholder
struct Favicon: View {
    let url: URL?
    var dimmed = false
    @Environment(Browser.self) private var browser

    var body: some View {
        Group {
            if let img = browser.favicons.image(url) {
                Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.deck.textTertiary)
                    .frame(width: DeckToken.favSize, height: DeckToken.favSize)
                    .background(RoundedRectangle(cornerRadius: DeckToken.favRadius, style: .continuous).fill(Color.deck.bgField))
            }
        }
        .frame(width: DeckToken.favSize, height: DeckToken.favSize)
        .clipShape(RoundedRectangle(cornerRadius: DeckToken.favRadius, style: .continuous))
        .saturation(dimmed ? 0 : 1)
        .opacity(dimmed ? 0.45 : 1)
    }
}

/// Spinner with an arc rotating over a faint track
struct Spinner: View {
    var size: CGFloat = 14
    @State private var spin = false
    var body: some View {
        ZStack {
            Circle().stroke(Color.deck.borderDefault, lineWidth: 1.75)
            Circle().trim(from: 0, to: 0.25)
                .stroke(Color.deck.textPrimary, style: StrokeStyle(lineWidth: 1.75, lineCap: .round))
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: DeckToken.durSpin).repeatForever(autoreverses: false), value: spin)
        }
        .frame(width: size, height: size)
        .onAppear { spin = true }
    }
}

/// Agent badge: a cursor inside a yellow circle, with a glow
struct AgentBadge: View {
    var still = false
    @State private var pulse = false
    var body: some View {
        ZStack {
            if !still {
                Circle().fill(Color.deck.agentHalo)
                    .scaleEffect(pulse ? 1.7 : 1)
                    .opacity(pulse ? 0 : 1)
                    .animation(.easeOut(duration: DeckToken.durPulse).repeatForever(autoreverses: false), value: pulse)
            }
            Circle().fill(Color.deck.agent)
            Image(systemName: "cursorarrow")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color.deck.primaryFg)
        }
        .frame(width: DeckToken.agentBadge, height: DeckToken.agentBadge)
        .onAppear { pulse = true }
    }
}

/// Background you can drag to move the window, like a title bar
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseUp(with event: NSEvent) {
            if event.clickCount == 2 { window?.performZoom(nil) } else { super.mouseUp(with: event) }
        }
    }
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

func formatBytes(_ b: UInt64) -> String {
    let mb = Double(b) / 1_048_576
    return mb >= 1024 ? String(format: "%.1f GB", mb / 1024) : String(format: "%.0f MB", mb)
}
