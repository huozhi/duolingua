import SwiftUI

@main
struct DuolinguaPhone: App {
    var body: some Scene {
        WindowGroup {
            PhoneDictionary()
                .tint(.primary)
        }
    }
}

private struct PhoneDictionary: View {
    @StateObject private var library = Library()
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
                    TextField("Word or sentence", text: $input, axis: .vertical)
                        .focused($focused)
                        .lineLimit(1...4)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    if !input.isEmpty {
                        Button("Clear", systemImage: "xmark.circle.fill") {
                            input = ""
                            focused = true
                        }.labelStyle(.iconOnly).foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
                if !query.isEmpty {
                    Picker("Mode", selection: $reading) {
                        Text("Dictionary").tag(false)
                        Text("Reader").tag(true)
                    }.pickerStyle(.segmented).padding(.horizontal)
                }
                content
            }
            .navigationTitle("duolingua")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Sources", systemImage: "info.circle") { showingCredits = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if focused { Button("Done") { focused = false } }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showingCredits) { Credits() }
            .sheet(isPresented: $showingEntry) {
                NavigationStack {
                    ScrollView {
                        if let hit = library.current {
                            Definition(hit: hit, library: library) { word in
                                showingEntry = false
                                input = word
                                reading = false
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
            .onChange(of: query) { _, value in
                token = ""
                library.lookup(value)
                reading = !library.matches.contains(where: \.exact) &&
                    (value.contains(where: \.isWhitespace) ||
                     value.count > 4 && value.range(of: #"\p{Han}"#, options: .regularExpression) != nil ||
                     value.last.map { ".!?。！？".contains($0) } == true)
            }
            .onChange(of: reading) { _, enabled in
                if !enabled { library.lookup(query) }
            }
        }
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
                Section("Explore") {
                    shortcuts(["gegangen", "电影", "casa", "beautiful", "Wir haben die Berge gesehen."])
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
            Button(word) { input = word; focused = false }
        }
    }

    private func show(_ word: String, id: Int?) {
        focused = false
        token = word
        library.selected = id
        if id != nil { library.remember(word) }
        showingEntry = true
    }
}
