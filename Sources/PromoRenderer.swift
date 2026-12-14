import Cocoa

/// Ekran kaydı izni gerektirmeden bir görünümün katman ağacını bitmap'e çizer.
func renderLayer(of view: NSView, scale: CGFloat) -> NSImage? {
    view.wantsLayer = true
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    guard let layer = view.layer else { return nil }
    let size = view.bounds.size
    let width = Int(size.width * scale), height = Int(size.height * scale)
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.scaleBy(x: scale, y: scale)
    if view.isFlipped {
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
    }
    layer.render(in: ctx)
    guard let image = ctx.makeImage() else { return nil }
    return NSImage(cgImage: image, size: size)
}

/// `--promo <klasör>`: README ve tanıtım için görseller üretir.
@MainActor
enum PromoRenderer {
    private static let canvas = NSSize(width: 1600, height: 1000)

    static func run(outputDirectory: String, settingsView: NSView) {
        let dir = URL(fileURLWithPath: outputDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let panel = TranslationPanel()
        DemoGIF.render(to: dir.appendingPathComponent("demo.gif"))

        let sentence = TranslationContent(
            source: "Learning a new language takes time and patience.",
            translation: "Yeni bir dil öğrenmek zaman ve sabır ister.",
            error: nil, sourceLanguage: LanguageCatalog.name(for: "en"), targetLanguage: LanguageCatalog.name(for: "tr"))

        // 1) Kahraman görseli: metin seçimi + hemen altında panel.
        panel.themeOverride = .acid
        panel.expandedOverride = false
        var hero = sentence
        hero.words = demoWords
        if let image = panel.snapshot(hero) {
            save(compose(title: "Glint",
                         subtitle: L("Select text, tap ⌘ — the translation appears right below it.",
                                     "Metni seç, ⌘'ye bas — çeviri metnin hemen altında açılır."),
                         dark: true) { rect in
                drawFakeDocument(in: rect, panel: image)
            }, to: dir.appendingPathComponent("1-hero.png"))
        }

        // 2) Kelime kelime (dil öğrenenler için).
        panel.themeOverride = .sky
        panel.expandedOverride = true
        if let image = panel.snapshot(hero) {
            save(compose(title: L("Learn word by word", "Kelime kelime öğren"),
                         subtitle: L("Every word's part of speech and meanings, one click away.",
                                     "Her kelimenin türü ve anlamları tek tıkla açılır."),
                         dark: false) { rect in
                drawCentered(image, in: rect, maxHeight: rect.height - 20)
            }, to: dir.appendingPathComponent("2-word-by-word.png"))
        }

        // 3) Temalar.
        var shots: [NSImage] = []
        panel.expandedOverride = false
        let short = TranslationContent(source: "Good morning, have a nice day!",
                                       translation: "Günaydın, iyi günler!",
                                       error: nil, sourceLanguage: LanguageCatalog.name(for: "en"),
                                       targetLanguage: LanguageCatalog.name(for: "tr"))
        for theme in ThemePreset.all {
            panel.themeOverride = theme
            if let image = panel.snapshot(short) { shots.append(image) }
        }
        save(compose(title: L("\(ThemePreset.all.count) themes", "\(ThemePreset.all.count) tema"),
                     subtitle: L("Dark and light themes, applied instantly to the open panel.",
                                 "Koyu ve açık temalar; değişiklik açık panele anında uygulanır."),
                     dark: true) { rect in
            drawGrid(shots, in: rect, columns: 4)
        }, to: dir.appendingPathComponent("3-themes.png"))

        // 4) Ayarlar penceresi.
        settingsView.frame = NSRect(x: 0, y: 0, width: 760, height: 560)
        let host = NSWindow(contentRect: settingsView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        host.contentView = settingsView
        host.setFrameOrigin(NSPoint(x: -20000, y: -20000))
        host.orderFrontRegardless()
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        if let image = renderLayer(of: settingsView, scale: 2) {
            save(compose(title: L("Make it yours", "Her şey ayarlanabilir"),
                         subtitle: L("133 languages · triggers · panel size · pinning",
                                     "133 dil · tetikleyiciler · panel boyutu · sabitleme"),
                         dark: true) { rect in
                drawCentered(image, in: rect, maxHeight: rect.height - 10, corner: 12)
            }, to: dir.appendingPathComponent("4-settings.png"))
        }
        host.orderOut(nil)
    }

    private static let demoWords = [
        WordPair(word: "Learning", translation: "öğrenme", meanings: [
            DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["öğrenme", "bilgi", "öğrenim", "ilim"])]),
        WordPair(word: "new", translation: "yeni", meanings: [
            DictionaryEntry(partOfSpeech: L("adjective", "sıfat"), terms: ["yeni", "taze", "modern", "acemi"])]),
        WordPair(word: "language", translation: "dil", meanings: [
            DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["dil", "lisan", "anlatım", "üslup"])]),
        WordPair(word: "takes", translation: "alır", meanings: [
            DictionaryEntry(partOfSpeech: L("verb", "fiil"), terms: ["almak", "götürmek", "sürmek", "gerektirmek"])]),
        WordPair(word: "time", translation: "zaman", meanings: [
            DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["zaman", "süre", "vakit", "kez"]),
            DictionaryEntry(partOfSpeech: L("verb", "fiil"), terms: ["zamanlamak", "süre tutmak"])]),
        WordPair(word: "patience", translation: "sabır", meanings: [
            DictionaryEntry(partOfSpeech: L("noun", "isim"), terms: ["sabır", "tahammül", "dayanıklılık"])])
    ]

    // MARK: - Çizim

    private static func compose(title: String, subtitle: String, dark: Bool,
                                content: (NSRect) -> Void) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas.width * 2),
                                   pixelsHigh: Int(canvas.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = canvas
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        defer { NSGraphicsContext.restoreGraphicsState() }

        let bounds = NSRect(origin: .zero, size: canvas)
        let colors = dark ? [NSColor(hex: 0x1B1B1F), NSColor(hex: 0x08080A)]
                          : [NSColor(hex: 0xEEF3FF), NSColor(hex: 0xFFFFFF)]
        NSGradient(colors: colors)!.draw(in: bounds, angle: -90)

        let ink = dark ? NSColor.white : NSColor(hex: 0x0F1B33)
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 64, weight: .bold), .foregroundColor: ink, .kern: -1]
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 22, weight: .regular),
            .foregroundColor: ink.withAlphaComponent(0.6)]
        (title as NSString).draw(at: NSPoint(x: 100, y: canvas.height - 150), withAttributes: titleAttrs)
        (subtitle as NSString).draw(at: NSPoint(x: 102, y: canvas.height - 200), withAttributes: subAttrs)

        content(NSRect(x: 100, y: 70, width: canvas.width - 200, height: canvas.height - 320))
        return rep
    }

    private static func drawShadowed(_ image: NSImage, in rect: NSRect, corner: CGFloat = 10) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 40
        shadow.shadowOffset = NSSize(width: 0, height: -14)
        shadow.set()
        NSColor.black.setFill()
        NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: corner, yRadius: corner).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner).addClip()
        image.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func drawCentered(_ image: NSImage, in rect: NSRect, maxHeight: CGFloat, corner: CGFloat = 10) {
        let scale = min(1.4, maxHeight / image.size.height, rect.width / image.size.width)
        let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
        drawShadowed(image, in: NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                                       width: size.width, height: size.height), corner: corner * scale)
    }

    private static func drawGrid(_ images: [NSImage], in rect: NSRect, columns: Int) {
        guard !images.isEmpty else { return }
        let rows = Int(ceil(Double(images.count) / Double(columns)))
        let gap: CGFloat = 24
        let cellW = (rect.width - gap * CGFloat(columns - 1)) / CGFloat(columns)
        let cellH = (rect.height - gap * CGFloat(rows - 1)) / CGFloat(rows)
        for (i, image) in images.enumerated() {
            let col = i % columns, row = i / columns
            let scale = min(cellW / image.size.width, cellH / image.size.height)
            let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
            let x = rect.minX + CGFloat(col) * (cellW + gap) + (cellW - size.width) / 2
            let y = rect.maxY - CGFloat(row + 1) * cellH - CGFloat(row) * gap + (cellH - size.height) / 2
            drawShadowed(image, in: NSRect(origin: NSPoint(x: x, y: y), size: size), corner: 10 * scale)
        }
    }

    /// Sahte bir belge: satırlar, vurgulanmış seçim ve hemen altında panel.
    private static func drawFakeDocument(in rect: NSRect, panel: NSImage) {
        let doc = NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
        NSColor(hex: 0xF7F7F5).setFill()
        NSBezierPath(roundedRect: doc, xRadius: 14, yRadius: 14).fill()

        let font = NSFont.systemFont(ofSize: 24)
        let ink: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(hex: 0x222222)]
        let lines = [
            ("Most people underestimate how gradual progress really is.", false),
            ("Learning a new language takes time and patience.", true)
        ]
        var y = doc.maxY - 70
        var selectionRect = NSRect.zero
        for (text, selected) in lines {
            let size = (text as NSString).size(withAttributes: ink)
            let origin = NSPoint(x: doc.minX + 60, y: y)
            if selected {
                selectionRect = NSRect(x: origin.x - 3, y: origin.y - 3, width: size.width + 6, height: size.height + 6)
                NSColor(hex: 0xB3D4FF).setFill()
                selectionRect.fill()
            }
            (text as NSString).draw(at: origin, withAttributes: ink)
            y -= 54
        }
        let scale: CGFloat = 1.6
        let panelRect = NSRect(x: selectionRect.minX, y: selectionRect.minY - 8 - panel.size.height * scale,
                               width: panel.size.width * scale, height: panel.size.height * scale)
        drawShadowed(panel, in: panelRect, corner: 10 * scale)

        // ⌘ tuşu rozeti.
        let key = NSRect(x: doc.maxX - 170, y: doc.minY + 50, width: 96, height: 96)
        NSColor.white.setFill()
        let keyPath = NSBezierPath(roundedRect: key, xRadius: 18, yRadius: 18)
        keyPath.fill()
        NSColor(hex: 0xD0D0D0).setStroke()
        keyPath.lineWidth = 2
        keyPath.stroke()
        let cmd: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 48, weight: .medium),
                                                  .foregroundColor: NSColor(hex: 0x222222)]
        let cmdSize = ("⌘" as NSString).size(withAttributes: cmd)
        ("⌘" as NSString).draw(at: NSPoint(x: key.midX - cmdSize.width / 2, y: key.midY - cmdSize.height / 2),
                              withAttributes: cmd)
    }

    private static func save(_ rep: NSBitmapImageRep, to url: URL) {
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
        print("Wrote \(url.path)")
    }
}
