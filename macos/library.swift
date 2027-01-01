import SwiftUI
import AVFoundation

#if os(iOS)
// SQLite connection and statements stay on one executor, including the first open.
actor PhoneIndex {
    private var db: Lexicon?

    private func database() throws -> Lexicon {
        if let db { return db }
        let path = Bundle.main.resourceURL!.appendingPathComponent("dictionary.sqlite").path
        let opened = try Lexicon(path: path)
        db = opened
        return opened
    }

    func search(_ text: String) throws -> [Match] {
        try Task.checkCancellation()
        return try database().search(text)
    }

    func forms(_ id: Int) throws -> [[String]] {
        try database().forms(id)
    }
}
#endif

@MainActor
final class Library: ObservableObject {
    #if os(iOS)
    let index = PhoneIndex()
    #else
    private let lexicon: Lexicon?
    #endif
    var wordCache = WordCache()
    private lazy var speaker = AVSpeechSynthesizer()
    @Published var matches: [Match] = []
    @Published var selected: Int?
    @Published var problem = false
    @Published var recent = UserDefaults.standard.stringArray(forKey: "recent") ?? []
    @Published var favorites = UserDefaults.standard.stringArray(forKey: "favorites") ?? []
    @Published var voiceMissing = false

    var current: Match? { matches.first { $0.id == selected } }

    #if os(iOS)
    func warmUp() async {
        do {
            for word in ["a", "的", "gehen"] {
                _ = try await index.search(word)
            }
        } catch is CancellationError {
            return
        } catch {
            problem = true
        }
    }
    #else
    init() {
        lexicon = try? Lexicon(path: Bundle.main.resourceURL!.appendingPathComponent("dictionary.sqlite").path)
        problem = lexicon == nil
    }

    func lookup(_ word: String) {
        do {
            matches = try lexicon?.search(word) ?? []
            selected = matches.first?.id
        } catch { problem = true }
    }

    func forms(_ id: Int) -> [[String]] {
        (try? lexicon?.forms(id)) ?? []
    }

    #endif

    func remember(_ word: String) {
        guard !word.isEmpty, word.count <= 64 else { return }
        recent = Array(([word] + recent.filter { $0 != word }).prefix(30))
        UserDefaults.standard.set(recent, forKey: "recent")
    }

    func toggle(_ word: String) {
        if favorites.contains(word) { favorites.removeAll { $0 == word } }
        else { favorites.insert(word, at: 0) }
        UserDefaults.standard.set(favorites, forKey: "favorites")
    }

    func speak(_ word: String, _ language: String) {
        speaker.stopSpeaking(at: .immediate)
        let code = ["de":"de-DE", "zh":"zh-CN", "es":"es-ES", "en":"en-US"][language]
        guard let voice = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.language == code }) else {
            voiceMissing = true
            return
        }
        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = voice
        speaker.speak(utterance)
    }
}

struct Credits: View {
    @Environment(\.dismiss) private var dismiss
    private static let sections: [String] = {
        guard let url = Bundle.main.url(forResource: "credits", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n\n")
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Dictionary sources").font(.title2.weight(.semibold))
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Self.sections.dropFirst(), id: \.self) { section in
                        let fields = section.components(separatedBy: "\n")
                        if fields.count == 6, let data = URL(string: fields[3]), let license = URL(string: fields[5]) {
                            DisclosureGroup {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(fields[1]).textSelection(.enabled)
                                    Text(fields[2]).foregroundStyle(.secondary)
                                    HStack {
                                        Link("Source data ↗", destination: data)
                                        Link(fields[4] + " ↗", destination: license)
                                    }
                                }.font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                            } label: {
                                let name = fields[0].components(separatedBy: " — ").first ?? fields[0]
                                Text(name.components(separatedBy: ", ").first ?? name).font(.headline)
                            }
                        } else {
                            Text(section).textSelection(.enabled)
                        }
                        Divider()
                    }
                    Text(Self.sections.first ?? "Source information unavailable.")
                        .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(24)
        #if os(macOS)
        .frame(width: 440, height: 360)
        #endif
    }
}
