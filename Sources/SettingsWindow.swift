import Cocoa
import SwiftUI

// MARK: - Pencere denetleyicisi

/// 760×560 koyu ayar penceresi. Dock'ta belirmeden öne gelir.
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    init(testSelection: @escaping () async -> String?, isTrusted: @escaping () -> Bool, requestAccess: @escaping () -> Void) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                              styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = L("Glint — Settings", "Glint — Ayarlar")
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(hex: 0x141414)
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsRootView(
            settings: .shared,
            ui: SettingsUIState(),
            actions: SettingsActions(testSelection: testSelection, isTrusted: isTrusted, requestAccess: requestAccess)))
        window.center()
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) { fatalError() }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

/// Görünümlerin geçici durumu (komut satırı derlemesinde `@State` makrosu yok).
final class SettingsUIState: ObservableObject {
    @Published var tab: String = "language"
    @Published var query = ""
    @Published var editingSource = false
    @Published var recording = false
    var recorderMonitor: Any?
    @Published var trusted = false
    @Published var testStatus: String?
    @Published var testing = false
}

struct SettingsActions {
    let testSelection: () async -> String?
    let isTrusted: () -> Bool
    let requestAccess: () -> Void
}

// MARK: - Stil yardımcıları

private enum Style {
    static let bg = Color(nsColor: NSColor(hex: 0x141414))
    static let sidebar = Color(nsColor: NSColor(hex: 0x0E0E0E))
    static let line = Color.white.opacity(0.10)
    static let dim = Color.white.opacity(0.45)
    static let radius: CGFloat = 8
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

private struct Caption: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(upper(text))
            .font(Style.mono(9, .medium)).kerning(1.2).foregroundColor(Style.dim)
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: Style.radius).stroke(Style.line, lineWidth: 1))
    }
}

