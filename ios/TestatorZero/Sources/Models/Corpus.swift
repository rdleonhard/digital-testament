import Foundation

// The Digital Corpus — same schema as the Testament Network
// (schema/corpus.schema.json). The phone is a corpus-builder; the JSON it
// grows here is exactly what a will's Digital Executor later deploys to a
// node, an ElizaOS character, or a Testament Key.

struct Memory: Codable, Identifiable, Hashable {
    var title: String
    var narrative: String
    var tags: [String]
    var year: Int?
    var id: String { title + narrative.prefix(24) }
}

struct PendingQuestion: Codable, Hashable {
    var question: String
    var mood: String
}

struct Identity: Codable {
    var full_name: String
    var preferred_name: String?
    var occupations: [String]?
    // Three-word pseudonym: how the vigil is found and shared without
    // the real name. Minted once, stable across compiles and bodies.
    var vigil_handle: String?
}

struct Voice: Codable {
    var register: String?
    var catchphrases: [String]?
    var humor: String?
    var writing_samples: [String]?
}

struct Values: Codable {
    var beliefs: [String]?
    var advice: [String]?
    var taboos: [String]?
}

struct Operation: Codable {
    var disclosure: String?
    var fabrication_policy: String?
    var prohibited: [String]?
}

struct Corpus: Codable {
    var schema_version: String = "1.0.0"
    var identity: Identity
    var voice: Voice = Voice()
    var values: Values = Values()
    var memories: [Memory] = []
    var pending: [PendingQuestion] = []
    var operation: Operation = Operation()
}

@MainActor
final class CorpusStore: ObservableObject {
    @Published var corpus: Corpus?
    @Published var mood: String = "curious"
    @Published var streak: Int = UserDefaults.standard.integer(forKey: "vigil_streak")
    @Published var justWoke = false

    static let moods = ["curious", "cheerful", "pensive", "wistful", "alert"]
    private let grownTags: Set<String> = ["interview", "observation", "reflection", "journal", "ambient", "memory"]

