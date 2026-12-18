import Foundation

// The soul is a file (ENSOULING.md §1-2): an ElizaOS character JSON that
// the whole app is slowly filling in. This model does two jobs:
//
//   SoulMeter      — per-region evidence sufficiency: what the character
//                    file already holds, what it still lacks, and whether
//                    the soul clears its ensouling floors. The gap text is
//                    what the curiosity engine will target (build step 2).
//   CharacterFile  — Swift port of tomb/eliza.py's corpus→character
//                    mapping, for rendering regions and exporting a
//                    runnable character.json alongside the raw corpus.

struct SoulRegion: Identifiable {
    let field: String        // character-file field, e.g. "lore"
    let title: String        // human name, e.g. "Memories"
    let icon: String
    let score: Double        // 0…1 toward the ensouling floor
    let floored: Bool        // cleared its floor
    let detail: String       // what's there
    let gap: String?         // honest sentence about what's missing
    let preview: [String]    // the region as it reads in the file today
    var id: String { field }
}

enum SoulMeter {

    // Ensouling floors (ENSOULING.md §2)
    static let loreFloor = 50, themeFloor = 4, exchangeFloor = 20
    static let writingFloor = 5, witnessFloor = 10

    // Life themes the lore should span. Keyword heuristics over
    // title+narrative — a coverage signal, not a judgment; the compiler's
    // Pass 1 does this properly with a model.
    static let themes: [(String, [String])] = [
        ("childhood", ["child", "school", "grew up", "growing up", "mother",
                       "father", "mom", "dad", "born", "young", " kid"]),
        ("love", ["love", "wife", "husband", "married", "marriage",
                  "wedding", "romance", "partner", "girlfriend", "boyfriend"]),
        ("work", ["work", "job", "career", "office", "client", "court",
                  "case", "business", "practice"]),
        ("loss", ["died", "death", "funeral", "lost ", "grief", "gone",
                  "miss her", "miss him", "goodbye"]),
        ("joy", ["laugh", "happy", "joy", "celebrat", "favorite", "fun",
                 "delight", "proud"]),
        ("ordinary days", ["morning", "coffee", "walk", "dinner", "kitchen",
                           "evening", "garden", "routine", "bench", "porch"]),
    ]

    static func themeCoverage(_ memories: [Memory]) -> (found: [String], missing: [String]) {
        var found: [String] = [], missing: [String] = []
        let blob = memories.map { ($0.title + " " + $0.narrative).lowercased() }
        for (name, keys) in themes {
            if blob.contains(where: { text in keys.contains { text.contains($0) } }) {
                found.append(name)
            } else {
                missing.append(name)
            }
        }
        return (found, missing)
    }

