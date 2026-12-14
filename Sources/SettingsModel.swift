import Cocoa
import Combine
import ServiceManagement

/// Metin seçiliyken ⌘ tuşuna tek başına basma tetikleyicisi.
enum CommandTap: String, CaseIterable, Identifiable {
    case off, single, double
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: return L("OFF", "KAPALI")
        case .single: return L("SINGLE ⌘", "TEK ⌘")
        case .double: return L("DOUBLE ⌘", "ÇİFT ⌘")
        }
    }
}

/// Özel tetikleyici kısayol (tuş kodu + değiştiriciler).
struct KeyShortcut: Equatable {
    var keyCode: UInt16
    var modifiers: NSEvent.ModifierFlags

    static let `default` = KeyShortcut(keyCode: 17, modifiers: [.control, .option])   // ⌃⌥T

    var display: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + Self.keyName(keyCode)
    }

    func matches(_ event: NSEvent) -> Bool {
        event.keyCode == keyCode
            && event.modifierFlags.intersection([.command, .shift, .option, .control]) == modifiers
    }

    private static func keyName(_ code: UInt16) -> String {
        let names: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
            12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4",
            22: "6", 23: "5", 25: "9", 26: "7", 28: "8", 29: "0", 31: "O", 32: "U", 34: "I", 35: "P",
            37: "L", 38: "J", 40: "K", 45: "N", 46: "M", 49: "SPACE", 36: "↩", 48: "⇥",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
            101: "F9", 109: "F10", 103: "F11", 111: "F12"
        ]
        return names[code] ?? "#\(code)"
    }
}

/// Tüm ayarların tek kaynağı. Her değişiklik anında `UserDefaults`'a yazılır ve duyurulur.
final class SettingsModel: ObservableObject {
    static let shared = SettingsModel()
    static let didChange = Notification.Name("SettingsModelDidChange")

    private let defaults = UserDefaults.standard

    // ARAYÜZ DİLİ
    @Published var appLanguage: AppLanguage { didSet { save("appLanguage", appLanguage.rawValue) } }

    // DİL
    @Published var targetLanguage: String { didSet { save("targetLanguage", targetLanguage); pushRecent(targetLanguage) } }
    @Published var sourceLanguage: String { didSet { save("sourceLanguage", sourceLanguage) } }
    @Published var autoReverse: Bool { didSet { save("autoReverse", autoReverse) } }
    @Published private(set) var recentLanguages: [String]

    // GÖRÜNÜM
    @Published var themeID: String { didSet { ThemeStore.shared.select(themeID) } }
    @Published var panelWidth: Double { didSet { save("panelWidth", panelWidth) } }
    @Published var fontSize: Double { didSet { save("fontSize", fontSize) } }
    @Published var showSource: Bool { didSet { save("showSource", showSource) } }
    @Published var showLanguageLabel: Bool { didSet { save("showLanguageLabel", showLanguageLabel) } }
    @Published var showCommandBadge: Bool { didSet { save("showCommandBadge", showCommandBadge) } }

    // DAVRANIŞ
    @Published var dragTrigger: Bool { didSet { save("dragTrigger", dragTrigger) } }
    @Published var commandTap: CommandTap { didSet { save("commandTap", commandTap.rawValue) } }
    @Published var shortcutTrigger: Bool { didSet { save("shortcutTrigger", shortcutTrigger) } }
    @Published var wordByWord: Bool { didSet { save("wordByWord", wordByWord) } }
    /// Paneldeki "kelime kelime" bölümü açık mı (son tercih hatırlanır).
    @Published var wordsExpanded: Bool { didSet { save("wordsExpanded", wordsExpanded) } }

