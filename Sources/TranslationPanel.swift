import Cocoa
import QuartzCore

struct TranslationContent {
    var source: String
    var translation: String?
    var error: String?
    var sourceLanguage: String
    var targetLanguage: String
    var isLoading: Bool = false
    var dictionary: [DictionaryEntry] = []
    var words: [WordPair] = []
    var wordsLoading: Bool = false
}

/// Üstten alta doğru yerleşim yapabilmek için ters çevrilmiş görünüm.
private class FlippedView: NSView {
    override var isFlipped: Bool { true }
}


private func mono(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSFont {
    .monospacedSystemFont(ofSize: size, weight: weight)
}

/// Etiket stili: SF Mono, BÜYÜK HARF, +1.2 harf aralığı.
private func labelString(_ text: String, size: CGFloat = 9, color: NSColor, weight: NSFont.Weight = .medium) -> NSAttributedString {
    NSAttributedString(string: upper(text),
                       attributes: [.font: mono(size, weight), .foregroundColor: color, .kern: 1.2])
}

// MARK: - İnce kaydırma çubuğu

/// 2px, oluksuz overlay kaydırma çubuğu.
private final class ThinScroller: NSScroller {
    var knobColor: NSColor = NSColor.white.withAlphaComponent(0.35)

    override class var isCompatibleWithOverlayScrollers: Bool { true }

    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {}

    override func drawKnob() {
        let knob = rect(for: .knob)
        guard !knob.isEmpty else { return }
        knobColor.setFill()
        NSRect(x: bounds.maxX - 3, y: knob.minY, width: 2, height: knob.height).fill()
    }
}

// MARK: - [ KOPYALA ] butonu

/// Köşeli parantezli metin butonu; hover'da ters zemin.
private final class BracketButton: NSButton {
    var accent: NSColor = .white { didSet { refresh() } }
    var onAccent: NSColor = .black { didSet { refresh() } }
    var label: String = "" { didSet { refresh() } }
    private var hovering = false { didSet { refresh() } }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        wantsLayer = true
        setButtonType(.momentaryChange)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }

    private func refresh() {
        attributedTitle = labelString("[ \(label) ]", color: hovering ? onAccent : accent, weight: .semibold)
        layer?.backgroundColor = hovering ? accent.cgColor : NSColor.clear.cgColor
    }

    override var intrinsicContentSize: NSSize {
        let size = attributedTitle.size()
        return NSSize(width: ceil(size.width) + 8, height: 18)
    }
}

// MARK: - Plaka (zemin + kenarlık + sol çizgi)

/// Saf siyah, 0 radius, 1px kenarlıklı plaka; sol kenarda 2px vurgu çizgisi.
private final class PlateView: FlippedView {
    private let borderGradient = CAGradientLayer()
    private let borderMask = CAShapeLayer()
    private let spine = CAGradientLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        borderMask.fillColor = nil
        borderMask.strokeColor = NSColor.black.cgColor
        borderMask.lineWidth = 1
        borderGradient.mask = borderMask
        borderGradient.startPoint = CGPoint(x: 0, y: 0)
        borderGradient.endPoint = CGPoint(x: 1, y: 1)
        spine.startPoint = CGPoint(x: 0.5, y: 0)
        spine.endPoint = CGPoint(x: 0.5, y: 1)
        layer?.addSublayer(borderGradient)
        layer?.addSublayer(spine)
    }

    required init?(coder: NSCoder) { fatalError() }

    func apply(_ theme: ThemePreset, accent: NSColor, highlightBorder: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.backgroundColor = theme.background.cgColor

        let second = theme.secondaryAccent ?? accent
        let usesGradient = theme.secondaryAccent != nil && accent == theme.accent
        _ = (second, usesGradient, highlightBorder)
        let edge = accent == ThemePreset.error ? accent : theme.border
        borderGradient.colors = [edge.cgColor, edge.cgColor]
        spine.colors = [NSColor.clear.cgColor, NSColor.clear.cgColor]
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        borderGradient.frame = bounds
        borderMask.frame = bounds
        borderMask.path = CGPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 9.5, cornerHeight: 9.5, transform: nil)
        spine.frame = CGRect(x: 0, y: 0, width: 2, height: bounds.height)
        CATransaction.commit()
    }
}

// MARK: - Panel

