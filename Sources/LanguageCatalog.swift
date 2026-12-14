import Foundation

struct Language: Codable, Hashable, Identifiable {
    let code: String
    let name: String
    var id: String { code }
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
        if needle == "auto" { return "Otomatik" }
        if let match = all.first(where: { $0.code.lowercased() == needle }) { return match.name }
        // Google bazen `iw`/`he`, `jw`/`jv` gibi eş kodlar döndürür.
        let aliases = ["he": "iw", "jv": "jw", "zh": "zh-cn", "fil": "tl"]
        if let alias = aliases[needle], let match = all.first(where: { $0.code.lowercased() == alias }) { return match.name }
        if let match = all.first(where: { $0.code.lowercased().hasPrefix(needle + "-") }) { return match.name }
        return code.uppercased()
    }

    static func search(_ query: String) -> [Language] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        let locale = Locale(identifier: "tr_TR")
        return all.filter {
            $0.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], locale: locale) != nil
                || $0.code.range(of: q, options: .caseInsensitive) != nil
        }
    }
}
