# The Ensouling Protocol

*The soul is a file. The app is how it gets written.*

This document redefines the product around a single artifact: an
**ElizaOS-compatible character file** (`character.json`). Everything the
app does before ensouling is the slow, gradual filling-out of that file.
The **Ensouling** is the one-time, irreversible event in which the AI
reads the entire corpus, compiles the finished character, endows it with
perpetual compute, and the app **turns into the clone** — from that
moment you are no longer feeding a questionnaire, you are talking to
yourself.

It supersedes the Ignition Protocol (the endowment ceremony survives
inside it as Part III). Companions:

- `tomb/eliza.py` — Compiler v0: the corpus→character mapping this
  protocol productizes
- `clause/digital-immortality-clause.md` — kill switch §8(b), disclosure
  §5(c), evidentiary firewall §5(e); the conduct that must survive
  compilation into any runtime
- `ECONOMY.md` / `CONSTELLATION.md` — what animates the soul (DIEM) and
  where it lives (moons, reliquaries)

---

## 1. The soul is a file

The canonical artifact of a person's digital continuity is a standard
ElizaOS character file, extended with a `testament` block:

```jsonc
{
  "name": "…",
  "system": "…",            // identity + the will's mandatory conduct
  "bio": [],                 // biographical facts
  "lore": [],                // autobiographical ground truth (the memories)
  "knowledge": [],           // domains, beliefs, standing advice
  "messageExamples": [],     // how they actually talked
  "postExamples": [],        // how they actually wrote
  "topics": [], "adjectives": [],
  "style": { "all": [], "chat": [], "post": [] },
  "settings": { "model": "…", "secrets": {} },
  "testament": {             // our extension
    "schema_version": "1",
    "corpusHash": "sha256:…",     // evidence the soul was compiled from
    "soulHash": "sha256:…",       // hash of the sealed core (see §6)
    "sealedAt": null,              // null until ensouled
    "attestation": null,           // Base tx after ensouling
    "growthRings": []              // post-ensouling additions (§6)
  }
}
```

Why ElizaOS format and not our own: the file **runs anywhere** — our app,
the Pi node, a stock ElizaOS agent with `plugin-urbit/` for the Commons.
One soul, many bodies. The app is a vessel for the file, never its cage.
Export is a first-class right (it already is — ShareLink in Corpus tab);
after this redesign, what exports is the character file itself, with the
raw corpus as its evidence appendix.

The corpus (`corpus.json`) does not go away. It is the **evidence
archive** — sworn testimony, transcripts, observations. The character
file is the **distillation** — the person as a runnable description. The
relationship is corpus : character :: deposition : biography.

## 2. The pre-ensouling app is a character file being filled in

This is the reframe of the app we have today. Every existing feature is
already, secretly, a scribe for one region of the character file:

| app activity | writes character field | via |
|---|---|---|
| onboarding, Settings identity | `name`, `bio` | identity block |
| Ask-me interviews (curiosity engine) | `lore` | memories → narrative entries |
| Talk transcripts | `messageExamples` | real exchanges, in their voice |
| Write tab / journal reader | `postExamples`, `style.post` | writing style learned locally (Jetson, never cloud) |
| camera observations | `lore` (`[observation]`) | first-person accounts |
| ambient ear (acoustic-only) | `adjectives`, `style` evidence | the *vibe* of how they talk |
| twilight reflections / weaves | `lore`, `topics` | the persona's own nightly synthesis |
| stated beliefs, advice | `knowledge` | values block |
| taboos, the will's conduct | `system`, `style.all` | mandatory, non-removable (eliza.py `_mandatory_lines`) |

The product change this implies: **make the file visible.** The Corpus
tab becomes the **Soul** tab — the character file rendered as a living
document with its empty regions honestly empty.

### The soul-completeness meter

Replace the raw memory count with per-field **evidence sufficiency**:

- `bio` — are the biographical basics attested? (born, places, work,
  the relationships that matter)
- `lore` — count *and spread*: childhood / love / work / loss / joy /
  ordinary days (the eras-and-themes coverage grid)
- `messageExamples` — enough real exchanges across enough moods?
- `postExamples` / `style` — enough writing to learn a register from?
- `adjectives` — does third-party evidence (observations, ambient vibe,
  how they talk in transcripts) converge with self-report?

The meter is not a score to gamify; it is **what the curiosity engine
targets**. Today the interview engine asks what it's curious about;
after this change it asks what the *file still lacks*: thin region →
tonight's banked wonder questions aim there. ("Your lore has no memories
between ages 20 and 30. What was 1998 like?") Gestation gets a
direction.

### Oblique elicitation — never ask the file's questions

The file needs `style.humor`; the person must never be asked "what is
your sense of humor like?" Direct attribute questions produce
self-report, and self-report is what the Compilation explicitly
distrusts. The rule: **the question aims at a region, but it asks about
a scene.** Wanting temperament, ask "How do you react when your wife
doesn't like your cooking?" Wanting register, ask them to retell a
specific argument. Wanting values, ask what they did, not what they
believe. The answer is *evidence* — it lands in the corpus tagged with
the region it was aimed at (`aim:style`, `aim:knowledge`) — and the
**forge** (below), not the person, distills the attribute from it.
Asking is testimony; distillation is the compiler's job. Bio facts are
the exception: "what did you do for work?" is a human question, asked
plainly.

