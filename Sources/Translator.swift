import Foundation

/// Sözlükteki bir sözcük türü ve anlamları (ör. "isim": ["ev", "konut"]).
struct DictionaryEntry {
    let partOfSpeech: String
    let terms: [String]
}

/// Kelime kelime çeviride bir satır.
struct WordPair {
    let word: String
    let translation: String
    var meanings: [DictionaryEntry] = []
}

struct Translation {
    let source: String
    let translated: String
    let detectedLanguage: String
    let targetLanguage: String
    var dictionary: [DictionaryEntry] = []
}

enum TranslationError: LocalizedError {
    case badURL
    case http(Int)
    case invalidResponse
    case emptyResult
    case network(String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return L("Could not build the request URL.", "Çeviri adresi oluşturulamadı.")
        case .http(let code):
            return L("Translation service did not respond (HTTP \(code)).", "Çeviri servisi yanıt vermedi (HTTP \(code)).")
        case .invalidResponse:
            return L("Could not read the translation response.", "Çeviri yanıtı okunamadı.")
        case .emptyResult:
            return L("The translation came back empty.", "Çeviri sonucu boş geldi.")
        case .network(let message):
            return L("No connection: \(message)", "Bağlantı hatası: \(message)")
        }
    }
}

/// Google'ın ücretsiz (anahtarsız) çeviri uç noktasını kullanır.
final class Translator {
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        return URLSession(configuration: configuration)
    }()

    private static let userAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"

    func translate(_ text: String, to target: String, from source: String = "auto",
                   autoReverse: Bool = true) async throws -> Translation {
        let first = try await request(text, source: source, target: target)
        guard autoReverse else { return first }

        // Metin zaten hedef dildeyse mantıklı bir dile çevir.
        let sameLanguage = isSameLanguage(first.detectedLanguage, target)
        let unchanged = first.translated.trimmingCharacters(in: .whitespacesAndNewlines)
            == text.trimmingCharacters(in: .whitespacesAndNewlines)

        if sameLanguage || unchanged {
            let alternative = target.lowercased().hasPrefix("en") ? "tr" : "en"
            if !isSameLanguage(alternative, target),
               let second = try? await request(text, source: source, target: alternative) {
                return second
            }
        }

        return first
    }

    // MARK: - Kelime kelime

    /// Metindeki kelimeleri (sırayla, tekrarsız) ayıklar.
    static func words(in text: String) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .localized]) { word, _, _, _ in
            guard let word else { return }
            let key = word.lowercased()
            if seen.insert(key).inserted { result.append(word) }
        }
        return result
    }

    /// Her kelimeyi sözlük anlamlarıyla birlikte (paralel, en fazla 4 istek) çevirir.
    /// Tek bir kelime başarısız olursa yalnız o kelime boş kalır; liste yine döner.
    func translateWords(_ words: [String], from source: String, to target: String) async -> [WordPair] {
        guard !words.isEmpty else { return [] }
        var results = [WordPair?](repeating: nil, count: words.count)
        await withTaskGroup(of: (Int, WordPair).self) { group in
            var next = 0
            func add() {
                guard next < words.count else { return }
                let index = next, word = words[index]
                next += 1
                group.addTask {
                    // Bir kez yeniden dene (ör. hız sınırı), sonra boş bırak.
                    var response = try? await self.request(word, source: source, target: target, dictionary: true)
                    if response == nil {
                        try? await Task.sleep(nanoseconds: 400_000_000)
                        response = try? await self.request(word, source: source, target: target, dictionary: true)
                    }
                    guard let r = response else { return (index, WordPair(word: word, translation: "")) }
                    return (index, WordPair(word: word,
                                            translation: Self.matchCase(r.translated, to: word),
                                            meanings: r.dictionary.filter { !$0.partOfSpeech.isEmpty }))
                }
            }
            for _ in 0..<min(4, words.count) { add() }
            while let (index, pair) = await group.next() {
                results[index] = pair
                add()
            }
        }
        return results.compactMap { $0 }
    }

    /// Kelime küçük harfliyse (ya da çeviri tamamen büyük harfse) çeviriyi küçült: "Sabah" → "sabah", "BEN" → "ben".
    private static func matchCase(_ translation: String, to word: String) -> String {
        let locale = Locale(identifier: "tr_TR")
        let allCaps = translation.count > 1 && translation == translation.uppercased(with: locale)
        let wordIsLower = word.first.map { $0.isLowercase } ?? false
        return (allCaps || wordIsLower) ? translation.lowercased(with: locale) : translation
    }

    // MARK: - İstek

    private func request(_ text: String, source: String = "auto", target: String, dictionary: Bool = true) async throws -> Translation {
        let endpoint = "https://translate.googleapis.com/translate_a/single"
        var urlRequest: URLRequest

        if text.count > 900 {
            // Uzun metinlerde GET yerine POST kullan (URL sınırını aşmamak için).
            guard var components = URLComponents(string: endpoint) else { throw TranslationError.badURL }
            components.queryItems = [
                URLQueryItem(name: "client", value: "gtx"),
                URLQueryItem(name: "sl", value: source),
                URLQueryItem(name: "tl", value: target),
                URLQueryItem(name: "dt", value: "t"),
                URLQueryItem(name: "dt", value: dictionary ? "bd" : "t"),
                URLQueryItem(name: "hl", value: AppLanguage.current.rawValue),
                URLQueryItem(name: "ie", value: "UTF-8"),
                URLQueryItem(name: "oe", value: "UTF-8")
            ]
            guard let url = components.url else { throw TranslationError.badURL }
            urlRequest = URLRequest(url: url)
            urlRequest.httpMethod = "POST"
            urlRequest.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            urlRequest.httpBody = FormBody.encode(["q": text])
        } else {
            guard var components = URLComponents(string: endpoint) else { throw TranslationError.badURL }
            components.queryItems = [
                URLQueryItem(name: "client", value: "gtx"),
                URLQueryItem(name: "sl", value: source),
                URLQueryItem(name: "tl", value: target),
                URLQueryItem(name: "dt", value: "t"),
                URLQueryItem(name: "dt", value: dictionary ? "bd" : "t"),
                URLQueryItem(name: "hl", value: AppLanguage.current.rawValue),
                URLQueryItem(name: "ie", value: "UTF-8"),
                URLQueryItem(name: "oe", value: "UTF-8"),
                URLQueryItem(name: "q", value: text)
            ]
            guard let url = components.url else { throw TranslationError.badURL }
            urlRequest = URLRequest(url: url)
        }

        urlRequest.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        urlRequest.setValue("https://translate.google.com/", forHTTPHeaderField: "Referer")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw TranslationError.network(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TranslationError.http(http.statusCode)
        }

        return try parse(data, source: text, target: target)
    }

    private func parse(_ data: Data, source: String, target: String) throws -> Translation {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let root = json as? [Any],
              let segments = root.first as? [Any] else {
            throw TranslationError.invalidResponse
        }

        var translated = ""
        for segment in segments {
            if let pair = segment as? [Any], let piece = pair.first as? String {
                translated += piece
            }
        }

        guard !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TranslationError.emptyResult
        }

        let detected = (root.count > 2 ? root[2] as? String : nil) ?? "auto"

        // dt=bd: root[1] = [[tür, [anlamlar], ...], ...]
        var dictionary: [DictionaryEntry] = []
        if root.count > 1, let groups = root[1] as? [Any] {
            for group in groups {
                guard let entry = group as? [Any], entry.count > 1,
                      let pos = entry[0] as? String,
                      let terms = entry[1] as? [String], !terms.isEmpty else { continue }
                dictionary.append(DictionaryEntry(partOfSpeech: pos, terms: Array(terms.prefix(6))))
            }
        }

        return Translation(source: source,
                           translated: translated,
                           detectedLanguage: detected,
                           targetLanguage: target,
                           dictionary: dictionary)
    }

    // MARK: - Yardımcılar

    private func isSameLanguage(_ lhs: String, _ rhs: String) -> Bool {
        let a = lhs.lowercased().split(separator: "-").first.map(String.init) ?? lhs.lowercased()
        let b = rhs.lowercased().split(separator: "-").first.map(String.init) ?? rhs.lowercased()
        return a == b
    }
}

private enum FormBody {
    static func encode(_ parameters: [String: String]) -> Data {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let pairs = parameters.map { key, value -> String in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }
        return Data(pairs.joined(separator: "&").utf8)
    }
}
