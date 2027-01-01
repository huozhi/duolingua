import SwiftUI

@main
struct TriaPhone: App {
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
    private struct Page: Equatable, Sendable {
        let query: String
        let reading: Bool
        let token: String
        let entry: Int?
    }
    @State private var previous: [Page] = []
    @State private var editingQuery = false
    @State private var input = ""
    @State private var lookupTask: Task<Void, Never>?
    @State private var displayed = ""
    @State private var prepared: ReaderInput?
    @AppStorage("preferLocalModel") private var preferModel = true
    @Environment(\.scenePhase) private var phase
    @State private var token = ""
    @State private var reading = false
    @State private var showingEntry = false
    @State private var showingCredits = false
    @FocusState private var focused: Bool
    private var query: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back", systemImage: "chevron.backward", action: back)
                    .disabled(previous.isEmpty)
                    .frame(width: 44, height: 44)
                Spacer()
                Button("Sources", systemImage: "info.circle") { showingCredits = true }
                    .frame(width: 44, height: 44)
            }.labelStyle(.iconOnly).padding(.horizontal, 8)
                .overlay { Text("Tria").font(.headline).accessibilityAddTraits(.isHeader) }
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
                content.allowsHitTesting(displayed == query).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .scrollContentBackground(.hidden)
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
            .task(priority: .utility) {
                await library.warmUp()
                _ = await ReaderInput.prepare("你好")
                _ = await ReaderInput.prepare("Good morning")
            }
            #if HY_MT
            .task(id: phase == .active && preferModel, priority: .utility) {
                guard phase == .active, preferModel else { return }
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                await TranslationEngine.shared.warmUp()
            }
            #endif
            .task(id: query) {
                do { try await Task.sleep(for: .milliseconds(850)) } catch { return }
                editingQuery = false
                if displayed == query, !reading, library.current?.exact == true { library.remember(query) }
            }
        }.tint(accent)
        .background(Color(uiColor: .systemBackground).overlay(Color.brown.opacity(0.035)))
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
        fetch(query, restoring: page)
    }

    private func search(_ value: String) {
        input = value
        fetch(query)
    }

    // Keep the last complete page until its replacement is ready. A canceled
    // request must never replace a newer query or open an old definition.
    private func fetch(_ text: String, restoring page: Page? = nil, mode: Bool? = nil) {
        lookupTask?.cancel()
        if text.isEmpty {
            displayed = ""
            token = ""
            reading = false
            prepared = nil
            library.matches = []
            library.selected = nil
            return
        }
        let index = library.index
        let publish: @MainActor @Sendable ([Match], ReaderInput?) -> Void = { hits, analysis in
            guard !Task.isCancelled else { return }
            library.matches = hits
            library.selected = page?.entry ?? hits.first?.id
            prepared = analysis
            displayed = text
            token = page?.token ?? ""
            reading = analysis != nil
            showingEntry = page?.entry != nil
        }
        let failure: @MainActor @Sendable () -> Void = {
            if !Task.isCancelled { library.problem = true }
        }
        lookupTask = Task.detached(priority: .userInitiated) {
            do {
                let key = page.flatMap { $0.reading && $0.entry != nil ? $0.token : nil } ?? text
                let hits = try await index.search(key)
                try Task.checkCancellation()
                let reader = page?.reading ?? mode ?? shouldOpenReader(text, hasExactMatch: hits.contains(where: \.exact))
                let analysis = reader ? await ReaderInput.prepare(text) : nil
                await publish(hits, analysis)
            } catch is CancellationError {
                return
            } catch {
                await failure()
            }
        }
    }

    private func openToken(_ word: String) {
        lookupTask?.cancel()
        lookupTask = Task {
            do {
                let hits = try await library.index.search(word)
                guard !Task.isCancelled else { return }
                library.matches = hits
                show(word, id: hits.first(where: \.exact)?.id)
            } catch {
                if !Task.isCancelled { library.problem = true }
            }
        }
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
        fetch(query, mode: value)
    }

    @ViewBuilder private var content: some View {
        if library.problem {
            ContentUnavailableView("Dictionary unavailable", systemImage: "book.closed")
        } else if displayed.isEmpty {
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
        } else if reading, let prepared {
            ScrollView {
                if token.isEmpty && !library.matches.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(library.matches) { hit in
                                Button(hit.label) { navigate(hit.label) }
                            }
                        }.padding(.horizontal)
                    }
                }
                Reader(text: displayed, token: Binding(get: { token }, set: openToken),
                       library: library, prepared: prepared).id(displayed).padding()
            }
        } else if library.matches.isEmpty {
            ContentUnavailableView.search(text: displayed)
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
