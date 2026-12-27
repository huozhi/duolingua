import Foundation
import SQLite3

struct Match: Identifiable {
    let id: Int
    let lemma, pos, gender, english, spanish, chinese, language, label, readings: String
    let exact: Bool
    var title: String {
        let article = ["masculine": "der ", "feminine": "die ", "neuter": "das "]
        return (article[gender] ?? "") + lemma
    }
    var subtitle: String {
        if language != "de" { return title }
        if label != lemma { return lemma }
        return english.split(separator: ";").first.map(String.init) ?? pos
    }
}

final class Lexicon {
    private var db: OpaquePointer?
    init(path: String) throws {
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(db)
            throw CocoaError(.fileReadUnknown)
        }
    }
    deinit { sqlite3_close(db) }

    private func rows(_ sql: String, _ key: String) throws -> [[String]] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw CocoaError(.fileReadCorruptFile)
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_text(statement, 1, key, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        var result = [[String]]()
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                result.append((0..<sqlite3_column_count(statement)).map {
                    String(cString: sqlite3_column_text(statement, $0))
                })
            case SQLITE_DONE: return result
            default: throw CocoaError(.fileReadCorruptFile)
            }
        }
    }

    func forms(_ id: Int) throws -> [[String]] {
        try rows("SELECT label, readings FROM form WHERE entry=?1 ORDER BY label", String(id))
    }

    func search(_ text: String) throws -> [Match] {
        let key = text.precomposedStringWithCanonicalMapping.lowercased()
        guard !key.isEmpty else { return [] }
        var seen = Set<Int>()
        var hits = [Match]()
        func append(_ sql: String, exact: Bool) throws {
            for row in try rows(sql, key) {
                guard let id = Int(row[0]), seen.insert(id).inserted else { continue }
                hits.append(Match(id: id, lemma: row[1], pos: row[2], gender: row[3], english: row[4],
                                  spanish: row[5], chinese: row[6], language: row[7], label: row[8],
                                  readings: row[9], exact: exact))
            }
        }
        try append("""
            SELECT e.*, lang, label, '' FROM term JOIN entry e ON e.id=term.entry
            WHERE key=?1 ORDER BY rank LIMIT 48
            """, exact: true)
        // Prefer a literal spelling over a case-folded homograph.
        hits = hits.filter { $0.label == text } + hits.filter { $0.label != text }
        try append("""
            SELECT e.*, 'de', label, readings FROM form JOIN entry e ON e.id=form.entry
            WHERE key=?1 ORDER BY (e.en=''), (e.es=''), (e.zh='') LIMIT 32
            """, exact: true)
        // Keep prefix scans bounded even for a single letter.
        try append("""
            SELECT e.*, lang, label, '' FROM term JOIN entry e ON e.id=term.entry
            WHERE key>?1 AND key<?1||char(1114111) ORDER BY key, rank LIMIT 40
            """, exact: false)
        return hits
    }
}
