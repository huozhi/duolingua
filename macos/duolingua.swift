import SwiftUI

@main
struct Tria: App {
    var body: some Scene {
        Window("Tria", id: "dictionary") {
            Workspace()
                .frame(minWidth: 740, minHeight: 520)
        }
        .defaultSize(width: 940, height: 660)
        .windowToolbarStyle(.unifiedCompact)
    }
}

struct Workspace: View {
    @StateObject private var library = Library()
    @State private var input = ""
    @State private var token = ""
    @State private var reading = false
    private struct Page: Equatable {
        let query: String
        let reading: Bool
        let token: String
        let selected: Int?
    }
    @State private var previous: [Page] = []
    @State private var editingQuery = false
    @Environment(\.colorScheme) private var scheme
    private var accent: Color {
        scheme == .dark ? Color(red: 0.65, green: 0.78, blue: 0.72)
                        : Color(red: 0.26, green: 0.39, blue: 0.35)
    }
    @State private var credits = false
    @FocusState private var focused: Bool
    private var query: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Button(action: back) {
                    Image(systemName: "chevron.backward")
                }.disabled(previous.isEmpty && query.isEmpty).keyboardShortcut("[").help("Back (⌘[)")
                Button { focused = true } label: {
                    Image(systemName: "magnifyingglass")
                }.keyboardShortcut("k")
                TextField("Search a word or paste a sentence", text: Binding(get: { input }, set: edit))
                    .textFieldStyle(.plain).font(.title3).lineLimit(1).frame(maxWidth: .infinity).focused($focused)
                    .onSubmit { if let hit = library.current { library.remember(hit.label) } }
                    .onKeyPress(.downArrow) { move(1) }
                    .onKeyPress(.upArrow) { move(-1) }
                Group {
                    Button { navigate(""); focused = true } label: { Image(systemName: "xmark.circle.fill") }
                    Picker("Mode", selection: Binding(get: { reading }, set: switchMode)) {
                        Text("Dictionary").tag(false)
                        Text("Reader").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 180)
                }.disabled(query.isEmpty).opacity(query.isEmpty ? 0 : 1)
                    .accessibilityHidden(query.isEmpty)
            }.buttonStyle(.plain).frame(height: 32).padding(.horizontal, 18).padding(.vertical, 14)
            Divider()
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    sidebar
                    Button { credits = true } label: {
                        Label("Dictionary sources", systemImage: "info.circle")
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(.secondary).padding(16)
                }.frame(width: 212).background(accent.opacity(0.055))
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if reading && !query.isEmpty {
                            Reader(text: query, token: Binding(get: { token }, set: selectToken), library: library)
                                .id(query)
                            if !token.isEmpty { Divider() }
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
        }
        .background(Color(nsColor: .textBackgroundColor).overlay(Color.brown.opacity(0.035)))
        .tint(accent)
        .onAppear {
            focused = true
            let args = CommandLine.arguments
            if input.isEmpty, let index = args.firstIndex(of: "--query"), index + 1 < args.count {
                navigate(args[index + 1])
            }
        }
        .onChange(of: library.selected) { _, _ in
            if !focused, let hit = library.current { library.remember(hit.label) }
        }
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(850))
            guard !Task.isCancelled else { return }
            editingQuery = false
            if !reading, library.current?.exact == true { library.remember(query) }
        }
        .sheet(isPresented: $credits) { Credits() }
        .alert("No installed voice for this language", isPresented: $library.voiceMissing) {}
    }

    private func move(_ step: Int) -> KeyPress.Result {
        if library.selected == nil, step > 0, let first = library.matches.first {
            selectMatch(first.id)
            return .handled
        }
        guard let index = library.matches.firstIndex(where: { $0.id == library.selected }) else { return .ignored }
        let next = index + step
        if library.matches.indices.contains(next) { selectMatch(library.matches[next].id) }
        return .handled
    }

    private func checkpoint() {
        let page = Page(query: query, reading: reading, token: token, selected: library.selected)
        if previous.last != page { previous.append(page) }
        if previous.count > 80 { previous.removeFirst() }
        editingQuery = false
    }

    private func back() {
        let page = previous.popLast() ?? Page(query: "", reading: false, token: "", selected: nil)
        editingQuery = false
        input = page.query
        reading = page.reading
        token = page.token
        library.lookup(reading && !token.isEmpty ? token : query)
        if reading && token.isEmpty { library.selected = nil }
        if let id = page.selected, library.matches.contains(where: { $0.id == id }) {
            library.selected = id
        }
        focused = true
    }

    private func edit(_ value: String) {
        if !editingQuery { checkpoint() }
        editingQuery = true
        search(value)
    }

    private func search(_ value: String) {
        input = value
        token = ""
        library.lookup(query)
        reading = shouldOpenReader(query, hasExactMatch: library.matches.contains(where: \.exact))
        if reading { library.selected = nil }
    }

    private func switchMode(_ enabled: Bool) {
        guard reading != enabled else { return }
        checkpoint()
        reading = enabled
        token = ""
        library.lookup(query)
        if enabled { library.selected = nil }
    }

    private func selectToken(_ word: String) {
        guard token != word else { return }
        checkpoint()
        token = word
        library.lookup(word)
        library.remember(word)
    }

    private func navigate(_ word: String) {
        guard word != query else { return }
        checkpoint()
        search(word)
        if !reading && !word.contains(where: \.isWhitespace) { library.remember(word) }
    }

    private func selectMatch(_ id: Int?) {
        guard let id, id != library.selected, library.matches.contains(where: { $0.id == id }) else { return }
        checkpoint()
        if token.isEmpty { reading = false }
        library.selected = id
    }

    private var sidebar: some View {
        ScrollViewReader { proxy in
            List(selection: Binding(get: { library.selected }, set: selectMatch)) {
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
            Text("Tria").font(.system(size: 36, weight: .medium, design: .serif))
            Text("Deutsch  ·  English  ·  Español  ·  中文").foregroundStyle(.secondary)
            Divider().padding(.vertical, 8)
            ForEach(["gegangen", "电影", "¿Me echas una mano?", "I almost missed the train."], id: \.self) { text in
                Button { navigate(text) } label: {
                    HStack {
                        Text(text).font(.title3)
                        Spacer()
                        Image(systemName: "arrow.up.left").foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Label("Offline", systemImage: "internaldrive").font(.caption).foregroundStyle(.secondary).padding(.top)
        }.frame(maxWidth: 400).padding(.top, 40)
    }
}
