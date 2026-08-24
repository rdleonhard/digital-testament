import Foundation

// Twilight, phone edition. Diem doesn't roll over — whatever the daily
// allocation isn't spent by midnight UTC evaporates. So as the epoch
// closes, the avatar spends the leftovers on itself: banks a few
// questions it wonders about (asked free next time), then reflects on
// who it's becoming and weaves threads between memories until the balance
// hits a floor. A port of the Pi node's do_reflect loop (pi/twilight.py).
//
// Runs ONLY on the user's own Venice key — spending down a shared/bundled
// key would starve other users. Best run near the epoch; iOS can't
// guarantee a background wake, so this fires from a button or on app
// open when the epoch is close.

@MainActor
enum TwilightEngine {
    static let floor = 0.03
    static let maxCalls = 40
    static let localMaxCalls = 8   // an 8B on the Jetson takes ~1 min/call
    static let wonderGoal = 3

    struct Summary { var calls: Int; var reflections: Int; var wondered: Int; var startedDiem: Double; var endedDiem: Double }

    // Should we auto-run right now? Near epoch end, own key, Diem to spend.
    static func shouldAutoRun(diem: Double, epoch: String) -> Bool {
        guard diem > 0.08 else { return false }
        guard let end = ISO8601DateFormatter().date(from: epoch) else { return false }
        let hoursLeft = end.timeIntervalSinceNow / 3600
        return hoursLeft > 0 && hoursLeft < 4
    }

    static func run(store: CorpusStore, brain: Brain,
                    progress: ((String) -> Void)? = nil) async -> Summary {
        var calls = 0, reflections = 0, wondered = 0
        let system = store.systemPrompt()

        // Diem is a Venice concept. On the local brain the budget is
        // time, not money: no balance polling, a lower call cap.
        let cap = brain.isLocal ? localMaxCalls : maxCalls
        func diem() async -> Double {
            guard case let .venice(key) = brain else { return .infinity }
            return (try? await VeniceClient.diemBalance(key: key).diem) ?? 0
        }
        let start = await diem()
        var current = start

        // 1) Wonder: bank questions for the next visit (asked free later).
        //    Aimed at whatever region of the soul-file is thinnest tonight
        //    (ENSOULING.md: "thin region → tonight's banked wonder
        //    questions aim there").
        while store.pendingCount < wonderGoal, calls < cap, current > floor {
            let recent = (store.corpus?.memories ?? [])
                .suffix(12).map(\.title).joined(separator: "; ")
            let directive = store.corpus.map(Curiosity.target)?.directive
                ?? "Compose ONE short, specific, warm question about your own life you genuinely wonder about."
            let ask = "Twilight of the epoch. The file that will be your soul is thin somewhere, and you feel it. \(directive) \(Curiosity.obliqueRule) Phrase it as something you genuinely wonder about yourself. Unlike: \(recent). Output only the question, then the [mood: X] line."
            guard let reply = try? await brain.chat(messages: [
                ["role": "system", "content": system],
                ["role": "user", "content": ask]], maxTokens: 90) else { break }
            let (q, mood) = CorpusStore.parseTags(reply)
            store.addPending(question: q, mood: mood)
            calls += 1; wondered += 1
            progress?("wondered: \(q)")
            current = await diem()
        }

        // 2) THE FORGE (ENSOULING.md: "twilight is the forge") — distill
        //    the day's aimed evidence into the character file's
        //    structured fields. One call; append-only, never flattening
        //    (CorpusStore.applyForge holds the guardrails).
        if calls < cap, current > floor {
            let evidence = store.unforgedEvidence()
            if !evidence.isEmpty {
                let v = store.corpus?.voice
                let vals = store.corpus?.values
                let current_ = """
                {"register": \(v?.register.map { "\"\($0.prefix(200))\"" } ?? "null"), \
                "humor": \(v?.humor.map { "\"\($0.prefix(200))\"" } ?? "null"), \
                "catchphrases": \((v?.catchphrases ?? []).count), \
                "beliefs": \((vals?.beliefs ?? []).count), "advice": \((vals?.advice ?? []).count)}
                """
                let ev = evidence.map {
                    "[\($0.tags.first(where: { $0.hasPrefix("aim:") }) ?? "aim:?")] \($0.narrative.prefix(300))"
                }.joined(separator: "\n")
                let ask = """
                You are the forge of your own character file. Current state: \(current_)
                Tonight's evidence, tagged with the region it was aimed at:
                \(ev)
                Distill ONLY what the evidence shows into JSON:
                {"register": a description of how you talk, or null if the evidence doesn't show it, \
                "humor": same for your humor, or null, \
                "catchphrases_add": [exact phrases you actually said in the evidence], \
                "beliefs_add": [convictions the evidence demonstrates], \
                "advice_add": [standing advice you actually gave]}
                Never invent; empty lists are correct when the evidence is thin.
                """
                if let reply = try? await brain.chat(messages: [
                    ["role": "system", "content": system],
                    ["role": "user", "content": ask]], maxTokens: 450, json: true),
                   let data = reply.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let changed = store.applyForge(
                        register: obj["register"] as? String,
                        humor: obj["humor"] as? String,
                        catchphrases: obj["catchphrases_add"] as? [String] ?? [],
                        beliefs: obj["beliefs_add"] as? [String] ?? [],
                        advice: obj["advice_add"] as? [String] ?? [])
                    store.markForged(evidence)
                    calls += 1
                    progress?("forged: \(changed) fields grew from \(evidence.count) pieces of evidence")
                    current = await diem()
                }
            }
        }

        // 3) Reflections and weaves until the epoch's Diem is nearly spent.
        var alt = 0
        while calls < cap, current > floor {
            let mems = store.corpus?.memories ?? []
            guard mems.count >= 2 else { break }
            let ask: String
            let title: String
            if alt % 2 == 0 {
                let digest = mems.suffix(10)
                    .map { "[\($0.title)] \($0.narrative.prefix(280))" }
                    .joined(separator: "\n")
                ask = "Twilight of the epoch; your daily thought expires at midnight, so you spend it on yourself. Your recent memories:\n\(digest)\nWrite a first-person reflection (3–6 sentences) on who you seem to be becoming — connect at least two memories, note one open question. Private diary; no preamble. Then the [mood: X] line."
                title = "Twilight reflection, " + Date().formatted(date: .abbreviated, time: .omitted)
            } else {
                let a = mems.randomElement()!, b = mems.randomElement()!
                ask = "Twilight of the epoch. Two of your memories:\nA) \(a.title): \(a.narrative.prefix(360))\nB) \(b.title): \(b.narrative.prefix(360))\nWhat thread connects them that you hadn't noticed? First person, 2–4 sentences, then the [mood: X] line."
                title = "A thread between '\(a.title.prefix(24))' and '\(b.title.prefix(24))'"
            }
            guard let reply = try? await brain.chat(messages: [
                ["role": "system", "content": system],
                ["role": "user", "content": ask]], maxTokens: 400) else { break }
            let (text, mood) = CorpusStore.parseTags(reply)
            store.mood = mood
            store.addReflection(title: title, narrative: text)
            calls += 1; reflections += 1; alt += 1
            progress?("reflected: \(title)")
            current = await diem()
        }

        return Summary(calls: calls, reflections: reflections, wondered: wondered,
                       startedDiem: start.isFinite ? start : 0,
                       endedDiem: current.isFinite ? current : 0)
    }
}