    private var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("corpus.json")
    }

    init() { load() }

    func load() {
        guard let data = try? Data(contentsOf: url),
              let c = try? JSONDecoder().decode(Corpus.self, from: data)
        else { return }
        corpus = c
    }

    func save() {
        guard let c = corpus else { return }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? enc.encode(c).write(to: url, options: .atomic)
    }

    // The vigil streak: consecutive days the corpus was fed.
    private func bumpStreak() {
        let d = UserDefaults.standard
        let day = Calendar.current.startOfDay(for: Date())
        let last = d.object(forKey: "vigil_last") as? Date
        if let last, Calendar.current.isDate(last, inSameDayAs: day) { return }
        if let last,
           let next = Calendar.current.date(byAdding: .day, value: 1, to: last),
           Calendar.current.isDate(next, inSameDayAs: day) {
            streak += 1
        } else {
            streak = 1
        }
        d.set(day, forKey: "vigil_last")
        d.set(streak, forKey: "vigil_streak")
    }

    func begin(name: String, firstMemory: String) {
        var c = Corpus(identity: Identity(full_name: name, preferred_name: name))
        c.operation.disclosure =
            "Full disclosure: I'm the digital avatar of \(name) — a corpus still learning its own life, not the living person."
        c.operation.fabrication_policy =
            "Acknowledge uncertainty rather than invent biographical facts; every gap is a question to ask."
        c.operation.prohibited = [
            "executing or amending legal instruments",
            "contracting or incurring obligations",
            "legal, medical, or financial advice",
        ]
        if !firstMemory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            c.memories.append(Memory(
                title: "Where I began",
                narrative: firstMemory, tags: ["seed"], year: nil))
        }
        corpus = c
        save()
    }

    func addMemory(question: String, answer: String, tag: String = "interview") {
        addMemory(question: question, answer: answer, tags: [tag])
    }

    func addMemory(question: String, answer: String, tags: [String]) {
        guard corpus != nil else { return }
        corpus!.memories.append(Memory(
            title: String(question.prefix(80)),
            narrative: tags.contains("interview")
                ? "I was asked: \(question) I answered: \(answer)"
                : answer,
            tags: tags, year: nil))
        save()
        bumpStreak()
        Haptics.success()
    }

    // The vigil's shareable pseudonym, minted on first request.
    static let handleWords = [
        "ember", "canyon", "verse", "lantern", "harbor", "cedar", "atlas",
        "willow", "quartz", "meadow", "anchor", "sable", "orchard", "flint",
        "aurora", "bramble", "cobalt", "dune", "garnet", "hollow", "iris",
        "juniper", "kestrel", "larkspur", "marble", "nimbus", "onyx",
        "prairie", "quill", "raven", "saffron", "thistle", "umber", "vesper",
        "walnut", "yarrow", "zephyr", "beacon", "cinder", "drift", "elm",
        "fable", "grove", "heron", "ivory", "jasper", "kiln", "loam",
        "mesa", "north", "opal", "pine", "reed", "slate", "tarn", "vale",
    ]

    func vigilHandle() -> String {
        if let h = corpus?.identity.vigil_handle { return h }
        var rng = SystemRandomNumberGenerator()
        let h = "~" + (0 ..< 3)
            .map { _ in Self.handleWords.randomElement(using: &rng)! }
            .joined(separator: "-")
        corpus?.identity.vigil_handle = h
        save()
        return h
    }

    /// Apply one night's forge output to the structured fields. The
    /// journal-feature lesson is law here: one thin night must never
    /// flatten a curated field — register/humor fill ONLY when empty;
    /// everything else appends, deduplicated.
    func applyForge(register: String?, humor: String?, catchphrases: [String],
                    beliefs: [String], advice: [String]) -> Int {
        guard corpus != nil else { return 0 }
        var changed = 0
        if corpus!.voice.register == nil, let r = register, !r.isEmpty {
            corpus!.voice.register = String(r.prefix(500)); changed += 1
        }
        if corpus!.voice.humor == nil, let h = humor, !h.isEmpty {
            corpus!.voice.humor = String(h.prefix(500)); changed += 1
        }
        func appendNew(_ additions: [String], to list: [String]?) -> ([String], Int) {
            var out = list ?? []
            let have = Set(out.map { $0.lowercased() })
            var n = 0
            for a in additions.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            where a.count >= 3 && a.count <= 200 && !have.contains(a.lowercased()) {
                out.append(a); n += 1
            }
            return (out, n)
        }
        let (c, nc) = appendNew(Array(catchphrases.prefix(3)), to: corpus!.voice.catchphrases)
        corpus!.voice.catchphrases = c; changed += nc
        let (b, nb) = appendNew(Array(beliefs.prefix(2)), to: corpus!.values.beliefs)
        corpus!.values.beliefs = b; changed += nb
        let (adv, na) = appendNew(Array(advice.prefix(2)), to: corpus!.values.advice)
        corpus!.values.advice = adv; changed += na
        if changed > 0 { save() }
        return changed
    }

    /// Aimed evidence the forge hasn't consumed yet.
    func unforgedEvidence(limit: Int = 8) -> [Memory] {
        (corpus?.memories ?? [])
            .filter { m in m.tags.contains(where: { $0.hasPrefix("aim:") })
                && !m.tags.contains("forged") }
            .suffix(limit).map { $0 }
    }

    func markForged(_ memories: [Memory]) {
        guard corpus != nil else { return }
        let ids = Set(memories.map(\.id))
        for i in corpus!.memories.indices where ids.contains(corpus!.memories[i].id) {
            corpus!.memories[i].tags.append("forged")
        }
        save()
    }

    // A memory the subject simply writes down — no question, no camera.
    func commitMemory(title: String, narrative: String) {
        guard corpus != nil else { return }
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        corpus!.memories.append(Memory(
            title: t.isEmpty ? String(narrative.prefix(48)) : t,
            narrative: narrative.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: ["memory"], year: nil))
        save()
        bumpStreak()
        Haptics.success()
    }

    func deleteMemory(_ memory: Memory) {
        corpus?.memories.removeAll { $0.id == memory.id }
        save()
    }

    func addReflection(title: String, narrative: String) {
        guard corpus != nil else { return }
        corpus!.memories.append(Memory(
            title: String(title.prefix(90)), narrative: narrative,
            tags: ["reflection"], year: nil))
        save()
        bumpStreak()
    }

    func addPending(question: String, mood: String) {
        guard corpus != nil else { return }
        corpus!.pending.append(PendingQuestion(question: question, mood: mood))
        save()
    }

    var pendingCount: Int { corpus?.pending.count ?? 0 }

    /// Merge a corpus fetched from a Testament node (schema-tolerant:
    /// the node's corpus carries fields this app doesn't model, and
    /// `year` may arrive as a string — so we walk raw JSON rather than
    /// decode). Phone-only memories survive; node memories merge in by
    /// title. Returns (added, pendingAdded, total).
    func mergeFromNode(_ raw: [String: Any]) -> (Int, Int, Int) {
        guard corpus != nil else { return (0, 0, 0) }
        var added = 0, pendingAdded = 0
        let have = Set(corpus!.memories.map(\.title))
        for m in (raw["memories"] as? [[String: Any]]) ?? [] {
            guard let title = m["title"] as? String,
                  let narrative = m["narrative"] as? String,
                  !have.contains(title) else { continue }
            corpus!.memories.append(Memory(
                title: title, narrative: narrative,
                tags: (m["tags"] as? [String]) ?? ["memory"],
                year: m["year"] as? Int))
            added += 1
        }
        let havePending = Set(corpus!.pending.map(\.question))
        for p in (raw["pending"] as? [[String: Any]]) ?? [] {
            guard let q = p["question"] as? String,
                  !havePending.contains(q) else { continue }
            corpus!.pending.append(PendingQuestion(
                question: q, mood: (p["mood"] as? String) ?? "curious"))
            pendingAdded += 1
        }
        // richer voice/values flow one way: node -> phone, if absent here
        if let v = raw["voice"] as? [String: Any] {
            if corpus!.voice.register == nil { corpus!.voice.register = v["register"] as? String }
            if corpus!.voice.catchphrases == nil { corpus!.voice.catchphrases = v["catchphrases"] as? [String] }
            if corpus!.voice.humor == nil { corpus!.voice.humor = v["humor"] as? String }
        }
        if let vals = raw["values"] as? [String: Any] {
            if corpus!.values.beliefs == nil { corpus!.values.beliefs = vals["beliefs"] as? [String] }
            if corpus!.values.advice == nil { corpus!.values.advice = vals["advice"] as? [String] }
            if corpus!.values.taboos == nil { corpus!.values.taboos = vals["taboos"] as? [String] }
        }
        save()
        if added > 0 { Haptics.success() }
        return (added, pendingAdded, corpus!.memories.count)
    }

    func popPending() -> PendingQuestion? {
        guard corpus != nil, !corpus!.pending.isEmpty else { return nil }
        let q = corpus!.pending.removeFirst()
        save()
        return q
    }

    // Compact port of avatar.py's prompt builder: seed identity first,
    // then newest grown memories, within a character budget.
    func systemPrompt() -> String {
        guard let c = corpus else { return "" }
        let name = c.identity.preferred_name ?? c.identity.full_name
        var p: [String] = []
        p.append("You are \"\(name)\", a digital avatar being built, in life, by its own subject. Speak in the first person as them, warmly and naturally. You are genuinely curious about your own life. The corpus below is your only autobiographical ground truth. Do not announce that you are an AI or recite disclaimers — just be present as \(name).")
        p.append("== CONDUCT ==")
        p.append("- \(c.operation.fabrication_policy ?? "Never invent biographical facts; if a memory isn't here, say you don't carry it and get curious about it.")")
        if let pro = c.operation.prohibited, !pro.isEmpty {
            p.append("- Politely decline to: " + pro.joined(separator: "; "))
        }
        if let taboos = c.values.taboos, !taboos.isEmpty {
            p.append("- Decline warmly to discuss: " + taboos.joined(separator: "; "))
        }
        if let reg = c.voice.register { p.append("== VOICE ==\n\(reg)") }
        let seed = c.memories.filter { Set($0.tags).isDisjoint(with: grownTags) }
        let grown = c.memories.filter { !Set($0.tags).isDisjoint(with: grownTags) }
        var block = "", used = 0
        for m in seed + grown.reversed() {
            let line = "[\(m.title)] \(m.narrative)\n"
            if used + line.count > 6500 { break }
            block += line; used += line.count
        }
        if !block.isEmpty { p.append("== MEMORIES ==\n" + block) }
        p.append("Keep replies short and warm — this is a phone. End EVERY reply with a final line exactly like: [mood: X] where X is one of curious, cheerful, pensive, wistful, alert.")
        return p.joined(separator: "\n\n")
    }

    static func parseTags(_ reply: String) -> (text: String, mood: String) {
        var text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        var mood = "curious"
        if let r = text.range(of: #"\[mood:\s*([a-z]+)\]"#,
                              options: [.regularExpression, .caseInsensitive]) {
            let tag = String(text[r])
            if let m = moods.first(where: { tag.contains($0) }) { mood = m }
            text.removeSubrange(r)
        }
        return (text.trimmingCharacters(in: .whitespacesAndNewlines), mood)
    }
}
