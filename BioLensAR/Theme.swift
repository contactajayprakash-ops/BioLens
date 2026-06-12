import SwiftUI

/// Centralized look-and-feel for BioLens. Keeps the white-and-green palette consistent
/// across screens. Touch this file if you want to rebrand — nothing else should hold
/// color or font literals.
enum BioLensTheme {
    // MARK: - Palette
    /// Primary signature green — used for the accent tint, buttons, key icons.
    static let leaf       = Color(hex: 0x3DAF6E)
    /// Brighter green, used as the lighter side of gradients.
    static let leafLight  = Color(hex: 0x59CC83)
    /// Deep forest green for emphasis on light backgrounds.
    static let forest     = Color(hex: 0x1F7A4A)
    /// Very pale mint — used for tinted surfaces and badge fills.
    static let mint       = Color(hex: 0xE5F7EC)
    /// App background — barely-tinted off-white that pairs with white cards.
    static let cream      = Color(hex: 0xF6FBF7)
    /// Card surface — pure white for the foreground material.
    static let card       = Color.white
    /// Primary text on light backgrounds.
    static let inkPrimary = Color(hex: 0x14271B)
    /// Secondary text on light backgrounds.
    static let inkSecondary = Color(hex: 0x5C7064)

    // MARK: - Gradients
    static let leafGradient = LinearGradient(
        colors: [leafLight, leaf, forest],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let mintWash = LinearGradient(
        colors: [mint.opacity(0.85), cream],
        startPoint: .top,
        endPoint: .bottom
    )

    // MARK: - Typography
    /// Big display headings: rounded SF, heavy.
    static func display(_ size: CGFloat = 34) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }
    /// Section titles inside cards.
    static let cardTitle = Font.system(.headline, design: .rounded).weight(.bold)
    /// Smaller emphasized labels (badges, captions).
    static let pillFont = Font.system(.caption, design: .rounded).weight(.semibold)
}

// MARK: - Color hex helper
extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xff) / 255.0
        let g = Double((hex >> 8) & 0xff) / 255.0
        let b = Double(hex & 0xff) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Reusable view modifiers
extension View {
    /// Standard white card surface with soft green-tinted shadow + generous corner.
    func bioLensCard(padding: CGFloat = 16, corner: CGFloat = 18) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BioLensTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(BioLensTheme.mint.opacity(0.9), lineWidth: 1)
            )
            .shadow(color: BioLensTheme.leaf.opacity(0.08), radius: 10, x: 0, y: 4)
    }

    /// Pill chip — small rounded label, mint-on-leaf or custom tint.
    func bioLensPill(tint: Color = BioLensTheme.leaf) -> some View {
        self
            .font(BioLensTheme.pillFont)
            .foregroundColor(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tint.opacity(0.12), in: Capsule())
    }
}
