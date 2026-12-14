import Foundation

/// Arayüz dili. Varsayılan İngilizce; ayarlardan Türkçeye geçilebilir.
enum AppLanguage: String, CaseIterable, Identifiable {
    case en, tr
    var id: String { rawValue }
    var title: String { self == .en ? "ENGLISH" : "TÜRKÇE" }

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "") ?? .en
    }

    var locale: Locale { Locale(identifier: self == .en ? "en_US" : "tr_TR") }
}

/// İngilizce / Türkçe metin seçici.
func L(_ en: String, _ tr: String) -> String {
    AppLanguage.current == .en ? en : tr
}

/// Etkin arayüz diline göre büyük harf (Türkçede i → İ).
func upper(_ text: String) -> String {
    text.uppercased(with: AppLanguage.current.locale)
}
