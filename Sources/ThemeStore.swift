import Foundation

/// Etkin temayı tutar, `UserDefaults`'a yazar ve değişimi duyurur.
final class ThemeStore {
    static let shared = ThemeStore()
    static let didChange = Notification.Name("ThemeStoreDidChange")

    private let key = "themeID"

    var presets: [ThemePreset] { ThemePreset.all }

    var current: ThemePreset {
        let id = UserDefaults.standard.string(forKey: key)
        return ThemePreset.all.first { $0.id == id } ?? .acid
    }

    func select(_ id: String) {
        guard ThemePreset.all.contains(where: { $0.id == id }), id != current.id else { return }
        UserDefaults.standard.set(id, forKey: key)
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }
}