/// Mono, büyük harfli toggle satırı.
private struct ToggleRow: View {
    let title: String
    var note: String? = nil
    @Binding var isOn: Bool
    var accent: Color

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(upper(title))
                        .font(Style.mono(11, .medium)).kerning(0.8).foregroundColor(.white)
                    if let note { Text(note).font(Style.mono(10)).foregroundColor(Style.dim) }
                }
                Spacer()
                Text(isOn ? L("[ ON ]", "[ AÇIK ]") : L("[ OFF ]", "[ KAPALI ]"))
                    .font(Style.mono(10, .semibold)).kerning(1)
                    .foregroundColor(isOn ? accent : Style.dim)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct Chip: View {
    let title: String
    let selected: Bool
    let accent: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Style.mono(10, .semibold)).kerning(1)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .foregroundColor(selected ? .black : .white)
                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? accent : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(selected ? accent : Style.line, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Kök görünüm

private enum Tab: String, CaseIterable {
    case language = "language", appearance = "appearance", behavior = "behavior", about = "about"
    var title: String {
        switch self {
        case .language: return L("LANGUAGE", "DİL")
        case .appearance: return L("APPEARANCE", "GÖRÜNÜM")
        case .behavior: return L("BEHAVIOR", "DAVRANIŞ")
        case .about: return L("ABOUT", "HAKKINDA")
        }
    }
}

struct SettingsRootView: View {
    @ObservedObject var settings: SettingsModel
    @ObservedObject var ui: SettingsUIState
    let actions: SettingsActions
    private var tab: Tab { Tab(rawValue: ui.tab) ?? .language }

    private var accent: Color { Color(nsColor: ThemeStore.shared.current.accent.readableOnDark) }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Caption("GLINT").padding(.bottom, 18).padding(.leading, 12)
                ForEach(Tab.allCases, id: \.self) { item in
                    Button { ui.tab = item.rawValue } label: {
                        HStack(spacing: 8) {
                            Rectangle().fill(tab == item ? accent : .clear).frame(width: 2, height: 14)
                            Text(item.title).font(Style.mono(11, .semibold)).kerning(1.2)
                                .foregroundColor(tab == item ? .white : Style.dim)
                            Spacer()
                        }
                        .padding(.vertical, 8).padding(.horizontal, 10)
                        .background(RoundedRectangle(cornerRadius: 6).fill(tab == item ? Color.white.opacity(0.06) : .clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.top, 44).padding(.horizontal, 10)
            .frame(width: 180)
            .frame(maxHeight: .infinity)
            .background(Style.sidebar)
            .overlay(Rectangle().fill(Style.line).frame(width: 1), alignment: .trailing)

            Group {
                switch tab {
                case .language: LanguageTab(settings: settings, ui: ui, accent: accent)
                case .appearance: AppearanceTab(settings: settings)
                case .behavior: BehaviorTab(settings: settings, ui: ui, accent: accent)
                case .about: AboutTab(ui: ui, actions: actions, accent: accent)
                }
            }
            .padding(.top, 40).padding(.horizontal, 24).padding(.bottom, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Style.bg)
        .foregroundColor(.white)
        .frame(minWidth: 760, minHeight: 560)
    }
}

// MARK: - DİL

private struct LanguageTab: View {
    @ObservedObject var settings: SettingsModel
    @ObservedObject var ui: SettingsUIState
    let accent: Color
    private var editingSource: Bool {
        get { ui.editingSource }
        nonmutating set { ui.editingSource = newValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Caption(L("INTERFACE", "ARAYÜZ"))
                ForEach(AppLanguage.allCases) { lang in
                    Chip(title: lang.title, selected: settings.appLanguage == lang, accent: accent) {
                        settings.appLanguage = lang
                    }
                }
            }
            HStack(spacing: 8) {
                Caption(L("RECENT", "SON KULLANILAN"))
                ForEach(settings.recentLanguages, id: \.self) { code in
                    Chip(title: code.split(separator: "-").first.map { $0.uppercased() } ?? code,
                         selected: !editingSource && settings.targetLanguage == code, accent: accent) {
                        editingSource = false
                        settings.targetLanguage = code
                    }
                }
            }

            HStack(spacing: 8) {
                Chip(title: L("TARGET: ", "HEDEF: ") + upper(LanguageCatalog.name(for: settings.targetLanguage)),
                     selected: !editingSource, accent: accent) { editingSource = false }
                Chip(title: L("SOURCE: ", "KAYNAK: ") + upper(LanguageCatalog.name(for: settings.sourceLanguage)),
                     selected: editingSource, accent: accent) { editingSource = true }
                if editingSource && settings.sourceLanguage != "auto" {
                    Chip(title: L("BACK TO AUTO", "OTOMATİĞE DÖN"), selected: false, accent: accent) { settings.sourceLanguage = "auto" }
                }
            }

            TextField(L("Search languages…", "Dil ara…"), text: $ui.query)
                .textFieldStyle(.plain)
                .font(Style.mono(12))
                .padding(.horizontal, 10).padding(.vertical, 8)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Style.line, lineWidth: 1))

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(LanguageCatalog.search(ui.query)) { language in
                        let selected = editingSource ? settings.sourceLanguage == language.code
                                                     : settings.targetLanguage == language.code
                        Button {
                            if editingSource { settings.sourceLanguage = language.code }
                            else { settings.targetLanguage = language.code }
                        } label: {
                            HStack {
                                Text(language.shortCode).font(Style.mono(10, .semibold)).kerning(1)
                                    .foregroundColor(selected ? accent : Style.dim).frame(width: 46, alignment: .leading)
                                Text(language.displayName).font(Style.mono(12)).foregroundColor(.white)
                                Spacer()
                                if selected { Text("●").font(Style.mono(10)).foregroundColor(accent) }
                            }
                            .padding(.vertical, 7).padding(.horizontal, 10)
                            .background(selected ? Color.white.opacity(0.05) : .clear)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Rectangle().fill(Color.white.opacity(0.05)).frame(height: 1)
                    }
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Style.line, lineWidth: 1))

            ToggleRow(title: L("Auto-reverse", "Otomatik ters çevir"),
                      note: L("If the text is already in the target language, translate TR ↔ EN.", "Metin zaten hedef dildeyse TR ↔ EN çevrilir."),
                      isOn: $settings.autoReverse, accent: accent)
        }
    }
}

// MARK: - GÖRÜNÜM

private struct MiniPanel: View {
    let theme: ThemePreset
    let fontSize: Double
    var body: some View {
        let accent = Color(nsColor: theme.accent)
        VStack(alignment: .leading, spacing: 6) {
            Text("EN › TR").font(Style.mono(8, .medium)).kerning(1).foregroundColor(Color(nsColor: theme.secondary))
            Text(L("Hello world", "Merhaba dünya")).font(Style.mono(min(fontSize, 13))).foregroundColor(Color(nsColor: theme.text))
            Text(L("[ COPY ]", "[ KOPYALA ]")).font(Style.mono(8, .semibold)).foregroundColor(accent)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: theme.background)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(nsColor: theme.border), lineWidth: 1))
    }
}

