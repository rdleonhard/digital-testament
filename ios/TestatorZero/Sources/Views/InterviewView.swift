import SwiftUI

// The curiosity engine, phone-native: the avatar asks one question about
// its own life; you answer by voice or keyboard; the answer becomes a
// memory in the corpus. Banked (pending) questions ask free.

struct InterviewView: View {
    @EnvironmentObject var store: CorpusStore
    @EnvironmentObject var voice: VoiceManager
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var subs: SubscriptionManager
    @State private var question: String?
    @State private var answer = ""
    @State private var busy = false
    @State private var committed: Int?
    @State private var target: CuriosityTarget?

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("THE INTERVIEW")
                    .font(.system(.subheadline, design: .monospaced))
                    .kerning(2).foregroundStyle(Theme.gold)
                Spacer()
                Text("\(store.corpus?.memories.count ?? 0) memories")
                    .font(.caption).foregroundStyle(Theme.dim)
            }
            .padding(.horizontal, 16).padding(.top, 12)

            // What the file is hunting right now (targeted curiosity).
            if let t = target, question != nil {
                HStack(spacing: 6) {
                    Image(systemName: "scope").font(.caption2)
                    Text("hungry for \(t.hunger)")
                        .font(.caption2.italic())
                    Text(t.field).font(.caption2.monospaced())
                        .foregroundStyle(Theme.dim.opacity(0.7))
                }
                .foregroundStyle(Theme.gold.opacity(0.8))
                .padding(.horizontal, 16)
            }

            Spacer()

            if let q = question {
                Text(q)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16)
                        .stroke(Theme.gold.opacity(0.4)))
                    .padding(.horizontal, 20)

                TextField("answer — this becomes a memory", text: $answer, axis: .vertical)
                    .lineLimit(2 ... 6)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 20)

                HStack(spacing: 16) {
                    Button {
                        if voice.listening { voice.stopListening() }
                        else { try? voice.startListening(context: "interview") }
                    } label: {
                        let on = voice.listening && voice.context == "interview"
                        Label(on ? "listening…" : "speak",
                              systemImage: on ? "mic.fill" : "mic")
                            .foregroundStyle(on ? .red : Theme.gold)
                    }
                    Button("Commit memory") { commit(q) }
                        .buttonStyle(.borderedProminent)
                        .disabled(answer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else if let n = committed {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 40)).foregroundStyle(Theme.gold)
                    Text("Memory #\(n) committed to the corpus.")
                        .foregroundStyle(Theme.ink)
                    Text("The gaps close a little.")
                        .font(.footnote).foregroundStyle(Theme.dim)
                }
            } else {
                VStack(spacing: 8) {
                    Text("The avatar is curious about the life it's inheriting.")
                        .foregroundStyle(Theme.dim)
                    if let c = store.corpus, let nudge = Curiosity.sideNudge(c) {
                        Text(nudge)
                            .font(.caption).foregroundStyle(Theme.dim.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                }
            }

            Spacer()

            Button {
                Task { await ask() }
            } label: {
                Label("Ask me something", systemImage: "questionmark.bubble")
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy)
            .padding(.horizontal, 20).padding(.bottom, 16)
        }
        .background(Theme.bg)
        .onChange(of: voice.transcript) {
            if voice.listening, voice.context == "interview" { answer = voice.transcript }
        }
        .onAppear {
            if store.justWoke {
                store.justWoke = false
                Task { await ask() }
            }
        }
    }

    private func ask() async {
        committed = nil
        if let banked = store.popPending() {
            question = banked.question
            target = nil   // banked questions predate targeting; plain memory
            store.mood = banked.mood
            if settings.speakReplies { voice.speak(banked.question) }
            return
        }
        guard let brain = Brain.resolve(settings: settings,
                                        subscribed: subs.subscribed) else {
            question = BrainError.unavailable.localizedDescription
            return
        }
        busy = true
        defer { busy = false }
        let t = store.corpus.map(Curiosity.target)
        target = t
        let recent = (store.corpus?.memories ?? [])
            .filter { $0.tags.contains("interview") }
            .suffix(10).map(\.title).joined(separator: "; ")
        let ask = "You feel a gap in your memory — the file that will one day be your soul is thin exactly here. \(t?.directive ?? "Ask your subject exactly ONE short, specific, warm question about their life.") \(Curiosity.obliqueRule) Keep it to ONE question. Not similar to: \(recent.isEmpty ? "(none yet)" : recent). Output only the question, then the [mood: X] line."
        do {
            let reply = try await brain.chat(messages: [
                ["role": "system", "content": store.systemPrompt()],
                ["role": "user", "content": ask],
            ], maxTokens: 120)
            let (q, mood) = CorpusStore.parseTags(reply)
            question = q
            store.mood = mood
            if settings.speakReplies { voice.speak(q) }
        } catch {
            question = nil
            committed = nil
        }
    }

    private func commit(_ q: String) {
        if voice.listening { voice.stopListening() }
        if let t = target {
            store.commitCuriosity(t, question: q, answer: answer)
        } else {
            store.addMemory(question: q, answer: answer)
        }
        committed = store.corpus?.memories.count
        question = nil
        answer = ""
        target = nil
    }
}
