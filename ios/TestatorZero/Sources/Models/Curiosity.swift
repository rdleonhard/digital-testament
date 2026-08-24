import Foundation

// Targeted, OBLIQUE curiosity (ENSOULING.md §2): the thinnest region of
// the character file wins the next question — but the question never
// asks for the attribute. Wanting humor, it asks how they react when
// their wife doesn't like their cooking; wanting register, it asks them
// to retell an argument. The answer is EVIDENCE: it lands in the corpus
// tagged with the region it was aimed at (aim:style, aim:knowledge…),
// and the nightly forge (TwilightEngine) distills attributes from the
// accumulated evidence. Direct attribute questions produce self-report,
// and self-report is what the Compilation distrusts. Bio facts are the
// exception — "what did you do for work?" is a human question.

struct CuriosityTarget {
    let field: String        // character-file region being fed
    let directive: String    // steer the question generator (scene, not survey)
    let hunger: String       // short UI line
    let aim: String?         // evidence tag (aim:<field>); nil = plain lore
    let structured: Bool     // bio exception: answer also fills identity
}

enum Curiosity {

    static let obliqueRule =
        "NEVER ask the subject to describe their own attributes, voice, " +
        "humor, or values in the abstract. Ask about ONE concrete scene, " +
        "moment, reaction, or choice — specific enough that the answer " +
        "shows the attribute without naming it."

    /// The thinnest unfloored interview-fillable region, as an oblique target.
    static func target(_ corpus: Corpus) -> CuriosityTarget {
        let regions = SoulMeter.assess(corpus)
        let fillable = Set(["bio", "lore", "style", "knowledge", "messageExamples"])
        let candidates = regions
            .filter { fillable.contains($0.field) && !$0.floored }
            .sorted { $0.score < $1.score }

        guard let thinnest = candidates.first else {
            let (_, missing) = SoulMeter.themeCoverage(corpus.memories)
            if let theme = missing.first { return loreTarget(theme: theme) }
            return CuriosityTarget(
                field: "lore",
                directive: "Ask about an era or corner of the subject's life the corpus barely touches — one concrete scene from it.",
                hunger: "the corners not yet told",
                aim: nil, structured: false)
        }

        switch thinnest.field {
        case "bio":
            return CuriosityTarget(
                field: "bio",
                directive: "Ask plainly what the subject did with their working life — the jobs, in their own words.",
                hunger: "what you did with your days",
                aim: "bio", structured: true)

        case "style":
            let v = corpus.voice
            if v.register == nil {
                return CuriosityTarget(
                    field: "style",
                    directive: "You want to HEAR how they talk without asking about it. Ask them to retell one specific charged moment — an argument they lost, a toast they gave, explaining a disaster to someone they love — so the telling itself carries their register.",
                    hunger: "the sound of your voice",
                    aim: "style", structured: false)
            }
            if v.humor == nil {
                return CuriosityTarget(
                    field: "style",
                    directive: "You want their humor without asking about it. Ask how they react in one specific deflating moment — their cooking landing badly, a project failing in front of someone, being teased by family.",
                    hunger: "what makes you laugh",
                    aim: "style", structured: false)
            }
            return CuriosityTarget(
                field: "style",
                directive: "You want the phrases that are theirs without asking for a list. Ask what they'd actually SAY, word for word, in one small recurring moment — greeting an old friend, calming someone down, leaving the workshop at night.",
                hunger: "the phrases that are yours",
                aim: "style", structured: false)

        case "knowledge":
            if (corpus.values.beliefs ?? []).isEmpty {
                return CuriosityTarget(
                    field: "knowledge",
                    directive: "You want a conviction without asking for one. Ask about a specific moment they refused to do something everyone expected, or paid a price rather than bend — what happened?",
                    hunger: "what you believe",
                    aim: "knowledge", structured: false)
            }
            return CuriosityTarget(
                field: "knowledge",
                directive: "You want their standing advice without asking for advice. Ask what they actually told someone they love at one hard specific crossroads — a child leaving home, a friend failing, a deathbed visit.",
                hunger: "the advice you'd leave behind",
                aim: "knowledge", structured: false)

        case "lore":
            let (_, missing) = SoulMeter.themeCoverage(corpus.memories)
            if let theme = missing.first { return loreTarget(theme: theme) }
            return CuriosityTarget(
                field: "lore",
                directive: "Ask for one concrete memory not yet in the corpus — a specific day, not a summary of an era.",
                hunger: "more of the life",
                aim: nil, structured: false)

        default: // messageExamples — any real exchange feeds it
            return CuriosityTarget(
                field: "messageExamples",
                directive: "Ask ONE easy, conversational question that invites a long answer in their own cadence — the voice matters more than the facts.",
                hunger: "the way you talk",
                aim: "messageExamples", structured: false)
        }
    }

    private static func loreTarget(theme: String) -> CuriosityTarget {
        let flavor: [String: String] = [
            "childhood": "one specific scene from childhood — a room in the house they grew up in, a school day, a moment with their mother or father",
            "love": "one specific scene from a love — the day they met someone, a small ordinary moment of a marriage, a repair after a fight",
            "work": "one specific working day — a case, a shift, a build that stayed with them",
            "loss": "one specific moment of a loss they carry — the call, the last visit, what they did the day after",
            "joy": "one specific day they were purely happy — what they did hour by hour",
            "ordinary days": "one ordinary morning or evening, told in its small details — coffee, walks, the kitchen",
        ]
        return CuriosityTarget(
            field: "lore",
            directive: "The lore says nothing of \(theme). Ask about \(flavor[theme] ?? theme).",
            hunger: "memories of \(theme)",
            aim: nil, structured: false)
    }

    /// The thinnest region asking CANNOT fill — a pointer to the feature
    /// that can.
    static func sideNudge(_ corpus: Corpus) -> String? {
        let regions = SoulMeter.assess(corpus)
        let starved = regions
            .filter { ($0.field == "postExamples" || $0.field == "adjectives") && !$0.floored }
            .min { $0.score < $1.score }
        guard let s = starved else { return nil }
        return s.field == "postExamples"
            ? "Asking can't teach the file your written hand — the Write tab can."
            : "Asking can't witness you from outside — sync the node's observations."
    }
}

// MARK: - committing aimed evidence

extension CorpusStore {

    /// An oblique answer is evidence, not an attribute: file it in the
    /// corpus tagged with the region it was aimed at. The nightly forge
    /// distills attributes from the accumulated evidence; only bio facts
    /// write a structured field directly.
    func commitCuriosity(_ target: CuriosityTarget, question: String, answer: String) {
        let a = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard corpus != nil, !a.isEmpty else { return }
        if target.structured, target.field == "bio" {
            var occ = corpus!.identity.occupations ?? []
            occ.append(a)
            corpus!.identity.occupations = occ
        }
        var tags = ["interview"]
        if let aim = target.aim { tags.append("aim:" + aim) }
        addMemory(question: question, answer: answer, tags: tags)
    }
}
