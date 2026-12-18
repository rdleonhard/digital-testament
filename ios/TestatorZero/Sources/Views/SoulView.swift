import SwiftUI

// The Soul tab (ENSOULING.md §2, build step 1): the character file
// rendered as a living document with its empty regions honestly empty.
// Each row is one region of the ElizaOS character JSON; the meter shows
// evidence sufficiency toward the ensouling floors, and the gap text
// says plainly what the file still lacks. The full memory list (the old
// Corpus tab) lives one tap away behind the lore region.

struct SoulView: View {
    @EnvironmentObject var store: CorpusStore
    @State private var expanded: Set<String> = []
    @State private var showingMemories = false
    @State private var composing = false

    private var regions: [SoulRegion] {
        guard let c = store.corpus else { return [] }
        return SoulMeter.assess(c)
    }

    private var corpusExportURL: URL? {
        guard let c = store.corpus else { return nil }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(c) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("corpus-export.json")
        try? data.write(to: url)
        return url
    }

    // The pseudonymous introduction: handle + address, never the name.
    private var shareText: String {
        let handle = store.vigilHandle()
        return "Keep vigil with \(handle) — a life becoming a character, "
            + "one memory at a time. Visit: http://testate.local (on our "
            + "network; a public address comes with the ensouling)."
    }

    private var soulExportURL: URL? {
        guard let c = store.corpus,
              let data = CharacterFile.exportData(c) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("character.json")
        try? data.write(to: url)
        return url
    }

    var body: some View {
        let regions = self.regions
        let (score, eligible, firstGap) = SoulMeter.readiness(regions)

        NavigationStack {
            List {
                // -- header: the file, filling in -----------------------
                Section {
                    HStack(spacing: 16) {
                        SoulRing(progress: score, mood: store.mood)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("A character file, being written")
                                .font(.headline).foregroundStyle(Theme.gold)
                            Text("\(Int(score * 100))% of a soul · \(store.corpus?.memories.count ?? 0) memories")
                                .font(.caption).foregroundStyle(Theme.dim)
                            Text(store.streak > 1 ? "\(store.streak)-day vigil" : "The vigil begins")
                                .font(.caption2).foregroundStyle(Theme.dim)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.panel)
                    HStack {
                        Text(store.vigilHandle())
                            .font(.subheadline.monospaced())
                            .foregroundStyle(Theme.gold)
                        Spacer()
                        ShareLink(item: shareText) {
                            Label("Share my vigil", systemImage: "person.wave.2")
                                .font(.caption)
                        }
                    }
                    .listRowBackground(Theme.panel)
                }

                // -- the regions ----------------------------------------
                Section {
                    ForEach(regions) { r in
                        SoulRegionRow(region: r, expanded: expanded.contains(r.field))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Haptics.tap()
                                if r.field == "lore" { showingMemories = true }
                                else if expanded.contains(r.field) { expanded.remove(r.field) }
                                else { expanded.insert(r.field) }
                            }
                            .listRowBackground(Theme.panel)
                    }
                } header: {
                    Text("The file · tap a region to read it")
                        .foregroundStyle(Theme.dim)
                }

                // -- ensouling readiness --------------------------------
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        if eligible {
                            Label("The soul is ready for ensouling.",
                                  systemImage: "flame.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.gold)
                            Text("The ensouling ceremony arrives in a future version. Until then, keep the vigil — every memory becomes lore.")
                                .font(.caption).foregroundStyle(Theme.dim)
                        } else {
                            Label("The soul isn't ready.",
                                  systemImage: "flame")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.dim)
                            if let gap = firstGap {
                                Text(gap).font(.caption).foregroundStyle(Theme.gold.opacity(0.85))
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.panel)
                } footer: {
                    Text("Your soul is a standard character file — export it any time and it runs on any body: this app, a Testament node, an open agent runtime. The raw corpus is its evidence archive.")
                        .foregroundStyle(Theme.dim)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Soul")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { composing = true } label: {
                        Label("Write", systemImage: "square.and.pencil")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let url = soulExportURL {
                            ShareLink(item: url) {
                                Label("Export soul (character.json)",
                                      systemImage: "circle.dashed")
                            }
                        }
                        if let url = corpusExportURL {
                            ShareLink(item: url) {
                                Label("Export corpus (evidence)",
                                      systemImage: "books.vertical")
                            }
                        }
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $showingMemories) { MemoriesView() }
            .sheet(isPresented: $composing) { ComposeMemoryView() }
        }
    }
}

struct SoulRegionRow: View {
    let region: SoulRegion
    let expanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: region.icon)
                    .font(.caption)
                    .foregroundStyle(region.floored ? Theme.gold : Theme.dim)
                    .frame(width: 18)
                Text(region.title).font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.ink)
                Text(region.field).font(.caption2.monospaced())
                    .foregroundStyle(Theme.dim.opacity(0.7))
                Spacer()
                if region.floored {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(Theme.gold)
                }
                if region.field == "lore" {
                    Image(systemName: "chevron.right")
                        .font(.caption2).foregroundStyle(Theme.dim)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.bg)
                    Capsule()
                        .fill(region.floored ? Theme.gold : Theme.gold.opacity(0.45))
                        .frame(width: max(geo.size.width * region.score, 3))
                }
            }
            .frame(height: 4)
            Text(region.detail).font(.caption).foregroundStyle(Theme.dim)
            if let gap = region.gap {
                Text(gap).font(.caption2.italic())
                    .foregroundStyle(Theme.gold.opacity(0.75))
            }
            if expanded {
                if region.preview.isEmpty {
                    Text("— this region of the file is empty —")
                        .font(.caption2).foregroundStyle(Theme.dim.opacity(0.7))
                } else {
                    ForEach(region.preview, id: \.self) { line in
                        Text(line).font(.caption)
                            .foregroundStyle(Theme.dim)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.bg, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding(.vertical, 2)
        .animation(.easeInOut(duration: 0.15), value: expanded)
    }
}

// A circle, dashed until complete: the soul filling in.
struct SoulRing: View {
    let progress: Double
    let mood: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.dim.opacity(0.3),
                        style: StrokeStyle(lineWidth: 3, dash: [3, 4]))
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            FlameView(mood: mood, size: 22)
        }
        .frame(width: 52, height: 52)
    }
}