private struct AppearanceTab: View {
    @ObservedObject var settings: SettingsModel
    private var accent: Color {
        Color(nsColor: (ThemePreset.all.first { $0.id == settings.themeID }?.accent ?? .white).readableOnDark)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Caption(L("DARK THEMES", "KOYU TEMALAR"))
                themeGrid(ThemePreset.darkThemes)
                Caption(L("LIGHT THEMES", "AÇIK TEMALAR"))
                themeGrid(ThemePreset.lightThemes)

                Card {
                    HStack {
                        Caption(L("PANEL WIDTH", "PANEL GENİŞLİĞİ"))
                        Spacer()
                        Text("\(Int(settings.panelWidth)) PX").font(Style.mono(10, .semibold)).foregroundColor(accent)
                    }
                    Slider(value: $settings.panelWidth, in: 400...640, step: 10).tint(accent)
                }

                Card {
                    Caption(L("FONT SIZE", "YAZI BOYUTU"))
                    HStack(spacing: 8) {
                        ForEach([11.0, 13.0, 15.0], id: \.self) { size in
                            Chip(title: "\(Int(size)) PT", selected: settings.fontSize == size, accent: accent) {
                                settings.fontSize = size
                            }
                        }
                    }
                }

                Card {
                    ToggleRow(title: L("Show source text", "Kaynak metni göster"), isOn: $settings.showSource, accent: accent)
                    ToggleRow(title: L("Show language label", "Dil etiketini göster"), isOn: $settings.showLanguageLabel, accent: accent)
                    ToggleRow(title: L("Show ⌘ badge", "⌘ rozetini göster"), isOn: $settings.showCommandBadge, accent: accent)
                }
            }
        }
    }
}

extension AppearanceTab {
    func themeGrid(_ themes: [ThemePreset]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
            ForEach(themes, id: \.id) { theme in
                let selected = settings.themeID == theme.id
                let mark = Color(nsColor: theme.accent.readableOnDark)
                Button { settings.themeID = theme.id } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        MiniPanel(theme: theme, fontSize: settings.fontSize)
                        HStack(spacing: 6) {
                            Circle().fill(Color(nsColor: theme.accent)).frame(width: 7, height: 7)
                                .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 0.5))
                            Text(theme.name.uppercased()).font(Style.mono(10, .semibold)).kerning(1.2)
                                .foregroundColor(selected ? .white : Style.dim)
                            Spacer()
                            if selected { Text("●").font(Style.mono(9)).foregroundColor(mark) }
                        }
                    }
                    .padding(8)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? mark : Style.line, lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - DAVRANIŞ

private struct ShortcutRecorder: View {
    @Binding var shortcut: KeyShortcut
    @ObservedObject var ui: SettingsUIState
    let accent: Color
    private var recording: Bool { ui.recording }

    var body: some View {
        Chip(title: recording ? L("PRESS KEYS…", "TUŞLARA BASIN…") : shortcut.display, selected: recording, accent: accent) {
            recording ? stop() : start()
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        ui.recording = true
        ui.recorderMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil }   // Esc: vazgeç
            let mods = event.modifierFlags.intersection([.command, .shift, .option, .control])
            guard !mods.isEmpty else { NSSound.beep(); return nil }
            shortcut = KeyShortcut(keyCode: event.keyCode, modifiers: mods)
            stop()
            return nil
        }
    }

    private func stop() {
        ui.recording = false
        if let monitor = ui.recorderMonitor { NSEvent.removeMonitor(monitor) }
        ui.recorderMonitor = nil
    }
}