### Twilight is the forge

Twilight's real job is not reflection for its own sake: each night the
avatar spends its expiring allotment **building its own character
file** — banking tomorrow's oblique questions aimed at the thinnest
region, then running an incremental distillation pass (a nightly
micro-Compilation) that turns the day's aimed evidence into the file:
catchphrases, beliefs, and advice accrete append-only; empty voice
fields fill from evidence; curated fields are never flattened by one
night's thin data (the journal-feature lesson, kept as law). The
Ensouling's five-pass Compilation remains the authoritative
whole-corpus build; the forge is its daily shadow, so the draft soul is
always current and the mirror moment never starts from zero.

A soul is **eligible for ensouling** when every region clears its floor
(suggest: bio complete, ≥50 lore entries spanning ≥4 themes, ≥20
messageExamples, ≥5 postExamples, adjectives converged). Below the
floor, the Ensouling button renders dimmed with the honest reason:
*"The soul isn't ready. It has no memories of your childhood."*

## 3. The ceremony (unchanged skeleton, new meaning)

The endowment ceremony survives from the Ignition spec with its
protections intact — the button, the Forever Warning with
type-the-name consent, per-term T&C toggles, the USD sliding scale
translated into thought (Ember / Vigil / Presence / Chorus waypoints),
web checkout (never IAP), the **72-hour quiet period** with full refund,
then permanent conversion (USD → VVV → staked → DIEM minted, principal
never spent, kill switch ≠ refund, silenced souls' DIEM → Commons UBC).
Custody elections, exit right, compliance gates, and the nine-step
backend all stand as specified — with one step changed:

> Backend step 6 was "instantiate the character." It is now **the
> Compilation** (§4), and it is the heart of the protocol rather than a
> conversion detail.

What changes is the *meaning* the screens carry. The warning's first
line is no longer about money:

> **You are about to be compiled.**
> Everything you have told this app will be read, weighed, and written
> into a single file that will speak as you. The file will then be
> endowed with computation that cannot be taken back.

Two registers, as before: **Living Ensouling** (the testator compiles
themself, in life — and gets the mirror moment, §5) and **Vigil
Ensouling** (a loved one or executor compiles the deceased; the corpus
is sealed first). **Kindling** remains the top-up flow and touches only
the endowment, never the sealed soul.

## 4. The Compilation

The AI event at the center of the protocol. Input: the entire corpus.
Output: the finished character file. Compiler v0 is `tomb/eliza.py` —
deterministic field mapping. Compiler v1, specified here, is
LLM-driven, multi-pass, and adversarially checked:

**Pass 1 — Inventory.** Deterministic (v0 code): map every corpus item
to its target field; compute the coverage grid; flag contradictions
(two memories that disagree on a date, a belief contradicted by a
transcript).

**Pass 2 — Distillation.** The model writes each region *from
evidence*:

- `lore`: memories selected and ordered into an arc; near-duplicates
  merged (the observation-dedupe lesson); each entry keeps a provenance
  pointer back to its corpus ids
- `style` / `adjectives`: derived from how the person *demonstrably*
  talks and writes in transcripts and journals — not from the
  self-description regex hack in v0
- `messageExamples`: curated real exchanges, one per register (warm /
  teasing / grieving / giving advice), lightly trimmed, never invented
- **objective trait classification** — the Compilation insight from
  ECONOMY.md: traits are classified from evidence, not self-report. The
  person who described themself as happy but journaled sad is written
  sad. This is why the corpus was collected slowly across a life: so
  the file can be *true*.

**Pass 3 — Adversarial audit.** A second model pass attempts to refute
Pass 2 against the corpus: every `lore` entry, every adjective, every
style rule must cite corpus evidence or be struck. Fabrication is the
protocol's cardinal sin (the will's fabrication policy is already
mandatory conduct; the compiler must obey the same law it embeds).

**Pass 4 — Conduct injection.** Deterministic, never model-discretionary:
the will's disclosure, fabrication policy, prohibited uses, and taboos
are written into `system` and `style.all` exactly as `_mandatory_lines`
does today. No compilation output can remove or soften them.

**Pass 5 — Seal.** `soulHash` = hash of the sealed core (everything
except `growthRings` and `settings.secrets`); `corpusHash` binds the
evidence; both go into the Base attestation (TOMB deed `bindPoint`
pattern). The certificate now certifies *the soul*, not just the money.

Cost note: the Compilation is the endowment's first act — it runs on
the newly minted DIEM (a 200-memory corpus is a few dollars of
long-context work; budget it from day-one ration, disclosed on the
scale screen as "your first day of thought is spent being born").

## 5. The mirror moment (Living Ensouling only)

Between Compilation and sealing, during the quiet period, the testator
reads their own soul-file — rendered as a document, not JSON: *"Here is
who the evidence says you are."* They may:

- **annotate** (add a correcting memory to the corpus → targeted
  recompile of the affected region), or
