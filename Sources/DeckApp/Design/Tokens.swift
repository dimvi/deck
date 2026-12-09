// Generated file. Do not edit; change design/tokens.js and run `node tools/gen-tokens.mjs`.
import AppKit
import SwiftUI

// Layer 1 · primitive tokens
enum DeckPalette {
    static let n0 = DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 1.0)
    static let n25 = DeckRGBA(r: 0.9804, g: 0.9804, b: 0.9804, a: 1.0)
    static let n50 = DeckRGBA(r: 0.9569, g: 0.9569, b: 0.9569, a: 1.0)
    static let n100 = DeckRGBA(r: 0.9216, g: 0.9216, b: 0.9216, a: 1.0)
    static let n150 = DeckRGBA(r: 0.8784, g: 0.8784, b: 0.8784, a: 1.0)
    static let n200 = DeckRGBA(r: 0.8314, g: 0.8314, b: 0.8314, a: 1.0)
    static let n300 = DeckRGBA(r: 0.6392, g: 0.6392, b: 0.6392, a: 1.0)
    static let n400 = DeckRGBA(r: 0.5412, g: 0.5412, b: 0.5412, a: 1.0)
    static let n500 = DeckRGBA(r: 0.4353, g: 0.4353, b: 0.4353, a: 1.0)
    static let n600 = DeckRGBA(r: 0.3216, g: 0.3216, b: 0.3216, a: 1.0)
    static let n700 = DeckRGBA(r: 0.2275, g: 0.2275, b: 0.2275, a: 1.0)
    static let n800 = DeckRGBA(r: 0.1647, g: 0.1647, b: 0.1647, a: 1.0)
    static let n850 = DeckRGBA(r: 0.1294, g: 0.1294, b: 0.1294, a: 1.0)
    static let n900 = DeckRGBA(r: 0.0941, g: 0.0941, b: 0.0941, a: 1.0)
    static let n950 = DeckRGBA(r: 0.0667, g: 0.0667, b: 0.0667, a: 1.0)
    static let n1000 = DeckRGBA(r: 0.0392, g: 0.0392, b: 0.0392, a: 1.0)
    static let y50 = DeckRGBA(r: 1.0, g: 0.9843, b: 0.902, a: 1.0)
    static let y100 = DeckRGBA(r: 1.0, g: 0.9569, b: 0.7608, a: 1.0)
    static let y200 = DeckRGBA(r: 1.0, g: 0.9137, b: 0.5412, a: 1.0)
    static let y300 = DeckRGBA(r: 1.0, g: 0.8667, b: 0.2784, a: 1.0)
    static let y400 = DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0)
    static let y500 = DeckRGBA(r: 0.9216, g: 0.7373, b: 0.0, a: 1.0)
    static let y600 = DeckRGBA(r: 0.7608, g: 0.6039, b: 0.0, a: 1.0)
    static let y700 = DeckRGBA(r: 0.5608, g: 0.4431, b: 0.0, a: 1.0)
    static let y800 = DeckRGBA(r: 0.3608, g: 0.2863, b: 0.0, a: 1.0)
    static let y900 = DeckRGBA(r: 0.1804, g: 0.1451, b: 0.0, a: 1.0)
    static let r50 = DeckRGBA(r: 1.0, g: 0.9451, b: 0.9451, a: 1.0)
    static let r400 = DeckRGBA(r: 1.0, g: 0.3882, b: 0.4118, a: 1.0)
    static let r500 = DeckRGBA(r: 0.898, g: 0.2824, b: 0.302, a: 1.0)
    static let r900 = DeckRGBA(r: 0.2314, g: 0.0706, b: 0.0784, a: 1.0)
    static let g50 = DeckRGBA(r: 0.9373, g: 0.9843, b: 0.9569, a: 1.0)
    static let g400 = DeckRGBA(r: 0.2392, g: 0.8392, b: 0.549, a: 1.0)
    static let g500 = DeckRGBA(r: 0.1843, g: 0.6196, b: 0.3843, a: 1.0)
    static let g900 = DeckRGBA(r: 0.0588, g: 0.1804, b: 0.1176, a: 1.0)
}

