import Foundation

// Translator'ı ağ üzerinden dener: swift test_translate.swift
let text = CommandLine.arguments.dropFirst().joined(separator: " ")
let input = text.isEmpty ? "Hello world, how are you today?" : text

let translator = Translator()
let semaphore = DispatchSemaphore(value: 0)

Task {
    do {
        let result = try await translator.translate(input, to: "tr")
        print("Kaynak:     \(result.source)")
        print("Algılanan:  \(result.detectedLanguage)")
        print("Hedef:      \(result.targetLanguage)")
        print("Çeviri:     \(result.translated)")
        for entry in result.dictionary {
            print("Sözlük:     \(entry.partOfSpeech): \(entry.terms.joined(separator: ", "))")
        }
        let words = Translator.words(in: input)
        if words.count > 1 {
            let pairs = await translator.translateWords(words, from: result.detectedLanguage, to: result.targetLanguage)
            for pair in pairs {
                print("Kelime:     \(pair.word) → \(pair.translation)")
                for m in pair.meanings.prefix(3) { print("              \(m.partOfSpeech): \(m.terms.prefix(5).joined(separator: ", "))") }
            }
        }
    } catch {
        print("HATA: \(error.localizedDescription)")
    }
    semaphore.signal()
}

semaphore.wait()