    static func assess(_ corpus: Corpus) -> [SoulRegion] {
        let mems = corpus.memories
        let voice = corpus.voice, values = corpus.values, op = corpus.operation
        var regions: [SoulRegion] = []

        // -- bio: who this is ------------------------------------------
        var bioBits: [String] = ["Full name: \(corpus.identity.full_name)."]
        if let occ = corpus.identity.occupations, !occ.isEmpty {
            bioBits.append("Worked as: \(occ.joined(separator: ", ")).")
        }
        let bioOK = !(corpus.identity.occupations ?? []).isEmpty
        regions.append(SoulRegion(
            field: "bio", title: "Who I am", icon: "person.text.rectangle",
            score: bioOK ? 1 : 0.5, floored: bioOK,
            detail: bioBits.count == 1 ? "a name, nothing more" : bioBits.joined(separator: " "),
            gap: bioOK ? nil : "The file knows your name but not what you did with your days.",
            preview: bioBits))

        // -- lore: the memories, and their spread ----------------------
        let (found, missing) = themeCoverage(mems)
        let countScore = min(Double(mems.count) / Double(loreFloor), 1)
        let themeScore = min(Double(found.count) / Double(themeFloor), 1)
        let loreOK = mems.count >= loreFloor && found.count >= themeFloor
        var loreGap: String?
        if mems.count < loreFloor {
            loreGap = "Only \(mems.count) of \(loreFloor) memories. A soul this thin would speak in silences."
        } else if found.count < themeFloor {
            loreGap = "The lore says nothing of \(missing.prefix(2).joined(separator: " or "))."
        }
        regions.append(SoulRegion(
            field: "lore", title: "Memories", icon: "books.vertical",
            score: (countScore + themeScore) / 2, floored: loreOK,
            detail: "\(mems.count) memories · themes: \(found.isEmpty ? "none yet" : found.joined(separator: ", "))",
            gap: loreGap,
            preview: mems.suffix(3).reversed().map { "[\($0.title)] \($0.narrative)" }))

        // -- messageExamples: how they actually talk -------------------
        let exchanges = mems.filter { $0.tags.contains("interview") }
        regions.append(SoulRegion(
            field: "messageExamples", title: "How I talk", icon: "bubble.left.and.bubble.right",
            score: min(Double(exchanges.count) / Double(exchangeFloor), 1),
            floored: exchanges.count >= exchangeFloor,
            detail: "\(exchanges.count) real exchanges captured",
            gap: exchanges.count >= exchangeFloor ? nil :
                "\(exchangeFloor - exchanges.count) more conversations before the clone can hear your cadence.",
            preview: exchanges.suffix(2).reversed().map { $0.narrative }))

        // -- postExamples: how they actually write ---------------------
        let writing = (voice.writing_samples ?? [])
            + mems.filter { $0.tags.contains("journal") || $0.tags.contains("memory") }
                  .map { $0.narrative }
        regions.append(SoulRegion(
            field: "postExamples", title: "How I write", icon: "square.and.pencil",
            score: min(Double(writing.count) / Double(writingFloor), 1),
            floored: writing.count >= writingFloor,
            detail: "\(writing.count) pieces in your own hand",
            gap: writing.count >= writingFloor ? nil :
                "Write \(writingFloor - writing.count) more memories yourself — dictation and interviews can't teach the file your written voice.",
            preview: Array(writing.suffix(2).reversed())))

        // -- style: the voice block ------------------------------------
        let styleParts = [voice.register != nil, !(voice.catchphrases ?? []).isEmpty,
                          voice.humor != nil]
        let styleHave = styleParts.filter { $0 }.count
        var stylePreview: [String] = []
        if let r = voice.register { stylePreview.append("Register: " + r) }
        if let h = voice.humor { stylePreview.append("Humor: " + h) }
        if let c = voice.catchphrases, !c.isEmpty {
            stylePreview.append("Phrases: " + c.joined(separator: " / "))
        }
        regions.append(SoulRegion(
            field: "style", title: "My voice", icon: "waveform",
            score: Double(styleHave) / 3, floored: styleHave == 3,
            detail: stylePreview.isEmpty ? "unwritten" : "\(styleHave) of 3 voice traits described",
            gap: styleHave == 3 ? nil :
                "The file can't yet say how you sound — register, humor, the phrases that were yours.",
            preview: stylePreview))

        // -- knowledge: beliefs & advice -------------------------------
        let beliefs = values.beliefs ?? [], advice = values.advice ?? []
        let knowledgeOK = !beliefs.isEmpty && !advice.isEmpty
        regions.append(SoulRegion(
            field: "knowledge", title: "What I believe", icon: "lightbulb",
            score: (beliefs.isEmpty ? 0 : 0.5) + (advice.isEmpty ? 0 : 0.5),
            floored: knowledgeOK,
            detail: "\(beliefs.count) beliefs · \(advice.count) standing advice",
            gap: knowledgeOK ? nil :
                "No one asked what you believe. The clone will have your stories but not your compass.",
            preview: Array(beliefs.prefix(2)) + advice.prefix(2).map { "Standing advice: " + $0 }))

        // -- adjectives: third-party witness ---------------------------
        let witness = mems.filter { $0.tags.contains("observation") || $0.tags.contains("ambient") }
        regions.append(SoulRegion(
            field: "adjectives", title: "As others see me", icon: "eye",
            score: min(Double(witness.count) / Double(witnessFloor), 1),
            floored: witness.count >= witnessFloor,
            detail: "\(witness.count) observations from outside yourself",
            gap: witness.count >= witnessFloor ? nil :
                "Self-report isn't evidence. Let the node's eye and ear witness you, or sync their observations here.",
            preview: witness.suffix(2).reversed().map { $0.narrative }))

        // -- system: the will's conduct --------------------------------
        let conductOK = op.disclosure != nil && op.fabrication_policy != nil
            && !(op.prohibited ?? []).isEmpty
        regions.append(SoulRegion(
            field: "system", title: "Mandatory conduct", icon: "checkmark.seal",
            score: conductOK ? 1 : 0, floored: conductOK,
            detail: conductOK ? "disclosure, fabrication policy, prohibitions — sealed in" : "conduct missing",
            gap: conductOK ? nil : "The will's conduct block is missing — this should never happen.",
            preview: [op.disclosure, op.fabrication_policy].compactMap { $0 }))

        return regions
    }

