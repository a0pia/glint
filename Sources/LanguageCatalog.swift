import Foundation

struct Language: Codable, Hashable, Identifiable {
    let code: String
    let name: String
    var id: String { code }
    /// Arayüz diline göre ad: İngilizcede sistemin İngilizce adı, Türkçede katalogdaki ad.
    var displayName: String {
        guard AppLanguage.current == .en else { return name }
        let base = code.split(separator: "-").first.map(String.init) ?? code
        let english = Locale(identifier: "en_US").localizedString(forIdentifier: code.replacingOccurrences(of: "-", with: "_"))
            ?? Locale(identifier: "en_US").localizedString(forLanguageCode: base)
        return english ?? name
    }
    /// Kısa gösterim kodu: `zh-CN` → `ZH`, `mni-Mtei` → `MNI`.
    var shortCode: String { (code.split(separator: "-").first.map(String.init) ?? code).uppercased() }
}

/// `Resources/languages.json` içindeki dil listesi (Türkçe adlarla).
enum LanguageCatalog {
    static let all: [Language] = {
        if let url = Bundle.main.url(forResource: "languages", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Language].self, from: data),
           !list.isEmpty {
            return list.sorted { $0.name.compare($1.name, locale: Locale(identifier: "tr_TR")) == .orderedAscending }
        }
        return fallback
    }()

    private static let fallback: [Language] = [
        Language(code: "tr", name: "Türkçe"), Language(code: "en", name: "İngilizce"),
        Language(code: "de", name: "Almanca"), Language(code: "fr", name: "Fransızca"),
        Language(code: "es", name: "İspanyolca"), Language(code: "ru", name: "Rusça"),
        Language(code: "ar", name: "Arapça"), Language(code: "ja", name: "Japonca")
    ]

    static func name(for code: String) -> String {
        let needle = code.lowercased()
        if needle == "auto" { return L("Auto", "Otomatik") }
        if let match = all.first(where: { $0.code.lowercased() == needle }) { return match.displayName }
        // Google bazen `iw`/`he`, `jw`/`jv` gibi eş kodlar döndürür.
        let aliases = ["he": "iw", "jv": "jw", "zh": "zh-cn", "fil": "tl"]
        if let alias = aliases[needle], let match = all.first(where: { $0.code.lowercased() == alias }) { return match.displayName }
        if let match = all.first(where: { $0.code.lowercased().hasPrefix(needle + "-") }) { return match.displayName }
        return code.uppercased()
    }

    static func search(_ query: String) -> [Language] {
        let q = query.trimmingCharacters(in: .whitespaces)
        let locale = AppLanguage.current.locale
        let sorted = all.sorted { $0.displayName.compare($1.displayName, locale: locale) == .orderedAscending }
        guard !q.isEmpty else { return sorted }
        return sorted.filter {
            $0.displayName.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
                || $0.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
                || $0.code.range(of: q, options: .caseInsensitive) != nil
        }
    }
}