// Layer 2 · semantic tokens (light/dark)
extension Color {
    enum deck {
        /// window background, sidebar
        static let bgChrome = Color.deckDynamic(light: DeckRGBA(r: 0.9569, g: 0.9569, b: 0.9569, a: 1.0), dark: DeckRGBA(r: 0.0667, g: 0.0667, b: 0.0667, a: 1.0))
        /// web page card, system pages
        static let bgSurface = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 1.0), dark: DeckRGBA(r: 0.0941, g: 0.0941, b: 0.0941, a: 1.0))
        /// popovers, sheets, toasts, tooltips (one step lighter in dark mode so they stand out from dark pages)
        static let bgRaised = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 1.0), dark: DeckRGBA(r: 0.1647, g: 0.1647, b: 0.1647, a: 1.0))
        /// active tab, selected segment
        static let bgElevated = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 1.0), dark: DeckRGBA(r: 0.1647, g: 0.1647, b: 0.1647, a: 1.0))
        /// text fields, chips
        static let bgField = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.045), dark: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.06))
        /// hovered item
        static let bgHover = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.04), dark: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.05))
        /// pressed
        static let bgPressed = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.075), dark: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.09))
        /// keyboard-selected item, agent activity tile
        static let bgHighlight = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.9569, b: 0.7608, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.14))
        /// scrim behind sheets
        static let bgScrim = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.22), dark: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.58))
        /// dividers
        static let borderSubtle = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.07), dark: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.07))
        /// secondary buttons, keycap borders
        static let borderDefault = Color.deckDynamic(light: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.12), dark: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.12))
        /// body text
        static let textPrimary = Color.deckDynamic(light: DeckRGBA(r: 0.0941, g: 0.0941, b: 0.0941, a: 1.0), dark: DeckRGBA(r: 0.9216, g: 0.9216, b: 0.9216, a: 1.0))
        /// secondary text, sleeping tabs
        static let textSecondary = Color.deckDynamic(light: DeckRGBA(r: 0.4353, g: 0.4353, b: 0.4353, a: 1.0), dark: DeckRGBA(r: 0.6392, g: 0.6392, b: 0.6392, a: 1.0))
        /// section titles, metadata, placeholders
        static let textTertiary = Color.deckDynamic(light: DeckRGBA(r: 0.5412, g: 0.5412, b: 0.5412, a: 1.0), dark: DeckRGBA(r: 0.4353, g: 0.4353, b: 0.4353, a: 1.0))
        /// primary buttons, progress, toggles
        static let primary = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0))
        /// primary button hover
        static let primaryHover = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8667, b: 0.2784, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8667, b: 0.2784, a: 1.0))
        /// primary button pressed
        static let primaryPressed = Color.deckDynamic(light: DeckRGBA(r: 0.9216, g: 0.7373, b: 0.0, a: 1.0), dark: DeckRGBA(r: 0.9216, g: 0.7373, b: 0.0, a: 1.0))
        /// text on yellow (always black)
        static let primaryFg = Color.deckDynamic(light: DeckRGBA(r: 0.0392, g: 0.0392, b: 0.0392, a: 1.0), dark: DeckRGBA(r: 0.0392, g: 0.0392, b: 0.0392, a: 1.0))
        /// yellow used as text (contrast 4.5:1 or more)
        static let primaryText = Color.deckDynamic(light: DeckRGBA(r: 0.5608, g: 0.4431, b: 0.0, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8667, b: 0.2784, a: 1.0))
        /// agent badge, target outline
        static let agent = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0))
        /// glow around the agent target
        static let agentHalo = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.3), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.24))
        /// border of a page an agent is acting on
        static let agentEdge = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.6))
        /// inner glow of a page an agent is acting on
        static let agentGlow = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.7686, b: 0.0, a: 0.32), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.12))
        /// focus ring inner line
        static let focusBorder = Color.deckDynamic(light: DeckRGBA(r: 0.7608, g: 0.6039, b: 0.0, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 1.0))
        /// focus ring glow
        static let focusHalo = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.42), dark: DeckRGBA(r: 1.0, g: 0.8157, b: 0.0, a: 0.3))
        /// errors, insecure connections
        static let danger = Color.deckDynamic(light: DeckRGBA(r: 0.898, g: 0.2824, b: 0.302, a: 1.0), dark: DeckRGBA(r: 1.0, g: 0.3882, b: 0.4118, a: 1.0))
        /// error background
        static let dangerSubtle = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.9451, b: 0.9451, a: 1.0), dark: DeckRGBA(r: 0.2314, g: 0.0706, b: 0.0784, a: 1.0))
        /// success
        static let success = Color.deckDynamic(light: DeckRGBA(r: 0.1843, g: 0.6196, b: 0.3843, a: 1.0), dark: DeckRGBA(r: 0.2392, g: 0.8392, b: 0.549, a: 1.0))
        /// text selection, find results
        static let selection = Color.deckDynamic(light: DeckRGBA(r: 1.0, g: 0.9137, b: 0.5412, a: 1.0), dark: DeckRGBA(r: 0.3608, g: 0.2863, b: 0.0, a: 1.0))
        /// private tab icon, private chip text
        static let secret = Color.deckDynamic(light: DeckRGBA(r: 0.4863, g: 0.2275, b: 0.9294, a: 1.0), dark: DeckRGBA(r: 0.6549, g: 0.5451, b: 0.9804, a: 1.0))
        /// private tab row background, private chip background
        static let secretSoft = Color.deckDynamic(light: DeckRGBA(r: 0.4863, g: 0.2275, b: 0.9294, a: 0.1), dark: DeckRGBA(r: 0.6549, g: 0.5451, b: 0.9804, a: 0.14))
        /// window background (sidebar, toolbar) while a private tab is shown
        static let secretChrome = Color.deckDynamic(light: DeckRGBA(r: 0.9255, g: 0.9098, b: 0.9608, a: 1.0), dark: DeckRGBA(r: 0.0902, g: 0.0745, b: 0.1216, a: 1.0))
        /// address bar background while a private tab is shown
        static let secretField = Color.deckDynamic(light: DeckRGBA(r: 0.4863, g: 0.2275, b: 0.9294, a: 0.09), dark: DeckRGBA(r: 0.6549, g: 0.5451, b: 0.9804, a: 0.12))
        static var tabBgHover: Color { bgHover }
        static var tabBgActive: Color { bgElevated }
        static var fieldBg: Color { bgField }
    }
}