private struct BehaviorTab: View {
    @ObservedObject var settings: SettingsModel
    @ObservedObject var ui: SettingsUIState
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                Caption(L("TRIGGERS · WORK TOGETHER", "TETİKLEYİCİLER · BİRLİKTE ÇALIŞIR"))
                ToggleRow(title: L("⌘ + drag", "⌘ + sürükle"), note: L("Hold ⌘ and select text with the mouse.", "⌘ basılıyken fareyle metin seçin."),
                          isOn: $settings.dragTrigger, accent: accent)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("SELECT + ⌘ KEY", "SEÇ + ⌘ TUŞU")).font(Style.mono(11, .medium)).kerning(0.8)
                        Text(L("Select text, then tap ⌘ on its own.", "Metni seçin, ⌘'ye tek başına basıp bırakın.")).font(Style.mono(10)).foregroundColor(Style.dim)
                    }
                    Spacer()
                    ForEach(CommandTap.allCases) { tap in
                        Chip(title: tap.title, selected: settings.commandTap == tap, accent: accent) {
                            settings.commandTap = tap
                        }
                    }
                }
                HStack {
                    ToggleRow(title: L("Select + shortcut", "Seç + kısayol"), note: L("Select text, press the shortcut. Click it to change.", "Metni seçin, kısayola basın. Değiştirmek için tıklayın."),
                              isOn: $settings.shortcutTrigger, accent: accent)
                    ShortcutRecorder(shortcut: $settings.shortcut, ui: ui, accent: accent)
                }
            }

            Card {
                ToggleRow(title: L("Word by word", "Kelime kelime çeviri"),
                          note: L("Lists every word with its meanings (first 40); dictionary for single words.", "Birden fazla kelimede her kelimeyi anlamlarıyla listeler (ilk 40); tek kelimede sözlük anlamları."),
                          isOn: $settings.wordByWord, accent: accent)
                ToggleRow(title: L("Copy translation to clipboard", "Çeviriyi otomatik panoya kopyala"), isOn: $settings.autoCopy, accent: accent)
                ToggleRow(title: L("Close with Esc", "Esc ile kapat"), isOn: $settings.escToClose, accent: accent)
                ToggleRow(title: L("Launch at login", "Açılışta başlat"), note: settings.launchAtLoginError,
                          isOn: $settings.launchAtLogin, accent: accent)
            }

            Text(L("Note: selected text is sent to Google Translate for translation.", "Not: seçili metin çeviri için Google Translate servisine gönderilir."))
                .font(Style.mono(10)).foregroundColor(Style.dim)
            Spacer()
        }
    }
}

// MARK: - HAKKINDA

private struct AboutTab: View {
    @ObservedObject var ui: SettingsUIState
    let actions: SettingsActions
    let accent: Color
    private var trusted: Bool { ui.trusted }
    private var testing: Bool { ui.testing }
    private var testStatus: String? { ui.testStatus }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                Text("GLINT").font(Style.mono(16, .bold)).kerning(2)
                Text(L("VERSION ", "SÜRÜM ") + version).font(Style.mono(10)).kerning(1).foregroundColor(Style.dim)
            }

            Card {
                HStack {
                    Caption(L("ACCESSIBILITY PERMISSION", "ERİŞİLEBİLİRLİK İZNİ"))
                    Spacer()
                    Text(trusted ? L("● GRANTED", "● VERİLDİ") : L("● MISSING", "● YOK")).font(Style.mono(10, .semibold))
                        .foregroundColor(trusted ? accent : Color(nsColor: ThemePreset.error))
                }
                Text(L("Needed to read selected text: System Settings → Privacy & Security → Accessibility.", "Seçili metni okumak için gerekli: Sistem Ayarları → Gizlilik ve Güvenlik → Erişilebilirlik."))
                    .font(Style.mono(10)).foregroundColor(Style.dim)
                Chip(title: L("OPEN SYSTEM SETTINGS", "SİSTEM AYARLARINI AÇ"), selected: false, accent: accent) {
                    actions.requestAccess()
                }
            }

            Card {
                Caption(L("TEST SELECTION", "SEÇİMİ TEST ET"))
                Text(L("After pressing the button, select text in another app within 3 seconds.", "Butona bastıktan sonra 3 saniye içinde başka bir uygulamada metin seçin."))
                    .font(Style.mono(10)).foregroundColor(Style.dim)
                Chip(title: testing ? L("WAITING…", "BEKLENİYOR…") : L("START TEST", "TESTİ BAŞLAT"), selected: testing, accent: accent) {
                    guard !testing else { return }
                    runTest()
                }
                if let testStatus {
                    Text(testStatus).font(Style.mono(11)).foregroundColor(.white).lineLimit(3)
                }
            }
            Spacer()
        }
        .onAppear { ui.trusted = actions.isTrusted() }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            if ui.trusted != actions.isTrusted() { ui.trusted = actions.isTrusted() }
        }
    }

    private func runTest() {
        let ui = ui
        ui.testing = true
        ui.testStatus = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            let text = await actions.testSelection()
            ui.testing = false
            if let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                ui.testStatus = L("✓ READ: ", "✓ OKUNDU: ") + "\"\(text.prefix(80))\""
            } else {
                ui.testStatus = actions.isTrusted() ? L("✕ No selected text found.", "✕ Seçili metin bulunamadı.") : L("✕ No accessibility permission.", "✕ Erişilebilirlik izni yok.")
            }
        }
    }
}
