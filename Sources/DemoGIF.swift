import Cocoa
import ImageIO
import UniformTypeIdentifiers

/// README için animasyonlu demo: tarayıcıda yabancı metin seçilir, ⌘'ye basılır, panel açılır,
/// ardından "kelime kelime" bölümü açılır. Kurgusal bir site kullanılır.
@MainActor
enum DemoGIF {
    private static var size = NSSize(width: 1100, height: 680)
    private static var top: CGFloat { size.height }

    nonisolated private static let sentence = "Apprendre une nouvelle langue demande du temps et de la patience."
    nonisolated private static let before = "Chaque matin, Léa ouvre son carnet et note dix mots. "
    nonisolated private static let after = " Elle sait que les progrès sont lents, mais chaque petite étape compte."

    static func render(to url: URL) {
        let panel = TranslationPanel()
        panel.themeOverride = .acid
        var content = TranslationContent(
            source: sentence,
            translation: "Learning a new language takes time and patience.",
            error: nil,
            sourceLanguage: LanguageCatalog.name(for: "fr"),
            targetLanguage: LanguageCatalog.name(for: "en"))
        content.words = [
            WordPair(word: "Apprendre", translation: "learn", meanings: [
                DictionaryEntry(partOfSpeech: L("verb", "fiil"), terms: ["learn", "teach", "hear", "find out"])]),
            WordPair(word: "nouvelle", translation: "new", meanings: [
                DictionaryEntry(partOfSpeech: L("adjective", "sıfat"), terms: ["new", "fresh", "novel"]),
                DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["news", "short story"])]),
            WordPair(word: "langue", translation: "language", meanings: [
                DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["language", "tongue", "speech"])]),
            WordPair(word: "demande", translation: "requires", meanings: [
                DictionaryEntry(partOfSpeech: L("verb", "fiil"), terms: ["ask", "require", "demand"]),
                DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["request", "application"])]),
            WordPair(word: "temps", translation: "time", meanings: [
                DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["time", "weather", "tense"])]),
            WordPair(word: "patience", translation: "patience", meanings: [
                DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["patience", "endurance"])])
        ]
        panel.expandedOverride = false
        guard let collapsed = panel.snapshot(content) else { return }
        panel.expandedOverride = true
        guard let expanded = panel.snapshot(content) else { return }
        // Açık panel alttan taşmasın: panel üstü tuvalin üstünden ~330pt aşağıda başlar.
        size.height = (330 + expanded.size.height + 80).rounded()

        // Metin düzeni: seçilecek cümlenin ekrandaki yeri.
        let layout = TextLayout()
        let selStart = layout.point(at: before.count)
        let selEnd = layout.point(at: before.count + sentence.count)

        var frames: [(NSImage, Double)] = []
        func add(_ state: State, _ delay: Double) { frames.append((draw(state, layout: layout,
                                                                      collapsed: collapsed, expanded: expanded), delay)) }

        let rest = NSPoint(x: 820, y: 160)
        // 1) imleç seçimin başına gider
        for i in 0...10 {
            let t = ease(Double(i) / 10)
            add(State(cursor: lerp(rest, selStart, t), cursorIBeam: t > 0.6), 0.04)
        }
        add(State(cursor: selStart, cursorIBeam: true), 0.3)
        // 2) sürükleyerek seçim
        let steps = 26
        for i in 0...steps {
            let count = Int(Double(sentence.count) * ease(Double(i) / Double(steps)))
            let p = layout.point(at: before.count + count)
            add(State(cursor: p, cursorIBeam: true, selected: count), 0.045)
        }
        add(State(cursor: selEnd, cursorIBeam: true, selected: sentence.count), 0.5)
        // 3) ⌘
        add(State(cursor: selEnd, cursorIBeam: true, selected: sentence.count, keyDown: true), 0.25)
        // 4) panel açılır
        for i in 1...4 {
            let t = Double(i) / 4
            add(State(cursor: selEnd, cursorIBeam: true, selected: sentence.count, keyDown: i < 3,
                      panel: .collapsed, panelAlpha: t, panelOffset: (1 - t) * 6), 0.04)
        }
        add(State(cursor: selEnd, cursorIBeam: true, selected: sentence.count, panel: .collapsed), 1.6)
        // 5) imleç "WORD BY WORD" satırına gider ve tıklar
        let panelOrigin = layout.panelTopLeft(selection: sentence.count)
        let toggle = NSPoint(x: panelOrigin.x + 60, y: panelOrigin.y - toggleY(in: collapsed))
        for i in 0...10 {
            let t = ease(Double(i) / 10)
            add(State(cursor: lerp(selEnd, toggle, t), selected: sentence.count, panel: .collapsed), 0.04)
        }
        add(State(cursor: toggle, selected: sentence.count, panel: .collapsed, clicking: true), 0.15)
        add(State(cursor: toggle, selected: sentence.count, panel: .expanded), 4.0)

        write(frames, to: url)
    }

    // MARK: - Durum

    private enum PanelState { case none, collapsed, expanded }

    private struct State {
        var cursor: NSPoint
        var cursorIBeam = false
        var selected = 0
        var keyDown = false
        var panel: PanelState = .none
        var panelAlpha: Double = 1
        var panelOffset: Double = 0
        var clicking = false
    }

    /// Paragrafın satır düzeni (sabit genişlikte basit sözcük kaydırma).
    @MainActor private struct TextLayout {
        let font = NSFont.systemFont(ofSize: 21)
        let origin = NSPoint(x: 130, y: DemoGIF.top - 280)     // ilk satırın taban çizgisi (sol alt köken)
        let lineHeight: CGFloat = 34
        let width: CGFloat = 820
        let text = DemoGIF.before + DemoGIF.sentence + DemoGIF.after
        var lines: [(range: Range<Int>, string: String)] = []

        init() {
            var current = "", start = 0, index = 0
            for word in text.split(separator: " ", omittingEmptySubsequences: false).map(String.init) {
                let candidate = current.isEmpty ? word : current + " " + word
                if (candidate as NSString).size(withAttributes: [.font: font]).width > width, !current.isEmpty {
                    lines.append((start..<index, current))
                    start = index + 1
                    current = word
                } else {
                    current = candidate
                }
                index = start + current.count
            }
            lines.append((start..<text.count, current))
        }

        func point(at offset: Int) -> NSPoint {
            for (i, line) in lines.enumerated() where offset <= line.range.upperBound || i == lines.count - 1 {
                let local = max(0, min(offset - line.range.lowerBound, line.string.count))
                let prefix = String(line.string.prefix(local))
                let x = origin.x + (prefix as NSString).size(withAttributes: [.font: font]).width
                return NSPoint(x: x, y: origin.y - CGFloat(i) * lineHeight + 8)
            }
            return origin
        }

        /// Seçimin sol alt köşesi = panelin sol üst köşesi.
        func panelTopLeft(selection: Int) -> NSPoint {
            let startLine = lines.firstIndex { DemoGIF.before.count < $0.range.upperBound } ?? 0
            let endLine = lines.firstIndex { DemoGIF.before.count + selection <= $0.range.upperBound } ?? 0
            let x = startLine == endLine ? point(at: DemoGIF.before.count).x : origin.x
            return NSPoint(x: x, y: origin.y - CGFloat(endLine) * lineHeight - 12)
        }
    }

    private static func toggleY(in panel: NSImage) -> CGFloat {
        // Daraltılmış panelde "WORD BY WORD" satırı, alttaki KOPYALA satırının hemen üstünde.
        panel.size.height - 46
    }

    // MARK: - Çizim

    private static func draw(_ state: State, layout: TextLayout, collapsed: NSImage, expanded: NSImage) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        NSGradient(colors: [NSColor(hex: 0x23232A), NSColor(hex: 0x111114)])!
            .draw(in: NSRect(origin: .zero, size: size), angle: -90)

        // Tarayıcı penceresi
        let window = NSRect(x: 50, y: 30, width: size.width - 100, height: size.height - 60)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
        shadow.shadowBlurRadius = 30
        shadow.shadowOffset = NSSize(width: 0, height: -10)
        shadow.set()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: window, xRadius: 12, yRadius: 12).fill()
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: window, xRadius: 12, yRadius: 12).addClip()
        let toolbar = NSRect(x: window.minX, y: window.maxY - 52, width: window.width, height: 52)
        NSColor(hex: 0xF1F1F3).setFill()
        toolbar.fill()
        NSColor(hex: 0xDDDDE0).setFill()
        NSRect(x: toolbar.minX, y: toolbar.minY, width: toolbar.width, height: 1).fill()
        for (i, color) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
            NSColor(hex: UInt32(color)).setFill()
            NSBezierPath(ovalIn: NSRect(x: toolbar.minX + 20 + CGFloat(i) * 20, y: toolbar.midY - 6, width: 12, height: 12)).fill()
        }
        let address = NSRect(x: toolbar.midX - 210, y: toolbar.midY - 14, width: 420, height: 28)
        NSColor.white.setFill()
        NSBezierPath(roundedRect: address, xRadius: 8, yRadius: 8).fill()
        let addr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor(hex: 0x666670)]
        let addrText = "lagazette.example/culture/apprendre" as NSString
        let addrSize = addrText.size(withAttributes: addr)
        addrText.draw(at: NSPoint(x: address.midX - addrSize.width / 2, y: address.midY - addrSize.height / 2), withAttributes: addr)

        // Makale
        let kicker: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                                                     .foregroundColor: NSColor(hex: 0xC2410C), .kern: 1.5]
        ("CULTURE" as NSString).draw(at: NSPoint(x: layout.origin.x, y: top - 155), withAttributes: kicker)
        let headline: [NSAttributedString.Key: Any] = [.font: NSFont(name: "Georgia-Bold", size: 34) ?? NSFont.boldSystemFont(ofSize: 34),
                                                       .foregroundColor: NSColor(hex: 0x111111)]
        ("Dix mots par jour" as NSString).draw(at: NSPoint(x: layout.origin.x, y: top - 210), withAttributes: headline)
        let byline: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor(hex: 0x888888)]
        ("Par Claire Martin · 4 min de lecture" as NSString).draw(at: NSPoint(x: layout.origin.x, y: top - 240), withAttributes: byline)

        let body: [NSAttributedString.Key: Any] = [.font: layout.font, .foregroundColor: NSColor(hex: 0x222222)]
        let selRange = DemoGIF.before.count..<(DemoGIF.before.count + state.selected)
        for (i, line) in layout.lines.enumerated() {
            let y = layout.origin.y - CGFloat(i) * layout.lineHeight
            // Seçim vurgusu
            let lo = max(selRange.lowerBound, line.range.lowerBound), hi = min(selRange.upperBound, line.range.upperBound)
            if state.selected > 0, lo < hi {
                let a = layout.point(at: lo).x, b = layout.point(at: hi).x
                NSColor(hex: 0xB4D5FE).setFill()
                NSRect(x: a, y: y - 6, width: b - a, height: layout.lineHeight - 4).fill()
            }
            (line.string as NSString).draw(at: NSPoint(x: layout.origin.x, y: y - 2), withAttributes: body)
        }
        // Soluk sonraki paragraf
        NSColor(hex: 0xE6E6E8).setFill()
        let lastY = layout.origin.y - CGFloat(layout.lines.count) * layout.lineHeight - 10
        for (i, w) in [780.0, 820.0, 560.0].enumerated() {
            NSBezierPath(roundedRect: NSRect(x: layout.origin.x, y: lastY - CGFloat(i) * 30, width: w, height: 12),
                         xRadius: 6, yRadius: 6).fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        // Panel
        if state.panel != .none {
            let img = state.panel == .expanded ? expanded : collapsed
            let topLeft = layout.panelTopLeft(selection: state.selected)
            let rect = NSRect(x: topLeft.x, y: topLeft.y - img.size.height + state.panelOffset,
                              width: img.size.width, height: img.size.height)
            NSGraphicsContext.saveGraphicsState()
            let s = NSShadow()
            s.shadowColor = NSColor.black.withAlphaComponent(0.35 * state.panelAlpha)
            s.shadowBlurRadius = 24
            s.shadowOffset = NSSize(width: 0, height: -8)
            s.set()
            NSColor.black.withAlphaComponent(state.panelAlpha).setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: 10, yRadius: 10).fill()
            NSGraphicsContext.restoreGraphicsState()
            img.draw(in: rect, from: .zero, operation: .sourceOver, fraction: state.panelAlpha)
        }

        // ⌘ tuşu
        let key = NSRect(x: size.width - 170, y: 60, width: 86, height: 86)
        let pressed = state.keyDown
        NSGraphicsContext.saveGraphicsState()
        let ks = NSShadow()
        ks.shadowColor = NSColor.black.withAlphaComponent(0.4)
        ks.shadowBlurRadius = pressed ? 4 : 14
        ks.shadowOffset = NSSize(width: 0, height: pressed ? -1 : -5)
        ks.set()
        (pressed ? ThemePreset.acid.accent : NSColor(hex: 0x2A2A30)).setFill()
        NSBezierPath(roundedRect: key.offsetBy(dx: 0, dy: pressed ? -3 : 0), xRadius: 16, yRadius: 16).fill()
        NSGraphicsContext.restoreGraphicsState()
        let cmd: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 40, weight: .medium),
                                                  .foregroundColor: pressed ? NSColor.black : NSColor.white]
        let cs = ("⌘" as NSString).size(withAttributes: cmd)
        ("⌘" as NSString).draw(at: NSPoint(x: key.midX - cs.width / 2, y: key.midY - cs.height / 2 - (pressed ? 3 : 0)),
                               withAttributes: cmd)

        // İmleç
        drawCursor(at: state.cursor, iBeam: state.cursorIBeam, clicking: state.clicking)
        return image
    }

    private static func drawCursor(at p: NSPoint, iBeam: Bool, clicking: Bool) {
        if clicking {
            ThemePreset.acid.accent.withAlphaComponent(0.45).setFill()
            NSBezierPath(ovalIn: NSRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)).fill()
        }
        if iBeam {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: p.x, y: p.y - 13)); path.line(to: NSPoint(x: p.x, y: p.y + 13))
            path.move(to: NSPoint(x: p.x - 5, y: p.y + 13)); path.line(to: NSPoint(x: p.x + 5, y: p.y + 13))
            path.move(to: NSPoint(x: p.x - 5, y: p.y - 13)); path.line(to: NSPoint(x: p.x + 5, y: p.y - 13))
            NSColor.white.setStroke(); path.lineWidth = 4; path.stroke()
            NSColor.black.setStroke(); path.lineWidth = 1.6; path.stroke()
            return
        }
        let arrow = NSBezierPath()
        let pts = [(0, 0), (0, -22), (5, -17), (9, -26), (13, -24), (9, -15), (16, -15)]
        arrow.move(to: NSPoint(x: p.x, y: p.y))
        for (x, y) in pts.dropFirst() { arrow.line(to: NSPoint(x: p.x + CGFloat(x), y: p.y + CGFloat(y))) }
        arrow.close()
        NSColor.black.setFill(); arrow.fill()
        NSColor.white.setStroke(); arrow.lineWidth = 1.5; arrow.stroke()
    }

    // MARK: - Yardımcılar

    private static func ease(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }

    private static func lerp(_ a: NSPoint, _ b: NSPoint, _ t: Double) -> NSPoint {
        NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    private static func write(_ frames: [(NSImage, Double)], to url: URL) {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString,
                                                         frames.count, nil) else { return }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for (image, delay) in frames {
            guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
            let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay,
                                                         kCGImagePropertyGIFUnclampedDelayTime: delay]] as CFDictionary
            CGImageDestinationAddImage(dest, cg, props)
        }
        CGImageDestinationFinalize(dest)
        print("Wrote \(url.path)")
    }
}
