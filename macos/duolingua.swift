import SwiftUI
import AVFoundation

@main
struct Duolingua: App {
    var body: some Scene {
        Window("duolingua", id: "dictionary") {
            Workspace()
                .frame(minWidth: 740, minHeight: 520)
        }
        .defaultSize(width: 940, height: 660)
        .windowToolbarStyle(.unifiedCompact)
    }
}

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

struct Workspace: View {
    @StateObject private var library = Library()
    @State private var input = ""
    @State private var token = ""
    @State private var reading = false
    @State private var previous: [String] = []
    @State private var credits = false
    @FocusState private var focused: Bool
    private var query: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Button { if let last = previous.popLast() { input = last } } label: {
                    Image(systemName: "chevron.backward")
                }.disabled(previous.isEmpty).keyboardShortcut("[")
                Button { focused = true } label: {
                    Image(systemName: "magnifyingglass")
                }.keyboardShortcut("k")
                TextField("Search a word or paste a sentence", text: $input, axis: .vertical)
                    .textFieldStyle(.plain).font(.title3).lineLimit(1...4).focused($focused)
                    .onSubmit { if let hit = library.current { library.remember(hit.label) } }
                    .onKeyPress(.downArrow) { move(1) }
                    .onKeyPress(.upArrow) { move(-1) }
                if !query.isEmpty {
                    Button { input = ""; focused = true } label: { Image(systemName: "xmark.circle.fill") }
                    Picker("Mode", selection: $reading) {
                        Text("Dictionary").tag(false)
                        Text("Reader").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 180)
                }
            }.buttonStyle(.plain).padding(18)
            Divider()
            HStack(spacing: 0) {
                sidebar.frame(width: 246).background(.quaternary.opacity(0.35))
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if reading && !query.isEmpty {
                            Reader(text: query, token: $token, library: library)
                                .id(query)
                            Divider()
                        }
                        if library.problem {
                            Text("The bundled dictionary could not be opened.")
                        } else if let hit = library.current {
                            Definition(hit: hit, library: library, navigate: navigate).id(hit.id)
                        } else if query.isEmpty {
                            welcome
                        } else if !reading || !token.isEmpty {
                            ContentUnavailableView("No dictionary match", systemImage: "book.closed",
                                description: Text("Try a shorter spelling or switch to Reader."))
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(30)
                }
            }
            Divider()
            HStack {
                Label("Offline", systemImage: "internaldrive").foregroundStyle(.teal)
                Spacer()
                Text("Deutsch   /   English   /   Español   /   中文")
                Spacer()
                Button("Dictionary sources") { credits = true }.buttonStyle(.plain)
            }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 18).padding(.vertical, 9)
        }
        .onAppear { focused = true }
        .onChange(of: query) { _, value in
            token = ""
            library.lookup(value)
            reading = !library.matches.contains(where: \.exact) &&
                (value.contains(where: \.isWhitespace) || value.count > 4 && value.range(of: #"\p{Han}"#, options: .regularExpression) != nil ||
                 value.last.map { ".!?。！？".contains($0) } == true)
            if reading { library.lookup("") }
        }
        .onChange(of: reading) { _, enabled in
            token = ""
            library.lookup(enabled ? "" : query)
        }
        .onChange(of: token) { _, word in
            if !word.isEmpty { library.lookup(word); library.remember(word) }
        }
        .onChange(of: library.selected) { _, _ in
            if !focused, let hit = library.current { library.remember(hit.label) }
        }
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(850))
            if !Task.isCancelled, !reading, library.current?.exact == true { library.remember(query) }
        }
        .sheet(isPresented: $credits) { Credits() }
        .alert("No installed voice for this language", isPresented: $library.voiceMissing) {}
    }

    private func move(_ step: Int) -> KeyPress.Result {
        guard let index = library.matches.firstIndex(where: { $0.id == library.selected }) else { return .ignored }
        let next = index + step
        if library.matches.indices.contains(next) { library.selected = library.matches[next].id }
        return .handled
    }

    private func navigate(_ word: String) {
        guard word != query else { return }
        if !query.isEmpty { previous.append(query) }
        input = word
        if !reading && !word.contains(where: \.isWhitespace) { library.remember(word) }
    }

    private var sidebar: some View {
        ScrollViewReader { proxy in
            List(selection: $library.selected) {
                if !library.matches.isEmpty {
                    Section("Matches") {
                        ForEach(library.matches) { hit in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(hit.label).font(.headline)
                                    Spacer()
                                    Text(hit.language.uppercased()).font(.caption2.monospaced())
                                }
                                Text(hit.subtitle).font(.callout).foregroundStyle(.secondary)
                            }.lineLimit(1).padding(.vertical, 3).tag(hit.id)
                        }
                    }
                } else {
                    if !library.favorites.isEmpty {
                        Section("Saved") { shortcuts(library.favorites) }
                    }
                    Section("Recent") {
                        shortcuts(library.recent)
                        if !library.recent.isEmpty {
                            Button("Clear history") {
                                library.recent = []
                                UserDefaults.standard.removeObject(forKey: "recent")
                            }.foregroundStyle(.secondary)
                        }
                    }
                    Section("Explore") { shortcuts(["gehen", "schön", "房子", "película", "beautiful"]) }
                }
            }.listStyle(.sidebar).scrollContentBackground(.hidden)
            .onChange(of: library.selected) { _, id in if let id { proxy.scrollTo(id) } }
        }
    }

    private func shortcuts(_ items: [String]) -> some View {
        ForEach(items, id: \.self) { item in
            Button { navigate(item) } label: {
                Text(item).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).padding(.vertical, 4)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "character.book.closed").font(.system(size: 36)).foregroundStyle(.teal)
            Text("Look up a word").font(.largeTitle.bold())
            Text("Search German entries by spelling, inflected form, translation or pinyin.")
                .foregroundStyle(.secondary)
            ForEach(["gegangen", "电影", "casa", "Ich habe gestern einen schönen Film gesehen."], id: \.self) { text in
                Button { navigate(text) } label: {
                    Label(text, systemImage: "arrow.up.left").font(.title3)
                }.buttonStyle(.link)
            }
        }.padding(.top, 40)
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
        }.padding(24).frame(width: 540, height: 460)
    }
}