/// İmlecin yanında beliren, çerçevesiz "keskin siyah" sonuç paneli.
final class TranslationPanel: NSPanel, NSTextViewDelegate {
    private var settings: SettingsModel { .shared }
    private var panelWidth: CGFloat { CGFloat(settings.panelWidth) }
    private let inset: CGFloat = 12
    private let leading: CGFloat = 14
    private let maxBodyHeight: CGFloat = 320
    private var bodyFontSize: CGFloat { CGFloat(settings.fontSize) }

    private let plate = PlateView(frame: NSRect(x: 0, y: 0, width: 460, height: 200))
    private let headerLabel = NSTextField(labelWithString: "")
    private let headerDivider = NSView()
    private let sourceLabel = NSTextField(wrappingLabelWithString: "")
    private let bodyScroll = NSScrollView()
    private let bodyTextView = NSTextView()
    private let copyButton = BracketButton()
    private let shortcutLabel = NSTextField(labelWithString: "")
    private let closeButton = NSButton()
    private let pinButton = NSButton()
    private var moveObserver: NSObjectProtocol?

    private var content: TranslationContent?
    private var currentTranslation: String?
    private var copied = false
    private var cursorVisible = true
    private var blinkTimer: Timer?

    private var outsideMonitor: Any?
    private var escGlobalMonitor: Any?
    private var escLocalMonitor: Any?
    private var themeObserver: NSObjectProtocol?
    private var settingsObserver: NSObjectProtocol?