enum DeckShadow {
    /// active tab, selected segment
    static let xs = DeckShadowSet(
        light: [DeckShadowLayer(x: 0.0, y: 1.0, blur: 2.0, spread: 0.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.07)), DeckShadowLayer(x: 0.0, y: 0.0, blur: 0.0, spread: 0.5, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.07))],
        dark: [DeckShadowLayer(x: 0.0, y: 1.0, blur: 2.0, spread: 0.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.5))])
    /// popovers, find bar, toasts
    static let level1 = DeckShadowSet(
        light: [DeckShadowLayer(x: 0.0, y: 10.0, blur: 28.0, spread: -8.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.16)), DeckShadowLayer(x: 0.0, y: 0.0, blur: 0.0, spread: 0.5, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.09))],
        dark: [DeckShadowLayer(x: 0.0, y: 12.0, blur: 32.0, spread: -8.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.7)), DeckShadowLayer(x: 0.0, y: 0.0, blur: 0.0, spread: 0.5, color: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.16))])
    /// sheets, windows
    static let level2 = DeckShadowSet(
        light: [DeckShadowLayer(x: 0.0, y: 24.0, blur: 56.0, spread: -12.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.28)), DeckShadowLayer(x: 0.0, y: 0.0, blur: 0.0, spread: 0.5, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.12))],
        dark: [DeckShadowLayer(x: 0.0, y: 28.0, blur: 64.0, spread: -12.0, color: DeckRGBA(r: 0.0, g: 0.0, b: 0.0, a: 0.85)), DeckShadowLayer(x: 0.0, y: 0.0, blur: 0.0, spread: 0.5, color: DeckRGBA(r: 1.0, g: 1.0, b: 1.0, a: 0.16))])
}

enum DeckMaterial {
    /// window frame, sidebar. Solid fallback: bg-chrome
    static let chrome = DeckMaterialSpec(material: .sidebar, blending: .behindWindow, fallback: Color.deck.bgChrome)
    /// address suggestions, downloads popover. Solid fallback: bg-raised
    static let popover = DeckMaterialSpec(material: .popover, blending: .withinWindow, fallback: Color.deck.bgRaised)
    /// tooltips. Solid fallback: bg-raised
    static let tooltip = DeckMaterialSpec(material: .toolTip, blending: .withinWindow, fallback: Color.deck.bgRaised)
}

