import SwiftUI

struct Definition: View {
    let hit: Match
    @ObservedObject var library: Library
    let navigate: (String) -> Void
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            if hit.language != "de" {
                Text("German entry for “\(hit.label)”")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Text(hit.title).font(.system(size: 34, weight: .semibold, design: .serif)).textSelection(.enabled)
                Button { library.speak(hit.lemma, "de") } label: { Image(systemName: "speaker.wave.2") }
                Spacer()
                Button { library.toggle(hit.lemma) } label: {
                    Image(systemName: library.favorites.contains(hit.lemma) ? "star.fill" : "star")
                }.help("Save German entry")
            }.font(.title2).buttonStyle(.borderless)
            Text([hit.pos, hit.gender].filter { !$0.isEmpty }.joined(separator: " · "))
                .foregroundStyle(.secondary)
            if hit.language == "de", hit.label != hit.lemma {
                Text(hit.label).bold()
                if !hit.readings.isEmpty { Text(hit.readings).foregroundStyle(.secondary) }
            }
            Divider()
            glosses(.en, hit.english)
            glosses(.es, hit.spanish)
            glosses(.zh, hit.chinese)
            if hit.english + hit.spanish + hit.chinese == "" {
                Text("No glosses for this entry.").foregroundStyle(.secondary)
            }
            Divider()
            DisclosureGroup("German forms", isExpanded: $expanded) {
                if expanded {
                    let forms = library.forms(hit.id)
                    if forms.isEmpty { Text("No forms listed.") }
                    ForEach(forms.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline) {
                            Button(forms[i][0]) { navigate(forms[i][0]) }.buttonStyle(.borderless)
                                .frame(width: 140, alignment: .leading)
                            Text(forms[i][1]).foregroundStyle(.secondary)
                            Spacer()
                        }.padding(.vertical, 4)
                    }
                }
            }
        }
    }

    @ViewBuilder private func glosses(_ language: Language, _ field: String) -> some View {
        if !field.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text(language.name).font(.callout.weight(.medium)).foregroundStyle(.secondary).frame(width: 72, alignment: .leading)
                VStack(alignment: .leading, spacing: 8) {
                    let items = field.split(separator: ";")
                    ForEach(items.indices, id: \.self) { i in
                        let parts = items[i].components(separatedBy: "|")
                        HStack {
                            Button(parts[0]) { navigate(parts[0]) }.font(.title3).buttonStyle(.plain)
                            if parts.count > 1 { Text(parts[1]).foregroundStyle(.secondary) }
                            Spacer()
                            Button { library.speak(parts[0], language.rawValue) } label: {
                                Image(systemName: "speaker.wave.2")
                            }.buttonStyle(.borderless)
                        }.contextMenu {
                            Button("Copy") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(parts[0], forType: .string)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct Reader: View {
    let text: String
    @Binding var token: String
    let library: Library
    @State private var override: Language?
    private var detected: Language { Language.detect(text) }
    @AppStorage("preferLocalModel") private var preferModel = true
    @State private var retry = 0
    @State private var results = [Language: TranslationResult]()
    private var source: Language { override ?? detected }

    private var languages: some View {
        Picker("From", selection: $override) {
            Text("Auto · " + detected.name).tag(nil as Language?)
            ForEach(Language.allCases) { Text($0.name).tag(Optional($0)) }
        }
    }

    private var loading: Bool { results.count < Language.allCases.count - 1 }

    @ViewBuilder private var controls: some View {
        HStack {
            languages.pickerStyle(.menu)
            Button { library.speak(text, source.rawValue) } label: { Image(systemName: "speaker.wave.2") }
            Spacer()
            ProgressView().controlSize(.small).opacity(loading ? 1 : 0).accessibilityHidden(!loading)
            Button { retry += 1 } label: { Label("Retry", systemImage: "arrow.clockwise").labelStyle(.iconOnly) }
                .help("Retry")
            Menu {
                Toggle("Prefer local AI", isOn: $preferModel)
            } label: { Image(systemName: "ellipsis.circle") }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Translation settings")
        }.buttonStyle(.borderless)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            controls
            if preferModel && !LocalTranslator.available {
                Text("Local model unavailable. Using installed language packs.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(text).font(.system(size: 25, weight: .medium, design: .serif)).textSelection(.enabled)
            let tokens = words(text, source: source)
            if tokens.count != 1 || tokens.first != text {
                Wrap {
                    ForEach(tokens.indices, id: \.self) { index in
                        Button(tokens[index]) { token = tokens[index] }
                            .tint(token == tokens[index] ? Color.accentColor : .secondary)
                            .buttonStyle(.bordered)
                    }
                }
            }
            Divider()
            let targets = Language.allCases.filter { $0 != source }
            let missing = targets.filter { results[$0] == .missing }
            ForEach(targets.filter { results[$0] != nil }) { target in
                HStack(alignment: .firstTextBaseline) {
                    Text(target.name).font(.callout.weight(.medium)).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
                    switch results[target] {
                    case .generated(let value):
                        Text(value).font(.title3).textSelection(.enabled)
                    case .translated(let value): Text(value).font(.title3).textSelection(.enabled)
                    case .unsupported: Text("This language pair is unavailable.")
                    case .failed: Text("Offline translation failed.")
                    case .missing: Text("Language pack needed").foregroundStyle(.secondary)
                    case nil: Text("Translating…").font(.title3).foregroundStyle(.secondary)
                    }
                }
            }
            let generated = targets.filter { if case .generated = results[$0] { return true }; return false }
            if results.count == targets.count && !generated.isEmpty {
                let names = generated.count == targets.count ? "" : " · " + generated.map(\.name).joined(separator: ", ")
                Text("Offline · " + LocalTranslator.label + names).font(.caption).foregroundStyle(.secondary)
            }
            if results.count == targets.count && !missing.isEmpty {
                let names = ([source] + missing).map(\.name).joined(separator: ", ")
                Label("Offline translation needs installed languages. Check \(names) in your translation settings.",
                      systemImage: "info.circle").foregroundStyle(.secondary)
            }
        }
        .task(id: source.rawValue + String(retry) + String(preferModel)) {
            results = [:]
            let key = WordCache.Key(text: text, source: source)
            if preferModel, retry == 0, let saved = library.wordCache[key] {
                results = saved
                return
            }
            // Avoid generating a translation for every partial word while typing.
            let delay = text.allSatisfy(\.isLetter) && source != .zh ? 320 : 100
            do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            defer {
                if preferModel && !Task.isCancelled { library.wordCache.save(results, for: key) }
            }
            let from = source, input = text, useModel = preferModel
            await withTaskGroup(of: (Language, TranslationResult).self) { group in
                for target in Language.allCases where target != from {
                    group.addTask { (target, await translate(input, from: from, to: target, preferModel: useModel)) }
                }
                var completed = [Language: TranslationResult]()
                for await (language, result) in group { completed[language] = result }
                if !Task.isCancelled { results = completed }
            }
        }
    }
}

private struct Wrap: Layout {
    func layout(width: CGFloat, views: Subviews) -> ([CGPoint], CGFloat) {
        var points = [CGPoint]()
        var x = 0.0, y = 0.0, height = 0.0
        for view in views {
            let size = view.sizeThatFits(.init(width: width, height: nil))
            if x > 0 && x + size.width > width { y += height + 6; x = 0; height = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + 6
            height = max(height, size.height)
        }
        return (points, y + height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 420
        return CGSize(width: width, height: layout(width: width, views: subviews).1)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, point) in zip(subviews, layout(width: bounds.width, views: subviews).0) {
            view.place(at: .init(x: bounds.minX + point.x, y: bounds.minY + point.y),
                       proposal: .init(width: bounds.width, height: nil))
        }
    }
}
