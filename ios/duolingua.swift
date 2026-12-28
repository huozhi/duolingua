import SwiftUI

@main
struct DuolinguaPhone: App {
    var body: some Scene {
        WindowGroup {
            PhoneDictionary()

        }
    }
}

private struct PhoneDictionary: View {
    @StateObject private var library = Library()
    @Environment(\.colorScheme) private var scheme
    private var accent: Color {
        scheme == .dark ? Color(red: 0.65, green: 0.78, blue: 0.72)
                        : Color(red: 0.26, green: 0.39, blue: 0.35)
    }
    private struct Page: Equatable {
        let query: String
        let reading: Bool
        let token: String
        let entry: Int?
    }
    @State private var previous: [Page] = []
    @State private var editingQuery = false
    @State private var input = ""
    @State private var token = ""
    @State private var reading = false
    @State private var showingEntry = false
    @State private var showingCredits = false
    @FocusState private var focused: Bool
    private var query: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Word or sentence", text: Binding(get: { input }, set: edit))
                        .focused($focused)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.search)
                        .onSubmit { editingQuery = false; focused = false }
                    Button("Clear", systemImage: "xmark.circle.fill") {
                        navigate("")
                        focused = true
                    }.labelStyle(.iconOnly).foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .opacity(input.isEmpty ? 0 : 1).disabled(input.isEmpty)
                        .accessibilityHidden(input.isEmpty)
                }
                .padding(.leading, 14)
                .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
                Picker("Mode", selection: Binding(get: { reading }, set: switchMode)) {
                    Text("Dictionary").tag(false)
                    Text("Reader").tag(true)
                }.pickerStyle(.segmented).padding(.horizontal).disabled(query.isEmpty)
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .scrollContentBackground(.hidden)
            }
            .background(Color(uiColor: .systemBackground).overlay(Color.brown.opacity(0.035)))
            .navigationTitle("duolingua")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Back", systemImage: "chevron.backward", action: back)
                        .disabled(previous.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sources", systemImage: "info.circle") { showingCredits = true }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showingCredits) { Credits() }
            .sheet(isPresented: $showingEntry) {
                NavigationStack {
                    ScrollView {
                        if let hit = library.current {
                            Definition(hit: hit, library: library) { word in
                                navigate(word)
                            }.id(hit.id).padding()
                        } else {
                            ContentUnavailableView("No entry for “\(token)”", systemImage: "book.closed")
                        }
                    }
                    .navigationTitle(token)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            if library.matches.count > 1 {
                                Menu("Matches") {
                                    ForEach(library.matches) { hit in
                                        Button("\(hit.title) · \(hit.pos)") { library.selected = hit.id }
                                    }
                                }
                            }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showingEntry = false }
                        }
                    }
                    .alert("No installed voice for this language", isPresented: $library.voiceMissing) {}
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .alert("No installed voice for this language", isPresented: $library.voiceMissing) {}
            .task(id: query) {
                do { try await Task.sleep(for: .milliseconds(850)) } catch { return }
                editingQuery = false
                if !reading, library.current?.exact == true { library.remember(query) }
            }
        }.tint(accent)
    }

    private func checkpoint() {
        let page = Page(query: query, reading: reading, token: token, entry: showingEntry ? library.selected : nil)
        if previous.last != page { previous.append(page) }
        if previous.count > 80 { previous.removeFirst() }
        editingQuery = false
    }

    private func back() {
        guard let page = previous.popLast() else { return }
        focused = false
        editingQuery = false
        input = page.query
        reading = page.reading
        token = page.token
        library.lookup(reading ? token : query)
        if let id = page.entry {
            library.selected = id
            showingEntry = true
        }
    }

    private func search(_ value: String) {
        input = value
        token = ""
        library.lookup(query)
        reading = shouldOpenReader(query, hasExactMatch: library.matches.contains(where: \.exact))
    }

    private func edit(_ value: String) {
        if !editingQuery { checkpoint() }
        editingQuery = true
        search(value)
    }

    private func navigate(_ word: String) {
        checkpoint()
        showingEntry = false
        focused = false
        search(word)
    }

    private func switchMode(_ value: Bool) {
        guard value != reading else { return }
        checkpoint()
        token = ""
        reading = value
        library.lookup(query)
    }

    @ViewBuilder private var content: some View {
        if library.problem {
            ContentUnavailableView("Dictionary unavailable", systemImage: "book.closed")
        } else if query.isEmpty {
            List {
                if !library.favorites.isEmpty { Section("Saved") { shortcuts(library.favorites) } }
                if !library.recent.isEmpty {
                    Section("Recent") {
                        shortcuts(library.recent)
                        Button("Clear history") {
                            library.recent = []
                            UserDefaults.standard.removeObject(forKey: "recent")
                        }.foregroundStyle(.secondary)
                    }
                }
                Section("Try") {
                    shortcuts(["gegangen", "电影", "¿Me echas una mano?", "I almost missed the train."])
                }
            }.listStyle(.plain)
        } else if reading {
            ScrollView {
                Reader(text: query, token: Binding(get: { token }, set: { word in
                    library.lookup(word)
                    show(word, id: library.matches.first(where: \.exact)?.id)
                }), library: library).id(query).padding()
            }
        } else if library.matches.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            List(library.matches) { hit in
                Button { show(hit.label, id: hit.id) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hit.label).font(.system(.title3, design: .serif))
                            Text(hit.subtitle).foregroundStyle(.secondary).font(.subheadline)
                        }
                        Spacer()
                        Text(hit.language.uppercased()).font(.caption.monospaced())
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }.padding(.vertical, 4)
                }
            }.listStyle(.plain)
        }
    }

    private func shortcuts(_ words: [String]) -> some View {
        ForEach(words, id: \.self) { word in
            Button(word) { navigate(word) }
        }
    }

    private func show(_ word: String, id: Int?) {
        editingQuery = false
        focused = false
        token = word
        library.selected = id
        if id != nil { library.remember(word) }
        showingEntry = true
    }
}