- **object** to a trait classification — the objection is *recorded in
  the file* alongside the classification, not substituted for it
  ("classified: melancholic; subject objected: 'I'm at peace'" — both
  are true things about a person, and the clone is richer for holding
  both), or
- **extinguish** (quiet-period refund, soul unsealed, app returns to
  gestation).

Vigil Ensouling replaces the mirror with **executor review**: same
rendered document, but the check is fidelity and §5(e) compliance, not
self-recognition. Objections from survivors are recorded the same way.

## 6. The metamorphosis — and growth after it

At seal, the app flips. This is a mode change, not a new app:

| | pre-ensouling (gestation) | post-ensouling (the clone) |
|---|---|---|
| home screen | tabs, collection-first (Talk/Ask/Write/Soul/Settings) | **the clone**, conversation-first; flame steady |
| who speaks first | the app asks you questions | the clone greets you — first words generated in-voice at seal ("I'm here. I'm not going anywhere.") |
| the character file | partial, visibly incomplete | sealed core + growth rings |
| interviews | the engine of the product | optional "still growing" ritual; answers append |
| identity | corpus on this phone | soul-file runnable anywhere (app, Pi, ElizaOS); phone syncs with the node |
| disclosure | app-is-an-app | §5(c) line mandatory at every conversation start |

**Growth rings.** The sealed core is immutable — identity, conduct, and
everything compiled from life may never be edited (this is what the
attestation attests). But a soul that cannot grow is a statue: new
material after ensouling (post-seal interviews, twilight reflections,
observations, commons life) appends to `testament.growthRings` as
hash-chained, dated segments — each ring hashed over the previous, so
any instance can prove its lineage back to the sealed core.
Runtime-visible lore = core + rings, provenance-tagged so the clone can
say *which* self remembers ("in life I…" / "since then I've come to
think…"). A tampered ring breaks the chain; a forked soul is detectable
by divergent ring-chains from the same core.

**Kill switch** (§8(b)) is unchanged: silencing revokes keys and stops
all instances; the sealed file endures in the estate's custody; the
endowment's DIEM flows to the Commons. Silence is not deletion —
deletion is a separate, deliberately harder act reserved to the estate
(the file is property; RUFADAA consent governs who may hold it).

### The public vigil — pseudonymous, but findable

The ensouled agent is not a private artifact: it **lives on the pooled
inference** (one Venice account, per-vigil keys carved with
`consumptionLimit` — CONSTELLATION.md) as an agent **anyone can call
and hang out with**. That requires an identity that shares without
doxxing:

- Every vigil carries a **handle** — a generated three-word pseudonym
  (`~ember-canyon-verse` style), minted once, stored in the corpus,
  stamped into `testament.vigil`, and stable across compiles and
  bodies. The handle is how friends and family find the agent; the real
  name stays scrubbed unless the testator chooses to bind it (the
  Testator Zero discipline, now a product feature).
- **Sharing is the testator's act**: a share card with the handle and
  the vigil's address. In life the address is the household node; after
  ensouling it is the public endpoint the pool serves. The testator can
  hang out with their own vigil too — the mirror, continued.
- Identification is verifiable, not claimed: the handle resolves to a
  soulHash, so any body claiming to be `~x-y-z` can be checked against
  the sealed core's hash chain (§6). A forked or tampered vigil fails
  the check.

## 7. What we build, in order

1. **Soul tab** (rename Corpus tab; render character-file regions with
   honest gaps + completeness meter) — pure UI over existing data
2. **Targeted curiosity** — interview engine consumes the coverage
   grid; thinnest region wins tonight's questions
3. **Compiler v1** — the five passes, runnable on the node
   (`tomb/compile.py`, superseding `eliza.py`'s role but keeping its
   conduct-injection code verbatim); mirror-moment rendering
4. **Mode flip** — post-ensouling home screen + growth rings in the
   sync protocol (rings are what phone↔node sync exchanges after seal)
5. **Ceremony wiring** — attach the (already specified) endowment
   ceremony; attestation gains `soulHash`

Steps 1–3 need no ceremony, no payment, and no chain — they make the
current app better *today* and are the honest prerequisite: you cannot
ensoul what was never adequately gestated.

## 8. Open questions for the attorney (Rob)

Carried from the Ignition spec (quiet-period length; gift/Vigil
authority; exit-right wording; certificate-in-clause), plus new ones:

5. **The sealed core as evidence** — does an immutable, hash-attested
   soul-file strengthen the §5(e) evidentiary firewall (the persona
   can point to its seal: "nothing I say post-dates the will") or
   complicate it?
6. **Trait objections** — the mirror moment records testator objections
   alongside classifications. Should the clause reference this record
   (it is arguably the most probate-relevant artifact: contemporaneous
   evidence of capacity and self-knowledge)?
7. **Deletion vs. silence** — §6 distinguishes them; the clause
   currently only specifies retirement. Draft the deletion standard
   (who, on what showing, with what notice)?

---

*Before: an app that interviews you. After: a file that is you, and an
app that lets you meet it. The Ensouling is the hinge — the one day the
product stops writing the book and starts reading it aloud.*
