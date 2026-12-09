import AppKit
import CoreText
import SwiftUI

// Types used by Tokens.swift (generated), and helpers that apply tokens to SwiftUI.

struct DeckRGBA {
    let r, g, b, a: Double
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

extension Color {
    /// Color that changes with light/dark appearance
    static func deckDynamic(light: DeckRGBA, dark: DeckRGBA) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark.nsColor : light.nsColor
        })
    }
}

struct DeckShadowLayer { let x, y, blur, spread: Double; let color: DeckRGBA }

struct DeckShadowSet {
    let light: [DeckShadowLayer]
    let dark: [DeckShadowLayer]
}

/// Applies a shadow token. A spread-only ring layer (0 0 0 .5px) is drawn as a thin border that follows the corners.
struct DeckShadowModifier: ViewModifier {
    let set: DeckShadowSet
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let layers = scheme == .dark ? set.dark : set.light
        let soft = layers.filter { $0.blur > 0 }
        let ring = layers.first { $0.blur == 0 && $0.spread > 0 }
        return content
            .overlay {
                if let ring {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color(nsColor: ring.color.nsColor), lineWidth: ring.spread)
                }
            }
            .shadow(color: soft.first.map { Color(nsColor: $0.color.nsColor) } ?? .clear,
                    radius: (soft.first?.blur ?? 0) / 2, x: soft.first?.x ?? 0, y: soft.first?.y ?? 0)
    }
}

extension View {
    func deckShadow(_ set: DeckShadowSet, cornerRadius: CGFloat) -> some View {
        modifier(DeckShadowModifier(set: set, cornerRadius: cornerRadius))
    }
}

struct DeckMaterialSpec {
    let material: NSVisualEffectView.Material
    let blending: NSVisualEffectView.BlendingMode
    let fallback: Color
}

/// macOS translucent material. When 'Reduce transparency' is on, the system draws it opaque on its own.
struct DeckMaterialView: NSViewRepresentable {
    let spec: DeckMaterialSpec
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = spec.material
        v.blendingMode = spec.blending
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

struct DeckTextStyle {
    let weight: Int
    let size: CGFloat
    let lineHeight: CGFloat
    let tracking: CGFloat
    let mono: Bool

    var font: Font {
        if mono { return .system(size: size, weight: swiftWeight, design: .monospaced) }
        return DeckFonts.available ? .custom(DeckFonts.postScriptName(weight), size: size) : .system(size: size, weight: swiftWeight)
    }
    var nsFont: NSFont {
        if mono { return .monospacedSystemFont(ofSize: size, weight: nsWeight) }
        return NSFont(name: DeckFonts.postScriptName(weight), size: size) ?? .systemFont(ofSize: size, weight: nsWeight)
    }
    private var swiftWeight: Font.Weight {
        switch weight { case ..<300: .ultraLight; case ..<450: .regular; case ..<550: .medium; case ..<650: .semibold; default: .bold }
    }
    private var nsWeight: NSFont.Weight {
        switch weight { case ..<300: .ultraLight; case ..<450: .regular; case ..<550: .medium; case ..<650: .semibold; default: .bold }
    }
}

extension View {
    /// Applies font, tracking and line spacing at once
    func deckText(_ s: DeckTextStyle) -> some View {
        font(s.font).tracking(s.tracking).lineSpacing(max(0, s.lineHeight - s.size * 1.2))
    }
    func deckText(_ s: DeckTextStyle, weight: Int) -> some View {
        deckText(DeckTextStyle(weight: weight, size: s.size, lineHeight: s.lineHeight, tracking: s.tracking, mono: s.mono))
    }
}

struct DeckCurve {
    let c0x, c0y, c1x, c1y: Double
    func animation(_ duration: Double) -> Animation { .timingCurve(c0x, c0y, c1x, c1y, duration: duration) }
}

enum DeckFonts {
    private(set) static var available = false

    static func postScriptName(_ weight: Int) -> String {
        switch weight { case ..<300: "Pretendard-ExtraLight"; case ..<450: "Pretendard-Regular"; case ..<550: "Pretendard-Medium"; case ..<650: "Pretendard-SemiBold"; default: "Pretendard-Bold" }
    }

    /// Registers the Pretendard fonts in the app bundle's Resources/Fonts with the process
    static func register() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        for url in files where url.pathExtension == "otf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        available = NSFont(name: "Pretendard-Regular", size: 13) != nil
    }
}
