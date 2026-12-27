import Foundation
import NaturalLanguage
import Translation

enum Language: String, CaseIterable, Identifiable {
    case de, en, es, zh
    var id: String { rawValue }
    var name: String {
        switch self {
        case .de: "Deutsch"
        case .en: "English"
        case .es: "Español"
        case .zh: "中文"
        }
    }
    var locale: Locale.Language { .init(identifier: self == .zh ? "zh-Hans" : rawValue) }

    static func detect(_ text: String) -> Self {
        if text.range(of: #"\p{Han}"#, options: .regularExpression) != nil { return .zh }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.german, .english, .spanish]
        recognizer.processString(text)
        return Language(rawValue: recognizer.dominantLanguage?.rawValue ?? "") ?? .de
    }
}

func words(_ text: String, source: Language) -> [String] {
    let tokenizer = NLTokenizer(unit: .word)
    tokenizer.string = text
    tokenizer.setLanguage(source == .zh ? .simplifiedChinese : NLLanguage(rawValue: source.rawValue))
    return tokenizer.tokens(for: text.startIndex..<text.endIndex).map { String(text[$0]) }
}

enum TranslationResult: Equatable {
    case translated(String), missing, unsupported, failed
}

func translate(_ text: String, from source: Language, to target: Language) async -> TranslationResult {
    let from = source.locale, to = target.locale
    let status = await LanguageAvailability().status(from: from, to: to)
    guard status == .installed else { return status == .supported ? .missing : .unsupported }
    guard !Task.isCancelled else { return .failed }
    let session = TranslationSession(installedSource: from, target: to)
    do {
        return .translated(try await session.translate(text).targetText)
    } catch {
        return .failed
    }
}
