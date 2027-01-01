import Foundation

@main
struct DesktopTests {
    static func main() async throws {
        let sentence = await ReaderInput.prepare("你在干啥")
        precondition(sentence.source == .zh && sentence.tokens.joined() == "你在干啥")
        let manual = await ReaderInput.prepare("I like films.", source: .en)
        precondition(manual.source == .en && manual.tokens == ["I", "like", "films"])
        precondition(LocalTranslator.checked("你说什么？", original: "What?") != nil)
        let original = "We leave at 8."
        precondition(LocalTranslator.checked("21 Uhr", original: "12 o’clock") == nil)
        precondition(LocalTranslator.checked("  我们8点出发。\n", original: original) == "我们8点出发。")
        for invalid in [" ", original, "我们9点出发。", "我们出发。", "我们88点出发。"] {
            precondition(LocalTranslator.checked(invalid, original: original) == nil)
        }
        let db = try Lexicon(path: CommandLine.arguments[1])
        for (text, lemma) in [("gehen","gehen"), ("ging","gehen"), ("gegangen","gehen"),
                              ("schönen","schön"), ("beautiful","schön"), ("casa","Haus"),
                              ("电影","Film"), ("dianying","Film"), ("房子","Haus")] {
            let hits = try db.search(text)
            precondition(hits.contains { $0.exact && $0.lemma == lemma }, "Missing \(lemma) for \(text)")
        }
        for text in ["你在哪", "你在干啥", "你在哪里", "在吗"] {
            let exact = try db.search(text).contains(where: \.exact)
            precondition(shouldOpenReader(text, hasExactMatch: exact) == !exact)
            if text == "你在哪" || text == "你在干啥" { precondition(!exact) }
        }
        precondition(!shouldOpenReader("电影", hasExactMatch: true))
        for word in ["whatever", "Whatever", "irgendjemand", "desafortunadamente", "人工智能"] {
            precondition(shouldOpenReader(word, hasExactMatch: false))
        }
        for word in ["", "123", "?!", " "] {
            precondition(!shouldOpenReader(word, hasExactMatch: false))
        }
        let whatever = try db.search("whatever")
        precondition(whatever.contains(where: \.exact) || shouldOpenReader("whatever", hasExactMatch: false))
        var cache = WordCache()
        let key = WordCache.Key(text: "whatever", source: .en)
        var output: [Language: TranslationResult] = [.es: .generated("Lo que sea"), .zh: .generated("无论什么"), .de: .failed]
        cache.save(output, for: key)
        precondition(cache[key] == nil)
        output[.de] = .generated("Was auch immer")
        cache.save(output, for: key)
        precondition(cache[key] == output && cache[.init(text: "whatever", source: .de)] == nil)
        precondition(shouldOpenReader("Where are you", hasExactMatch: false))
        let verb = try db.search("gehen").first!
        precondition(verb.lemma == "gehen")
        let forms = try db.forms(verb.id)
        precondition(forms.contains { $0[0] == "ging" && $0[1].contains("Präteritum") })
        let prefix = try db.search("geh")
        precondition(prefix.contains { !$0.exact && $0.label.hasPrefix("geh") })
        let missing = try db.search("zzzzzzzzzzzz")
        precondition(missing.isEmpty)
        precondition(Language.detect("我看了电影") == .zh)
        precondition(words("Ich bin gegangen.", source: .de) == ["Ich", "bin", "gegangen"])
        precondition(words("我喜欢电影", source: .zh).contains("电影"))
        var samples = [Double]()
        for _ in 0..<100 {
            for word in ["g","geh","ging","Film","casa","漂亮","beautiful","dianying","schön","Nein"] {
                let start = DispatchTime.now()
                _ = try db.search(word)
                samples.append(Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6)
            }
        }
        samples.sort()
        print(String(format: "1000 warm searches, median %.3f ms, p95 %.3f ms", samples[500], samples[950]))
    }
}
