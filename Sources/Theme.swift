import Cocoa

/// Panel teması: zemin, metin tonları, kenarlık ve tek vurgu rengi.
struct ThemePreset: Equatable {
    let id: String
    let name: String
    let isLight: Bool
    let background: NSColor
    let text: NSColor
    let secondary: NSColor
    let separator: NSColor
    let border: NSColor
    let accent: NSColor
    /// Vurgu zemininin üstündeki yazı rengi (ör. hover'daki KOPYALA).
    let onAccent: NSColor
    /// İkincil vurgu (önizlemelerde gradyan için).
    let secondaryAccent: NSColor?
    let cornerRadius: CGFloat = 10

    static let error = NSColor(hex: 0xFF3B30)

    private static func dark(_ id: String, _ name: String, background: UInt32, accent: UInt32,
                             secondary: UInt32? = nil) -> ThemePreset {
        ThemePreset(id: id, name: name, isLight: false,
                    background: NSColor(hex: background),
                    text: NSColor(hex: 0xF5F5F5),
                    secondary: NSColor.white.withAlphaComponent(0.48),
                    separator: NSColor.white.withAlphaComponent(0.09),
                    border: NSColor.white.withAlphaComponent(0.55),
                    accent: NSColor(hex: accent),
                    onAccent: .black,
                    secondaryAccent: secondary.map { NSColor(hex: $0) })
    }

    private static func light(_ id: String, _ name: String, background: UInt32, text: UInt32 = 0x16181D,
                              accent: UInt32) -> ThemePreset {
        let ink = NSColor(hex: text)
        return ThemePreset(id: id, name: name, isLight: true,
                           background: NSColor(hex: background),
                           text: ink,
                           secondary: ink.withAlphaComponent(0.5),
                           separator: ink.withAlphaComponent(0.08),
                           border: ink.withAlphaComponent(0.22),
                           accent: NSColor(hex: accent),
                           onAccent: .white,
                           secondaryAccent: nil)
    }

    // Koyu
    static let acid = dark("acid", "Acid", background: 0x141414, accent: 0xCCFF00)
    static let phosphor = dark("phosphor", "Phosphor", background: 0x0C1410, accent: 0x00FF88)
    static let vapor = dark("vapor", "Vapor", background: 0x160E1C, accent: 0xFF2E9A, secondary: 0x00E5FF)
    static let ultra = dark("ultra", "Ultra", background: 0x100D1E, accent: 0x9B7BFF, secondary: 0x00E5FF)
    static let crimson = dark("crimson", "Crimson", background: 0x170D0D, accent: 0xFF4D42)
    static let brutal = dark("brutal", "Brutal", background: 0x000000, accent: 0xFFFFFF)
    static let midnight = dark("midnight", "Midnight", background: 0x0D1424, accent: 0x5EEAD4)

    // Açık
    static let paper = light("paper", "Paper", background: 0xFFFFFF, accent: 0x111111)
    static let sky = light("sky", "Sky", background: 0xF5F8FF, text: 0x0F1B33, accent: 0x2F6BFF)
    static let sakura = light("sakura", "Sakura", background: 0xFFF6F8, text: 0x2A1219, accent: 0xE0457B)
    static let mint = light("mint", "Mint", background: 0xF3FBF7, text: 0x0F2A1E, accent: 0x0E9F6E)
    static let sand = light("sand", "Sand", background: 0xFAF6EE, text: 0x2B2418, accent: 0xD9771F)

    static let darkThemes: [ThemePreset] = [acid, phosphor, vapor, ultra, crimson, midnight, brutal]
    static let lightThemes: [ThemePreset] = [paper, sky, sakura, mint, sand]
    static let all: [ThemePreset] = darkThemes + lightThemes
}

extension NSColor {
    /// Koyu ayar penceresinde okunabilir vurgu: çok koyu vurgular beyaza döner.
    var readableOnDark: NSColor {
        guard let c = usingColorSpace(.sRGB) else { return self }
        let luminance = 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
        return luminance < 0.3 ? .white : self
    }

    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}
