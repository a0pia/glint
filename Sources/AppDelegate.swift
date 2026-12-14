import Cocoa
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem?
    private let monitor = SelectionMonitor()
    private let reader = SelectionReader()
    private let translator = Translator()
    private let settings = SettingsModel.shared
    private var panel: TranslationPanel?
    private var settingsWindow: SettingsWindowController?
    private var lastResult: Translation?
    private var lastWords: [WordPair] = []
    private var settingsObserver: NSObjectProtocol?

    /// Menüdeki hızlı dil listesi.
    private static let quickLanguages = ["tr", "en", "de", "fr", "es", "it", "ru", "ar", "ja", "zh-CN"]

    // MARK: - Yaşam döngüsü

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "character.book.closed.fill",
                                accessibilityDescription: "Glint")
            image?.isTemplate = true
            button.image = image
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item

        installMainMenu()
        syncMonitor()
        settingsObserver = NotificationCenter.default.addObserver(forName: SettingsModel.didChange,
                                                                  object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncMonitor(); self?.installMainMenu() }
        }

        monitor.onSelection = { [weak self] in
            guard let self else { return }
            Task { @MainActor in await self.translateSelection() }
        }
        monitor.start()

        let args = CommandLine.arguments
        if let index = args.firstIndex(of: "--promo"), index + 1 < args.count {
            let settingsView = NSHostingView(rootView: SettingsRootView(
                settings: .shared, ui: { let ui = SettingsUIState(); ui.tab = "appearance"; return ui }(),
                actions: SettingsActions(testSelection: { nil }, isTrusted: { true }, requestAccess: {})))
            PromoRenderer.run(outputDirectory: args[index + 1], settingsView: settingsView)
            NSApp.terminate(nil)
            return
        }
        if args.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.showDemo() }
            return
        }
        if args.contains("--settings") {
            DispatchQueue.main.async { [weak self] in self?.openSettings() }
        }

        if !reader.isTrusted {
            _ = reader.requestAccessibility()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        panel?.dismiss()
    }

    private func syncMonitor() {
        monitor.dragEnabled = settings.dragTrigger
        monitor.commandTap = settings.commandTap
        monitor.shortcutEnabled = settings.shortcutTrigger
        monitor.shortcut = settings.shortcut
        statusItem?.button?.toolTip = "Glint — \(triggerHint)"
    }

    private var triggerHint: String {
        var parts: [String] = []
        if settings.dragTrigger { parts.append(L("⌘ + drag", "⌘ + sürükle")) }
        switch settings.commandTap {
        case .single: parts.append(L("select + ⌘", "seç + ⌘"))
        case .double: parts.append(L("select + ⌘⌘", "seç + ⌘⌘"))
        case .off: break
        }
        if settings.shortcutTrigger { parts.append(L("select + ", "seç + ") + settings.shortcut.display) }
        return parts.isEmpty ? L("no trigger enabled", "tetikleyici kapalı") : parts.joined(separator: " · ")
    }

    /// Ayar penceresinde ⌘W, ⌘Q ve düzenleme kısayollarının çalışması için.
    private func installMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        let prefs = NSMenuItem(title: L("Settings…", "Ayarlar…"), action: #selector(openSettings), keyEquivalent: ",")
        prefs.target = self
        appMenu.addItem(prefs)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: L("Close Window", "Pencereyi Kapat"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        appMenu.addItem(NSMenuItem(title: L("Quit Glint", "Glint'ten Çık"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: L("Edit", "Düzen"))
        editMenu.addItem(NSMenuItem(title: L("Undo", "Geri Al"), action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: L("Cut", "Kes"), action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: L("Copy", "Kopyala"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: L("Paste", "Yapıştır"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: L("Select All", "Tümünü Seç"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = editMenu
        main.addItem(editItem)

        NSApp.mainMenu = main
    }

    /// Geliştirme/önizleme amaçlı örnek panel.
    private func showDemo() {
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        sharedPanel().present(
            TranslationContent(source: "The quick brown fox jumps over the lazy dog.",
                               translation: "Hızlı kahverengi tilki tembel köpeğin üzerinden atlar.",
                               error: nil,
                               sourceLanguage: LanguageCatalog.name(for: "en"),
                               targetLanguage: LanguageCatalog.name(for: "tr"),
                               words: [WordPair(word: "quick", translation: "hızlı"),
                                       WordPair(word: "brown", translation: "kahverengi"),
                                       WordPair(word: "fox", translation: "tilki"),
                                       WordPair(word: "jumps", translation: "atlar"),
                                       WordPair(word: "lazy", translation: "tembel"),
                                       WordPair(word: "dog", translation: "köpek")]),
            at: NSPoint(x: visible.midX, y: visible.midY))
    }

    // MARK: - Çeviri akışı

    private func translateSelection() async {
        let mouse = NSEvent.mouseLocation

        guard let text = await reader.readSelectedText() else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 5000 else { return }

        // Seçimin gerçek yeri biliniyorsa ona, yoksa imlece hizala.
        let anchor = reader.selectionRect() ?? NSRect(x: mouse.x, y: mouse.y - 10, width: 0, height: 20)
        let target = settings.targetLanguage
        let panel = sharedPanel()
        panel.present(
            TranslationContent(source: trimmed, translation: nil, error: nil, sourceLanguage: "",
                               targetLanguage: LanguageCatalog.name(for: target), isLoading: true),
            below: anchor)

        do {
            let result = try await translator.translate(trimmed, to: target,
                                                        from: settings.sourceLanguage,
                                                        autoReverse: settings.autoReverse)
            lastResult = result
            lastWords = []
            if settings.autoCopy {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(result.translated, forType: .string)
            }
            var shown = content(for: result)
            // Uzun metinlerde ilk 40 farklı kelime listelenir.
            let words = Array(Translator.words(in: trimmed).prefix(40))
            let wantsWords = settings.wordByWord && words.count >= 2
            if !settings.wordByWord { shown.dictionary = [] }
            shown.wordsLoading = wantsWords
            panel.present(shown, below: anchor)

            if wantsWords {
                let pairs = await translator.translateWords(words, from: result.detectedLanguage,
                                                            to: result.targetLanguage)
                // Bu arada yeni bir seçim çevrilmeye başladıysa eskiyi yazma.
                guard lastResult?.source == result.source, panel.isVisible else { return }
                shown.words = pairs
                shown.wordsLoading = false
                lastWords = pairs
                panel.present(shown, below: anchor)
            }
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            panel.present(
                TranslationContent(source: trimmed, translation: nil, error: message, sourceLanguage: "",
                                   targetLanguage: LanguageCatalog.name(for: target)),
                below: anchor)
        }
    }

    private func content(for result: Translation) -> TranslationContent {
        TranslationContent(source: result.source,
                           translation: result.translated,
                           error: nil,
                           sourceLanguage: LanguageCatalog.name(for: result.detectedLanguage),
                           targetLanguage: LanguageCatalog.name(for: result.targetLanguage),
                           dictionary: result.dictionary,
                           words: result.source == lastResult?.source ? lastWords : [])
    }

    private func sharedPanel() -> TranslationPanel {
        if let panel { return panel }
        let created = TranslationPanel()
        panel = created
        return created
    }

    // MARK: - Menü

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: "Glint", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let hint = NSMenuItem(title: triggerHint.prefix(1).uppercased() + triggerHint.dropFirst(), action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())

        if lastResult != nil {
            let show = NSMenuItem(title: L("Show last translation", "Son çeviriyi göster"), action: #selector(showLastResult), keyEquivalent: "")
            show.target = self
            menu.addItem(show)
            menu.addItem(.separator())
        }

        let current = settings.targetLanguage
        let languageItem = NSMenuItem(title: L("Translate to: ", "Hedef dil: ") + LanguageCatalog.name(for: current), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        var codes = settings.recentLanguages
        for code in Self.quickLanguages where !codes.contains(code) { codes.append(code) }
        if !codes.contains(current) { codes.insert(current, at: 0) }
        for code in codes {
            let item = NSMenuItem(title: LanguageCatalog.name(for: code), action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = code
            item.state = code == current ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        let more = NSMenuItem(title: L("All languages…", "Tüm diller…"), action: #selector(openSettings), keyEquivalent: "")
        more.target = self
        submenu.addItem(more)
        languageItem.submenu = submenu
        menu.addItem(languageItem)

        menu.addItem(.separator())

        if !reader.isTrusted {
            let trustItem = NSMenuItem(title: L("Grant Accessibility permission…", "Erişilebilirlik izni ver…"), action: #selector(openAccessibilitySettings), keyEquivalent: "")
            trustItem.target = self
            menu.addItem(trustItem)
        }

        let pin = NSMenuItem(title: L("Pin panel", "Paneli sabitle"), action: #selector(togglePinned), keyEquivalent: "")
        pin.target = self
        pin.state = settings.panelPinned ? .on : .off
        menu.addItem(pin)

        let prefs = NSMenuItem(title: L("Settings…", "Ayarlar…"), action: #selector(openSettings), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(prefs)
        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: L("Quit", "Çıkış"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func togglePinned() {
        if settings.panelPinned {
            settings.panelPinned = false
            return
        }
        // Henüz konum yoksa sağ üst köşeye sabitle.
        if settings.pinnedTopLeft == nil, let visible = NSScreen.main?.visibleFrame {
            settings.pinnedTopLeft = NSPoint(x: visible.maxX - CGFloat(settings.panelWidth) - 16, y: visible.maxY - 16)
        }
        settings.panelPinned = true
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let code = sender.representedObject as? String else { return }
        settings.targetLanguage = code
    }

    @objc private func showLastResult() {
        guard let result = lastResult else { return }
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        sharedPanel().present(content(for: result), at: NSPoint(x: visible.midX, y: visible.midY))
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let reader = reader
            settingsWindow = SettingsWindowController(
                testSelection: { await reader.readSelectedText() },
                isTrusted: { reader.isTrusted },
                requestAccess: { [weak self] in self?.openAccessibilitySettings() })
        }
        settingsWindow?.show()
    }

    @objc private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        _ = reader.requestAccessibility()
    }
}
