import StoreKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var subs: SubscriptionManager
    @EnvironmentObject var voice: VoiceManager
    @EnvironmentObject var store: CorpusStore
    @State private var showPaywall = false
    @State private var twilightRunning = false
    @State private var twilightLog = ""
    @State private var syncing = false
    @State private var syncLog = ""

    private var status: String {
        if settings.useLocalBrain { return "Thinking on the household brain — free, private, off-grid." }
        if settings.usingOwnKey { return "Using your own Venice key — free, unlimited." }
        if subs.subscribed { return "Remembrance active — using our inference." }
        return "No inference yet. Turn on the local brain, add a key (free), or subscribe."
    }

    private var hasBrain: Bool {
        settings.useLocalBrain || settings.usingOwnKey || subs.subscribed
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(status).foregroundStyle(hasBrain ? Theme.gold : Theme.dim)
                        .font(.subheadline)
                } header: { Text("Inference") }

                Section {
                    Toggle("Think on the household brain", isOn: $settings.useLocalBrain)
                        .tint(Theme.gold)
                    if settings.useLocalBrain {
                        TextField("http://192.168.1.174:11434", text: $settings.localBrainURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .foregroundStyle(Theme.ink)
                    }
                } header: {
                    Text("Local brain (your own GPU)")
                } footer: {
                    Text("Your reliquary's GPU on your own network. Free, private — nothing leaves the house — and it keeps thinking when Venice is offline. Slower than the cloud: a reply takes a minute, like a letter, not a text.")
                }

                Section {
                    SecureField("vk-... paste your Venice API key", text: $settings.customKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(Theme.ink)
                    if settings.usingOwnKey {
                        Button("Clear key", role: .destructive) { settings.customKey = "" }
                    }
                } header: {
                    Text("Bring your own key (free)")
                } footer: {
                    Text("With your own Venice key the app is free — your avatar thinks on your dime, and nothing is billed by us. Get one at venice.ai.")
                }

                Section {
                    if subs.subscribed {
                        Label("Remembrance active", systemImage: "checkmark.seal")
                            .foregroundStyle(Theme.gold)
                        Button("Manage subscription") {
                            Task { await subs.restore() }
                        }
                    } else {
                        Button("See Remembrance plans") { showPaywall = true }
                            .foregroundStyle(Theme.gold)
                    }
                    Button("Restore purchases") { Task { await subs.restore() } }
                        .font(.footnote).foregroundStyle(Theme.dim)
                } header: {
                    Text("Or use our inference (subscription)")
                } footer: {
                    Text("Prefer not to manage a key? Remembrance runs your avatar on our private inference. Either way, your corpus is yours and exports free.")
                }

                Section {
                    if settings.useLocalBrain || settings.usingOwnKey {
                        Toggle("Reflect near each epoch's end", isOn: $settings.autoTwilight)
                            .tint(Theme.gold)
                        Button {
                            Task { await runTwilight() }
                        } label: {
                            HStack {
                                Label(twilightRunning ? "reflecting…" : "Reflect now",
                                      systemImage: "moon.stars")
                                if twilightRunning { Spacer(); ProgressView().tint(Theme.gold) }
                            }
                        }
                        .disabled(twilightRunning)
                        .foregroundStyle(Theme.gold)
                        if !twilightLog.isEmpty {
                            Text(twilightLog).font(.caption).foregroundStyle(Theme.dim)
                        }
                    } else {
                        Text("Twilight reflections run on your own Venice key — add one above to let your avatar spend its expiring daily allocation on thinking about itself.")
                            .font(.footnote).foregroundStyle(Theme.dim)
                    }
                } header: {
                    Text("Twilight")
                } footer: {
                    Text("Diem doesn't roll over. As the daily epoch closes, your avatar spends what's left on reflections, memory-weaves, and questions it banks for you — an impression that accretes, epoch after epoch.")
                }

                Section {
                    TextField("http://testate.local", text: $settings.nodeURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(Theme.ink)
                    Button {
                        Task { await syncFromNode() }
                    } label: {
                        HStack {
                            Label(syncing ? "syncing…" : "Sync from my node",
                                  systemImage: "arrow.triangle.2.circlepath")
                            if syncing { Spacer(); ProgressView().tint(Theme.gold) }
                        }
                    }
                    .disabled(syncing)
                    .foregroundStyle(Theme.gold)
                    if !syncLog.isEmpty {
                        Text(syncLog).font(.caption).foregroundStyle(Theme.dim)
                    }
                } header: {
                    Text("The node")
                } footer: {
                    Text("Two-way: pulls everything your self-hosted avatar has lived into this phone, and pushes what you've told the phone back to the node — so a memory dictated anywhere reaches the twilight reflections at home. One soul, many bodies, no body authoritative.")
                }

                Section {
                    Toggle("Daily ritual", isOn: $settings.dailyRitual)
                        .tint(Theme.gold)
                        .onChange(of: settings.dailyRitual) { _, on in
                            Task {
                                if on, await NotificationManager.requestAuth() {
                                    refreshRitual()
                                } else if !on {
                                    NotificationManager.cancel()
                                }
                            }
                        }
                    if settings.dailyRitual {
                        Picker("At", selection: $settings.ritualHour) {
                            ForEach(5 ..< 23, id: \.self) { h in
                                Text(String(format: "%d:00", h)).tag(h)
                            }
                        }
                        .onChange(of: settings.ritualHour) { refreshRitual() }
                    }
                } header: {
                    Text("The daily ritual")
                } footer: {
                    Text("Once a day, your avatar reaches out — with a question it banked at twilight when it has one. One memory a day tends the flame.")
                }

                Section {
                    Toggle("Speak replies aloud", isOn: $settings.speakReplies)
                        .tint(Theme.gold)
                    HStack {
                        Text("Personal Voice")
                        Spacer()
                        Text(voice.personalVoiceReady ? "ready" : "not set up")
                            .foregroundStyle(Theme.dim)
                    }
                } header: {
                    Text("Voice")
                } footer: {
                    Text("Record a Personal Voice in Settings → Accessibility → Personal Voice, and your avatar will speak in your own voice — cloned on-device by Apple.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Settings")
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .onAppear { voice.requestPermissions() }
        }
    }

    private func syncFromNode() async {
        syncing = true
        defer { syncing = false }
        syncLog = "reaching the node…"
        let base = settings.nodeURL.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: base + "/corpus") else {
            syncLog = "bad node URL"; return
        }
        do {
            // pull: everything the node has lived
            var req = URLRequest(url: url); req.timeoutInterval = 20
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let raw = try JSONSerialization.jsonObject(with: data)
                    as? [String: Any] else {
                syncLog = "that didn't look like a corpus"; return
            }
            let nodeTitles = Set(((raw["memories"] as? [[String: Any]]) ?? [])
                .compactMap { $0["title"] as? String })
            let (added, pend, _) = store.mergeFromNode(raw)

            // push: everything only this phone has lived
            var pushed = 0
            let mine = (store.corpus?.memories ?? [])
                .filter { !nodeTitles.contains($0.title) }
            if !mine.isEmpty, let syncURL = URL(string: base + "/sync") {
                let payload: [String: Any] = ["memories": mine.map {
                    ["title": $0.title, "narrative": $0.narrative, "tags": $0.tags]
                }]
                var push = URLRequest(url: syncURL)
                push.httpMethod = "POST"
                push.timeoutInterval = 20
                push.setValue("application/json", forHTTPHeaderField: "Content-Type")
                push.httpBody = try JSONSerialization.data(withJSONObject: payload)
                let (pdata, _) = try await URLSession.shared.data(for: push)
                pushed = ((try? JSONSerialization.jsonObject(with: pdata))
                    as? [String: Any])?["added"] as? Int ?? 0
            }
            let total = store.corpus?.memories.count ?? 0
            syncLog = added == 0 && pushed == 0 && pend == 0
                ? "already in sync — \(total) memories everywhere"
                : "pulled \(added) · pushed \(pushed) · \(pend) questions — \(total) memories, both bodies"
        } catch {
            syncLog = "node unreachable: \(error.localizedDescription)"
        }
    }

    private func refreshRitual() {
        guard settings.dailyRitual else { return }
        Task {
            await NudgeEngine.maybeRefill(store: store, settings: settings,
                                          subscribed: subs.subscribed)
            NudgeEngine.reschedule(
                settings: settings,
                name: store.corpus?.identity.preferred_name ?? "Your avatar")
        }
    }

    private func runTwilight() async {
        guard let brain = Brain.resolve(settings: settings,
                                        subscribed: subs.subscribed) else { return }
        // On Venice, twilight only ever spends the user's OWN key.
        if !brain.isLocal, !settings.usingOwnKey { return }
        twilightRunning = true
        twilightLog = brain.isLocal ? "waking the household brain…" : "reading the epoch…"
        let s = await TwilightEngine.run(store: store, brain: brain) { line in
            twilightLog = line
        }
        settings.lastTwilight = Date()
        twilightRunning = false
        twilightLog = brain.isLocal
            ? "\(s.reflections) reflections, \(s.wondered) questions banked — on your own silicon."
            : "Spent \(String(format: "%.2f", s.startedDiem - s.endedDiem)) Diem: \(s.reflections) reflections, \(s.wondered) questions banked."
    }
}