enum DeckType {
    /// new tab clock
    static let clock = DeckTextStyle(weight: 200, size: 96.0, lineHeight: 96.0, tracking: -3.84, mono: false)
    /// system page title
    static let display = DeckTextStyle(weight: 600, size: 24.0, lineHeight: 30.0, tracking: -0.48, mono: false)
    /// sheet title
    static let title = DeckTextStyle(weight: 600, size: 15.0, lineHeight: 21.0, tracking: -0.15, mono: false)
    /// tab titles, menus, default text
    static let body = DeckTextStyle(weight: 400, size: 13.0, lineHeight: 18.0, tracking: -0.065, mono: false)
    /// emphasis, buttons
    static let bodyStrong = DeckTextStyle(weight: 600, size: 13.0, lineHeight: 18.0, tracking: -0.065, mono: false)
    /// descriptions, secondary info
    static let small = DeckTextStyle(weight: 400, size: 12.0, lineHeight: 17.0, tracking: 0.0, mono: false)
    /// metadata, status
    static let caption = DeckTextStyle(weight: 500, size: 11.0, lineHeight: 14.0, tracking: 0.0, mono: false)
    /// section titles
    static let label = DeckTextStyle(weight: 600, size: 11.0, lineHeight: 14.0, tracking: 0.0, mono: false)
    /// agent refs (@e12), error codes
    static let mono = DeckTextStyle(weight: 500, size: 11.0, lineHeight: 14.0, tracking: 0.0, mono: true)
}

// Spacing · radii · motion · component sizes (pt, seconds)
enum DeckToken {
    static let s0_5: CGFloat = 2.0
    static let s1: CGFloat = 4.0
    static let s1_5: CGFloat = 6.0
    static let s2: CGFloat = 8.0
    static let s2_5: CGFloat = 10.0
    static let s3: CGFloat = 12.0
    static let s4: CGFloat = 16.0
    static let s5: CGFloat = 20.0
    static let s6: CGFloat = 24.0
    static let s8: CGFloat = 32.0
    static let s10: CGFloat = 40.0
    static let rXs: CGFloat = 6.0
    static let rSm: CGFloat = 10.0
    static let rMd: CGFloat = 12.0
    static let rLg: CGFloat = 16.0
    static let rXl: CGFloat = 22.0
    static let rFull: CGFloat = 999.0
    static let durFast: Double = 0.12
    static let durBase: Double = 0.18
    static let durSlow: Double = 0.26
    static let durSpin: Double = 0.8
    static let durPulse: Double = 1.8
    static let ease = DeckCurve(c0x: 0.2, c0y: 0.0, c1x: 0.0, c1y: 1.0)
    static let easeOut = DeckCurve(c0x: 0.0, c0y: 0.0, c1x: 0.2, c1y: 1.0)
    static let windowRadius: CGFloat = 20.0
    static let topBarHeight: CGFloat = 40.0
    static let sidebarWidth: CGFloat = 240.0
    static let sidebarPad: CGFloat = s2_5
    static let pageInset: CGFloat = s2
    static let pageRadius: CGFloat = rMd
    static let tabHeight: CGFloat = 32.0
    static let tabRadius: CGFloat = rSm
    static let favSize: CGFloat = 16.0
    static let favRadius: CGFloat = 4.0
    static let fieldHeight: CGFloat = 32.0
    static let fieldRadius: CGFloat = rSm
    static let btnHeightSm: CGFloat = 24.0
    static let btnHeightMd: CGFloat = 30.0
    static let btnHeightLg: CGFloat = 36.0
    static let btnRadius: CGFloat = rSm
    static let iconBtn: CGFloat = 28.0
    static let iconSm: CGFloat = 12.0
    static let iconMd: CGFloat = 16.0
    static let popoverRadius: CGFloat = rLg
    static let popoverPad: CGFloat = s1_5
    static let sheetRadius: CGFloat = rXl
    static let agentBadge: CGFloat = 18.0
    static let progressHeight: CGFloat = 3.0
}