    private var theme: ThemePreset { themeOverride ?? ThemeStore.shared.current }
    /// Tanıtım görselleri için: kayıtlı ayarlara dokunmadan tema / açık bölüm seçimi.
    var themeOverride: ThemePreset?
    var expandedOverride: Bool?
    private var accent: NSColor { content?.error != nil ? ThemePreset.error : theme.accent }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 200),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        setupViews()

        themeObserver = NotificationCenter.default.addObserver(forName: ThemeStore.didChange,
                                                               object: nil, queue: .main) { [weak self] _ in
            self?.applyTheme()
        }
        // Sabitliyken sürüklenen panelin yeni yerini hatırla.
        moveObserver = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification,
                                                              object: self, queue: .main) { [weak self] _ in
            guard let self, self.settings.panelPinned, self.isVisible, self.alphaValue == 1 else { return }
            self.settings.pinnedTopLeft = NSPoint(x: self.frame.minX, y: self.frame.maxY)
        }
        settingsObserver = NotificationCenter.default.addObserver(forName: SettingsModel.didChange,
                                                                  object: nil, queue: .main) { [weak self] _ in
            self?.refreshInPlace()
        }
    }

    /// Ayar değişince açık paneli sol üst köşesini koruyarak yeniden dizer.
    private func refreshInPlace() {
        guard isVisible, content != nil else { return }
        applyVisibility()
        applyTheme()
        let topLeft = NSPoint(x: frame.minX, y: frame.maxY)
        let height = layoutContent()
        setFrame(NSRect(x: topLeft.x, y: topLeft.y - height, width: panelWidth, height: height), display: true)
    }

    private func applyVisibility() {
        let hasResult = currentTranslation != nil
        headerLabel.isHidden = !settings.showLanguageLabel
        sourceLabel.isHidden = !settings.showSource
        copyButton.isHidden = !hasResult
        shortcutLabel.isHidden = !hasResult || !settings.showCommandBadge
    }

    deinit {
        for observer in [themeObserver, settingsObserver, moveObserver] {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    // MARK: - Kurulum

    private func setupViews() {
        let container = FlippedView(frame: plate.frame)
        contentView = container
        container.wantsLayer = true
        plate.autoresizingMask = [.width, .height]
        container.addSubview(plate)

        headerLabel.lineBreakMode = .byTruncatingTail
        headerLabel.maximumNumberOfLines = 1

        headerDivider.wantsLayer = true

        sourceLabel.font = mono(10)
        sourceLabel.maximumNumberOfLines = 2
        sourceLabel.lineBreakMode = .byTruncatingTail
        sourceLabel.isSelectable = true

        bodyTextView.isEditable = false
        bodyTextView.delegate = self
        bodyTextView.linkTextAttributes = [.cursor: NSCursor.pointingHand]
        bodyTextView.isSelectable = true
        bodyTextView.drawsBackground = false
        bodyTextView.textContainerInset = .zero
        bodyTextView.textContainer?.lineFragmentPadding = 0
        bodyTextView.textContainer?.widthTracksTextView = true
        bodyTextView.isHorizontallyResizable = false
        bodyTextView.isVerticallyResizable = true
        bodyTextView.autoresizingMask = [.width]

        let scroller = ThinScroller()
        bodyScroll.verticalScroller = scroller
        bodyScroll.drawsBackground = false
        bodyScroll.borderType = .noBorder
        bodyScroll.hasVerticalScroller = false
        bodyScroll.autohidesScrollers = true
        bodyScroll.scrollerStyle = .overlay
        bodyScroll.verticalScrollElasticity = .none
        bodyScroll.documentView = bodyTextView

        copyButton.label = L("COPY", "KOPYALA")
        copyButton.target = self
        copyButton.action = #selector(copyTranslation)
        copyButton.toolTip = L("Copy translation (⌘E)", "Çeviriyi kopyala (⌘E)")

        closeButton.isBordered = false
        closeButton.target = self
        closeButton.action = #selector(closeAction)
        closeButton.toolTip = L("Close (Esc)", "Kapat (Esc)")

        pinButton.isBordered = false
        pinButton.imagePosition = .imageOnly
        pinButton.target = self
        pinButton.action = #selector(togglePin)

        for view in [headerLabel, pinButton, closeButton, headerDivider, sourceLabel, bodyScroll, copyButton, shortcutLabel] {
            plate.addSubview(view)
        }
    }

    // MARK: - Tema

    /// Renkleri etkin temadan yeniden uygular; içerik ve yerleşim değişmez.
    private func applyTheme() {
        let theme = theme
        let accent = accent
        plate.apply(theme, accent: accent, highlightBorder: true)
        headerDivider.layer?.backgroundColor = theme.separator.cgColor
        (bodyScroll.verticalScroller as? ThinScroller)?.knobColor = accent.withAlphaComponent(0.6)
        bodyScroll.verticalScroller?.needsDisplay = true

        closeButton.attributedTitle = labelString("✕", size: 11, color: theme.secondary)
        let pinned = settings.panelPinned
        let pinImage = NSImage(systemSymbolName: pinned ? "pin.fill" : "pin", accessibilityDescription: L("Pin", "Sabitle"))?
            .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))
        pinButton.image = pinImage
        pinButton.contentTintColor = pinned ? accent : theme.secondary
        pinButton.toolTip = pinned ? L("Unpin — the panel opens under the selection again", "Sabitlemeyi kaldır — panel yine seçimin altında açılır")
                                   : L("Pin here — translations always open at this spot (drag by the header)", "Buraya sabitle — çeviriler hep bu konumda açılır (başlıktan sürükleyin)")
        copyButton.accent = accent
        copyButton.onAccent = theme.onAccent
        appearance = NSAppearance(named: theme.isLight ? .aqua : .darkAqua)
        copyButton.label = copied ? L("COPIED", "KOPYALANDI") : L("COPY", "KOPYALA")
        shortcutLabel.attributedStringValue = labelString("⌘E", color: accent)

        guard let content else { return }
        headerLabel.attributedStringValue = labelString(headerText(for: content), color: theme.secondary)
        sourceLabel.textColor = theme.text.withAlphaComponent(0.4)
        renderBody()
    }

    // MARK: - Gösterim

    /// İmleç noktasından, satırı kaplayan küçük bir çapa dikdörtgeni üretir.
    func present(_ content: TranslationContent, at point: NSPoint) {
        present(content, below: NSRect(x: point.x, y: point.y - 10, width: 0, height: 20))
    }

    /// Panelin sol üst köşesini çapanın sol alt köşesine, metnin hemen altına yerleştirir.
    func present(_ content: TranslationContent, below anchor: NSRect) {
        self.content = content
        currentTranslation = (content.isLoading || content.error != nil) ? nil : content.translation
        copied = false

        sourceLabel.stringValue = content.source
        applyVisibility()
        updateBlink(loading: content.isLoading)
        applyTheme()

        let height = layoutContent()
        let wasVisible = isVisible
        let target = settings.panelPinned
            ? pinnedFrame(size: NSSize(width: panelWidth, height: height))
            : framePlacing(size: NSSize(width: panelWidth, height: height), below: anchor)

        if wasVisible {
            setFrame(target, display: true)
            return
        }

        // Giriş: 90ms, alfa 0→1 + metinden 4px aşağı süzülme, yay yok.
        alphaValue = 0
        setFrame(target.offsetBy(dx: 0, dy: 4), display: true)
        orderFrontRegardless()
        installDismissMonitors()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.09
            context.timingFunction = CAMediaTimingFunction(name: .linear)
            animator().alphaValue = 1
            animator().setFrame(target, display: true)
        }
    }

    func dismiss() {
        removeDismissMonitors()
        updateBlink(loading: false)
        guard isVisible else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.06
            self.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
            self?.alphaValue = 1
        })
    }

    private func headerText(for content: TranslationContent) -> String {
        if content.error != nil { return L("ERROR", "HATA") }
        if content.isLoading || content.sourceLanguage.isEmpty { return "› \(content.targetLanguage)" }
        return "\(content.sourceLanguage) › \(content.targetLanguage)"
    }

    private func renderBody() {
        guard let content else { return }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = 1.35

        let text: NSAttributedString
        if content.isLoading {
            text = NSAttributedString(string: L("TRANSLATING ", "ÇEVİRİLİYOR ") + (cursorVisible ? "▌" : " "),
                                      attributes: [.font: mono(11, .medium), .foregroundColor: accent,
                                                   .kern: 1.2, .paragraphStyle: paragraph])
        } else if let error = content.error {
            text = NSAttributedString(string: L("ERROR: ", "HATA: ") + upper(error),
                                      attributes: [.font: mono(11, .semibold), .foregroundColor: ThemePreset.error,
                                                   .kern: 1.2, .paragraphStyle: paragraph])
        } else {
            let body = NSMutableAttributedString(string: content.translation ?? "",
                                                 attributes: [.font: mono(bodyFontSize), .foregroundColor: theme.text,
                                                              .paragraphStyle: paragraph])
            appendDetails(of: content, to: body)
            text = body
        }
        bodyTextView.textStorage?.setAttributedString(text)
    }

    /// Sözlük anlamları ve kelime kelime çeviri bölümleri.
    private func appendDetails(of content: TranslationContent, to body: NSMutableAttributedString) {
        let small = max(bodyFontSize - 2, 10)
        let spacing = NSMutableParagraphStyle()
        spacing.paragraphSpacingBefore = 10
        let row = NSMutableParagraphStyle()
        row.lineHeightMultiple = 1.25
        row.headIndent = 0

        func caption(_ title: String) {
            body.append(NSAttributedString(string: "\n" + upper(title) + "\n",
                                           attributes: [.font: mono(9, .medium), .foregroundColor: theme.secondary,
                                                        .kern: 1.2, .paragraphStyle: spacing]))
        }

        if !content.dictionary.isEmpty {
            caption(L("DICTIONARY", "SÖZLÜK"))
            for entry in content.dictionary {
                body.append(NSAttributedString(string: upper(entry.partOfSpeech) + "  ",
                                               attributes: [.font: mono(small - 1, .semibold), .foregroundColor: accent,
                                                            .kern: 0.8, .paragraphStyle: row]))
                body.append(NSAttributedString(string: entry.terms.joined(separator: ", ") + "\n",
                                               attributes: [.font: mono(small), .foregroundColor: theme.text,
                                                            .paragraphStyle: row]))
            }
        }

        if content.wordsLoading || !content.words.isEmpty {
            let expanded = expandedOverride ?? settings.wordsExpanded
            let count = content.wordsLoading ? "…" : "\(content.words.count)"
            let toggle = (expanded ? "▾ " : "▸ ") + L("WORD BY WORD", "KELİME KELİME") + " · \(count)"
            body.append(NSAttributedString(string: "\n", attributes: [.font: mono(9), .paragraphStyle: spacing]))
            body.append(NSAttributedString(string: toggle,
                                           attributes: [.font: mono(9, .semibold), .foregroundColor: accent,
                                                        .kern: 1.2, .paragraphStyle: spacing,
                                                        .link: URL(string: "hizliceviri://toggle-words")!]))
            body.append(NSAttributedString(string: "\n", attributes: [.font: mono(9)]))

            if expanded {
                let indent = NSMutableParagraphStyle()
                indent.firstLineHeadIndent = 14
                indent.headIndent = 14 + 10 * 7
                indent.lineHeightMultiple = 1.2
                let wordStyle = NSMutableParagraphStyle()
                wordStyle.paragraphSpacingBefore = 6
                wordStyle.lineHeightMultiple = 1.25

                for pair in content.words {
                    body.append(NSAttributedString(string: pair.word, attributes: [
                        .font: mono(small, .semibold), .foregroundColor: theme.text, .paragraphStyle: wordStyle]))
                    body.append(NSAttributedString(string: "  → ", attributes: [
                        .font: mono(small), .foregroundColor: accent, .paragraphStyle: wordStyle]))
                    body.append(NSAttributedString(string: (pair.translation.isEmpty ? "—" : pair.translation) + "\n",
                                                   attributes: [.font: mono(small), .foregroundColor: theme.text,
                                                                .paragraphStyle: wordStyle]))
                    for entry in pair.meanings.prefix(3) {
                        let pos = upper(entry.partOfSpeech)
                        let label = pos.count < 10 ? pos + String(repeating: " ", count: 10 - pos.count) : pos
                        body.append(NSAttributedString(string: label + " ", attributes: [
                            .font: mono(small - 2, .medium), .foregroundColor: theme.secondary,
                            .kern: 0.6, .paragraphStyle: indent]))
                        body.append(NSAttributedString(string: entry.terms.prefix(5).joined(separator: ", ") + "\n",
                                                       attributes: [.font: mono(small - 1),
                                                                    .foregroundColor: theme.text.withAlphaComponent(0.75),
                                                                    .paragraphStyle: indent]))
                    }
                }
            }
        }

        // Sondaki boş satırı at.
        if body.string.hasSuffix("\n") {
            body.deleteCharacters(in: NSRange(location: body.length - 1, length: 1))
        }
    }

    // Kelime kelime bölümünü aç/kapa.
    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        guard (link as? URL)?.host == "toggle-words" else { return false }
        settings.wordsExpanded.toggle()   // ayar bildirimi paneli yerinde yeniden dizer
        return true
    }

    private func updateBlink(loading: Bool) {
        blinkTimer?.invalidate()
        blinkTimer = nil
        cursorVisible = true
        guard loading else { return }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.cursorVisible.toggle()
            self.renderBody()
        }
        RunLoop.main.add(timer, forMode: .common)
        blinkTimer = timer
    }

    // MARK: - Yerleşim

    @discardableResult
    private func layoutContent() -> CGFloat {
        let width = panelWidth - leading - inset
        let headerHeight: CGFloat = 14
        let sourceHeight = sourceLabel.isHidden ? 0 : textHeight(sourceLabel.stringValue, font: mono(10), width: width, maxLines: 2)
        let contentHeight = bodyContentHeight(width: width)
        let bodyHeight = min(contentHeight, maxBodyHeight)

        var y: CGFloat = inset

        headerLabel.frame = NSRect(x: leading, y: y, width: width - 46, height: headerHeight)
        closeButton.frame = NSRect(x: panelWidth - inset - 16, y: y - 1, width: 16, height: 16)
        pinButton.frame = NSRect(x: panelWidth - inset - 16 - 22, y: y - 1, width: 16, height: 16)
        y += headerHeight + inset

        headerDivider.frame = NSRect(x: 0, y: y, width: panelWidth, height: 1)
        y += 1 + inset + 2

        if sourceHeight > 0 {
            sourceLabel.frame = NSRect(x: leading, y: y, width: width, height: sourceHeight)
            y += sourceHeight + 10
        } else {
            sourceLabel.frame = .zero
        }

        bodyScroll.hasVerticalScroller = contentHeight > maxBodyHeight
        bodyScroll.frame = NSRect(x: leading, y: y, width: width, height: bodyHeight)
        bodyTextView.frame = NSRect(x: 0, y: 0, width: width, height: max(contentHeight, bodyHeight))
        y += bodyHeight + 10

        if !copyButton.isHidden {
            let copyWidth = copyButton.intrinsicContentSize.width
            copyButton.frame = NSRect(x: leading - 4, y: y, width: copyWidth, height: 18)
            shortcutLabel.sizeToFit()
            shortcutLabel.frame = NSRect(x: panelWidth - inset - shortcutLabel.frame.width,
                                         y: y + 2, width: shortcutLabel.frame.width, height: 14)
            y += 18
        }

        let totalHeight = y + inset
        setContentSize(NSSize(width: panelWidth, height: totalHeight))
        plate.frame = NSRect(x: 0, y: 0, width: panelWidth, height: totalHeight)
        plate.needsLayout = true
        return totalHeight
    }

    private func bodyContentHeight(width: CGFloat) -> CGFloat {
        bodyTextView.frame = NSRect(x: 0, y: 0, width: width, height: 100)
        guard let textContainer = bodyTextView.textContainer,
              let layoutManager = bodyTextView.layoutManager else { return 20 }
        textContainer.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        layoutManager.ensureLayout(for: textContainer)
        return max(ceil(layoutManager.usedRect(for: textContainer).height), 20)
    }

    private func textHeight(_ text: String, font: NSFont, width: CGFloat, maxLines: Int) -> CGFloat {
        guard !text.isEmpty else { return 0 }
        let bounding = (text as NSString).boundingRect(with: NSSize(width: width, height: .greatestFiniteMagnitude),
                                                       options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                       attributes: [.font: font])
        let lineHeight = ceil(font.ascender - font.descender + font.leading)
        return min(ceil(bounding.height), lineHeight * CGFloat(maxLines))
    }

    private func framePlacing(size: NSSize, below anchor: NSRect) -> NSRect {
        let gap: CGFloat = 4
        let probe = NSPoint(x: anchor.minX, y: anchor.midY)
        let screen = NSScreen.screens.first { NSMouseInRect(probe, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        // Sol üst köşe = seçimin sol alt köşesi.
        var x = anchor.minX
        var y = anchor.minY - gap - size.height
        // Altta yer yoksa seçimin üstüne, sol alt köşe seçimin sol üstüne gelsin.
        if y < visible.minY + 8 { y = anchor.maxY + gap }

        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    // MARK: - Kapatma izleyicileri

    private func installDismissMonitors() {
        removeDismissMonitors()

        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.isVisible else { return }
            // Sabitliyken dışarı tıklamak paneli kapatmaz.
            if !self.settings.panelPinned, !self.frame.contains(NSEvent.mouseLocation) { self.dismiss() }
        }

        escGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, SettingsModel.shared.escToClose { self?.dismiss() }
        }

        escLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.settings.escToClose {
                self.dismiss()
                return nil
            }
            if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
               event.charactersIgnoringModifiers?.lowercased() == "e" {
                self.copyTranslation()
                return nil
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        for monitor in [outsideMonitor, escGlobalMonitor, escLocalMonitor] {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
        outsideMonitor = nil
        escGlobalMonitor = nil
        escLocalMonitor = nil
    }

    // MARK: - Eylemler

    @objc private func copyTranslation() {
        guard let text = currentTranslation else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        copied = true
        applyTheme()
        layoutContent()

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self, self.isVisible, self.copied else { return }
            self.copied = false
            self.applyTheme()
            self.layoutContent()
        }
    }

    // MARK: - Sabitleme

    @objc private func togglePin() {
        if settings.panelPinned {
            settings.panelPinned = false
        } else {
            settings.pinnedTopLeft = NSPoint(x: frame.minX, y: frame.maxY)
            settings.panelPinned = true
        }
    }

    /// Sabit konum: kaydedilmiş sol üst köşe, ekrana sığacak şekilde.
    private func pinnedFrame(size: NSSize) -> NSRect {
        let topLeft = settings.pinnedTopLeft ?? NSPoint(x: frame.minX, y: frame.maxY)
        let screen = NSScreen.screens.first { $0.frame.contains(topLeft) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = topLeft.x, y = topLeft.y - size.height
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSRect(x: x, y: y, width: size.width, height: size.height)
    }

    // MARK: - Görsel çıktı

    /// Paneli ekran dışında çizip görüntüsünü döndürür (tanıtım görselleri için).
    func snapshot(_ content: TranslationContent, scale: CGFloat = 2) -> NSImage? {
        self.content = content
        currentTranslation = content.translation
        copied = false
        sourceLabel.stringValue = content.source
        applyVisibility()
        applyTheme()
        let height = layoutContent()
        setFrame(NSRect(x: -20000, y: -20000, width: panelWidth, height: height), display: true)
        alphaValue = 1
        orderFrontRegardless()
        contentView?.layoutSubtreeIfNeeded()
        contentView?.displayIfNeeded()
        // Core Animation'ın katmanları işlemesi için kısa bir tur.
        RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        defer { orderOut(nil) }
        guard let view = contentView else { return nil }
        return renderLayer(of: view, scale: scale)
    }

    @objc private func closeAction() {
        dismiss()
    }
}