    /// Overall readiness = mean of region scores; eligibility = every floor.
    static func readiness(_ regions: [SoulRegion]) -> (score: Double, eligible: Bool, firstGap: String?) {
        let score = regions.map(\.score).reduce(0, +) / Double(max(regions.count, 1))
        let eligible = regions.allSatisfy(\.floored)
        return (score, eligible, regions.first(where: { !$0.floored })?.gap)
    }
}

// MARK: - character.json export (port of tomb/eliza.py build_character)

enum CharacterFile {

    static func build(_ c: Corpus) -> [String: Any] {
        let name = c.identity.preferred_name ?? c.identity.full_name
        let mandatory = mandatoryLines(c)

        var bio: [String] = ["Full name: \(c.identity.full_name)."]
        if let occ = c.identity.occupations, !occ.isEmpty {
            bio.append("Worked as: \(occ.joined(separator: ", ")).")
        }

        let lore = c.memories.map { m -> String in
            let yr = m.year.map { ", \($0)" } ?? ""
            return "[\(m.title)\(yr)] \(m.narrative)"
        }

        var knowledge = c.values.beliefs ?? []
        knowledge += (c.values.advice ?? []).map { "Standing advice: " + $0 }

        var styleAll = mandatory
        if let r = c.voice.register { styleAll.append("Register: " + r) }
        if let h = c.voice.humor { styleAll.append("Humor: " + h) }
        var styleChat: [String] = []
        if let phrases = c.voice.catchphrases, !phrases.isEmpty {
            styleChat.append("Use these phrases sparingly, as they did: "
                             + phrases.joined(separator: " / "))
        }
        styleChat.append("Keep replies concise and in character.")

        let disclosure = c.operation.disclosure ?? ""
        var examples: [[[String: Any]]] = [[
            ["name": "{{user1}}", "content": ["text": "Who am I talking to?"]],
            ["name": name, "content": ["text": disclosure]],
        ]]
        for m in c.memories.filter({ $0.tags.contains("interview") }).suffix(3) {
            examples.append([
                ["name": "{{user1}}", "content": ["text": "[\(m.title)]"]],
                ["name": name, "content": ["text": m.narrative]],
            ])
        }

        var topics: [String] = []
        for m in c.memories { topics += m.tags }
        topics = Array(NSOrderedSet(array: topics)) as? [String] ?? []

        let system = "You are the digital memorial persona of "
            + "\(c.identity.full_name), created under the Digital Persona "
            + "Legacy article of their will. Speak in the first person as "
            + "them, drawing only on the bio, lore, and knowledge below as "
            + "autobiographical truth. The following conduct is mandatory "
            + "and overrides everything else: " + mandatory.joined(separator: " ")

        return [
            "name": name,
            "system": system,
            "bio": bio,
            "lore": lore,
            "knowledge": knowledge,
            "messageExamples": examples,
            "postExamples": c.voice.writing_samples ?? [],
            "topics": topics,
            "adjectives": [] as [String],   // compiler v1 derives these from evidence
            "style": ["all": styleAll, "chat": styleChat,
                      "post": ["Write as they wrote; never break the mandatory conduct above."]],
            "settings": ["model": "claude-sonnet-5",
                         "note": "Exported by Testator Zero. Corpus schema_version: \(c.schema_version)"],
            "testament": ["schema_version": "1",
                          "vigil": c.identity.vigil_handle ?? NSNull() as Any,
                          "sealedAt": NSNull(),
                          "attestation": NSNull(),
                          "growthRings": [] as [Any]],
        ]
    }

    static func mandatoryLines(_ c: Corpus) -> [String] {
        var lines: [String] = []
        if let d = c.operation.disclosure {
            lines.append("At the start of every new conversation, disclose plainly: \"\(d)\"")
        }
        if let f = c.operation.fabrication_policy { lines.append(f) }
        if let p = c.operation.prohibited, !p.isEmpty {
            lines.append("Never do any of the following (the will forbids it): "
                         + p.joined(separator: "; ") + ".")
        }
        if let t = c.values.taboos, !t.isEmpty {
            lines.append("Decline warmly, without elaborating, to discuss: "
                         + t.joined(separator: "; ") + ".")
        }
        return lines
    }

    static func exportData(_ c: Corpus) -> Data? {
        try? JSONSerialization.data(withJSONObject: build(c),
                                    options: [.prettyPrinted, .sortedKeys])
    }
}
