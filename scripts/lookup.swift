import Foundation

@main
struct Lookup {
    static func main() throws {
        let dictionary = try Lexicon(path: ".desktop-build/dictionary.sqlite")
        for word in CommandLine.arguments.dropFirst() {
            print(word)
            let hits = try dictionary.search(word).filter(\.exact)
            if hits.isEmpty { print("  No exact match.") }
            for hit in hits {
                print("  \(hit.title) (\(hit.pos))")
                if !hit.readings.isEmpty {
                    print("    " + hit.readings.replacingOccurrences(of: "\n", with: "\n    "))
                }
                for (language, gloss) in [("en", hit.english), ("es", hit.spanish), ("zh", hit.chinese)] where !gloss.isEmpty {
                    let text = gloss.replacingOccurrences(of: ";", with: ", ").replacingOccurrences(of: "|", with: " ")
                    print("    \(language)  \(text)")
                }
            }
        }
    }
}
