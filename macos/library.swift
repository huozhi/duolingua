import SwiftUI
import AVFoundation

@MainActor
final class Library: ObservableObject {
    private let lexicon: Lexicon?
    private let speaker = AVSpeechSynthesizer()
    @Published var matches: [Match] = []
    @Published var selected: Int?
    @Published var problem = false
    @Published var recent = UserDefaults.standard.stringArray(forKey: "recent") ?? []
    @Published var favorites = UserDefaults.standard.stringArray(forKey: "favorites") ?? []
    @Published var voiceMissing = false

    init() {
        lexicon = try? Lexicon(path: Bundle.main.resourceURL!.appendingPathComponent("dictionary.sqlite").path)
        problem = lexicon == nil
    }

    var current: Match? { matches.first { $0.id == selected } }

    func lookup(_ word: String) {
        do {
            matches = try lexicon?.search(word) ?? []
            selected = matches.first?.id
        } catch { problem = true }
    }

    func forms(_ id: Int) -> [[String]] {
        (try? lexicon?.forms(id)) ?? []
    }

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
    var body: some View {
        VStack(alignment: .leading) {
            Text("Dictionary sources").font(.title2.bold())
            ScrollView {
                if let url = Bundle.main.url(forResource: "credits", withExtension: "txt"),
                   let text = try? String(contentsOf: url, encoding: .utf8) {
                    Text(text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }.padding(24)
        #if os(macOS)
        .frame(width: 540, height: 460)
        #endif
    }
}