    // SABİTLEME: panel sabit bir noktada (sol üst köşe) açılır.
    @Published var panelPinned: Bool { didSet { save("panelPinned", panelPinned) } }
    var pinnedTopLeft: NSPoint? {
        get {
            guard defaults.object(forKey: "pinnedX") != nil else { return nil }
            return NSPoint(x: defaults.double(forKey: "pinnedX"), y: defaults.double(forKey: "pinnedY"))
        }
        set {
            // Sürüklerken sık yazılır; bildirim göndermeye gerek yok.
            defaults.set(newValue?.x, forKey: "pinnedX")
            defaults.set(newValue?.y, forKey: "pinnedY")
        }
    }
    @Published var shortcut: KeyShortcut {
        didSet {
            defaults.set(Int(shortcut.keyCode), forKey: "shortcutKey")
            defaults.set(Int(shortcut.modifiers.rawValue), forKey: "shortcutMods")
            notify()
        }
    }
    @Published var autoCopy: Bool { didSet { save("autoCopy", autoCopy) } }
    @Published var escToClose: Bool { didSet { save("escToClose", escToClose) } }
    @Published var launchAtLogin: Bool { didSet { applyLaunchAtLogin() } }
    @Published private(set) var launchAtLoginError: String?

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: [
            "appLanguage": "en",
            "targetLanguage": Locale.preferredLanguages.first.map { String($0.prefix(2)) }.flatMap { $0 == "en" ? "tr" : $0 } ?? "tr", "sourceLanguage": "auto", "autoReverse": true,
            "panelWidth": 460.0, "fontSize": 13.0,
            "showSource": true, "showLanguageLabel": true, "showCommandBadge": true,
            "dragTrigger": true, "commandTap": CommandTap.single.rawValue,
            "shortcutTrigger": true, "wordByWord": true, "wordsExpanded": false,
            "autoCopy": false, "escToClose": true
        ])
        appLanguage = AppLanguage(rawValue: d.string(forKey: "appLanguage") ?? "") ?? .en
        targetLanguage = d.string(forKey: "targetLanguage") ?? "tr"
        sourceLanguage = d.string(forKey: "sourceLanguage") ?? "auto"
        autoReverse = d.bool(forKey: "autoReverse")
        recentLanguages = d.stringArray(forKey: "recentLanguages") ?? ["tr", "en", "de", "fr"]
        themeID = ThemeStore.shared.current.id
        panelWidth = d.double(forKey: "panelWidth")
        fontSize = d.double(forKey: "fontSize")
        showSource = d.bool(forKey: "showSource")
        showLanguageLabel = d.bool(forKey: "showLanguageLabel")
        showCommandBadge = d.bool(forKey: "showCommandBadge")
        dragTrigger = d.bool(forKey: "dragTrigger")
        commandTap = CommandTap(rawValue: d.string(forKey: "commandTap") ?? "") ?? .single
        shortcutTrigger = d.bool(forKey: "shortcutTrigger")
        wordByWord = d.bool(forKey: "wordByWord")
        wordsExpanded = d.bool(forKey: "wordsExpanded")
        panelPinned = d.bool(forKey: "panelPinned")
        if d.object(forKey: "shortcutKey") != nil, d.object(forKey: "shortcutTrigger") != nil {
            shortcut = KeyShortcut(keyCode: UInt16(d.integer(forKey: "shortcutKey")),
                                   modifiers: NSEvent.ModifierFlags(rawValue: UInt(d.integer(forKey: "shortcutMods"))))
        } else {
            shortcut = .default
        }
        autoCopy = d.bool(forKey: "autoCopy")
        escToClose = d.bool(forKey: "escToClose")
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: key)
        notify()
    }

    private func notify() {
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }

    private func pushRecent(_ code: String) {
        var list = recentLanguages.filter { $0 != code }
        list.insert(code, at: 0)
        recentLanguages = Array(list.prefix(4))
        defaults.set(recentLanguages, forKey: "recentLanguages")
    }

    private func applyLaunchAtLogin() {
        let service = SMAppService.mainApp
        let isOn = service.status == .enabled
        guard launchAtLogin != isOn else { return }
        do {
            if launchAtLogin { try service.register() } else { try service.unregister() }
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = error.localizedDescription
            DispatchQueue.main.async { self.launchAtLogin = isOn }
        }
    }
}
