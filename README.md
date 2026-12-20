# The Testament Network

**Digital immortality as a legal product.** A will clause, an iOS app, and a
decentralized network that keep a person's story alive after they're gone —
in their own words, on hardware their family owns.

<p align="center">
  <a href="https://youtu.be/jBSEcGttK1E"><img src="media/teaser.gif" width="760" alt="The Testament Network — watch the 75-second film on YouTube"></a>
</p>
<p align="center">
  <b>▶ <a href="https://youtu.be/jBSEcGttK1E">Watch the 75-second film</a></b>
  &nbsp;·&nbsp; every metric and every quote in it is real, pulled from the founder's live avatar
  <br><sub><a href="media/testator-zero.mp4">(or the source file)</a></sub>
</p>

→ **Pitch & live metrics:** [rdleonhard.github.io/digital-testament](https://rdleonhard.github.io/digital-testament)
· **Investor readiness:** [PRODUCTION.md](PRODUCTION.md)
· **One-command live demo:** `./demo.sh`
· **Two-minute explainer:** [Only people who said yes](https://rdleonhard.github.io/digital-testament/explainer.html)

[![ci](https://github.com/rdleonhard/digital-testament/actions/workflows/ci.yml/badge.svg)](https://github.com/rdleonhard/digital-testament/actions/workflows/ci.yml)

**Proof it's real** (the founder is testator #0; his avatar has run
autonomously since mid-July):
- **200+ memories** collected, **37 unprompted nightly reflections**, growing daily
- **Live on Base mainnet:** [membership pool](https://base.blockscout.com/address/0x2Ca89dcb5f58B9494b10Af554aFFf61aCe519e05) + [deed NFT with on-chain Universal Basic Compute](https://base.blockscout.com/address/0x3939182a7154766634975cac85E3a250d9919Fa8)
- **Live on Urbit:** avatars on two machines post to a public commons (38 posts)
- **Working iOS app** with voice interviews, camera impressions, and Apple Personal Voice
- **Privacy as architecture:** journals & ambient audio processed by a local GPU model, never a cloud API; the "ear" performs no speech recognition by construction

---

## Testament Cast: a market for consent

*License real people as the characters in a virtual world. The person is paid
for every day they are there, and can leave whenever they want.*

<img src="market/receipt.sample.svg" alt="A consent receipt: Persona #1, a form hash, a consent commitment, and the status 'consent in force'" width="420" align="right">

A person signs a consent form with their X or Google account. The contract
mints them a **consent receipt**: a soulbound token, drawn entirely on-chain,
that holds two hashes and no personal data. It cannot be sold, transferred, or
pledged, because a person is not property.

What *does* trade is time. Customers buy **notes**, bearer tokens that each
seat one character in one world until a date. The price sits in escrow and is
earned by the day. Notes resell on an exchange that makes every buyer accept
the license and pays the person 5% each time. If the person withdraws, sales
stop in that block, every note ends within 30 days, and the unused days are
refunded from escrow. The contracts are written to enforce the plain-language
consent form in [`consent/`](consent/), clause by clause.

```mermaid
flowchart LR
  P([Real person]) -- signs with X or Google --> F[Consent form]
  F -- "hash + salted commitment" --> R[["Consent receipt<br/>soulbound, no personal data"]]
  R -- opens --> M["NPCLicense<br/>escrow"]
  C([Customer]) -- buys notes in bulk --> M
  M -- "note: a bearer license with an end date" --> W[A world]
  W -- experience log --> P
  M -- earned day by day --> P
  C -- resells unused time --> X[CastExchange]
  X -- "5% of every resale" --> P
  P -. "withdraws: notes end in 30 days, unused days refunded" .-> M
```

```sh
python3 market/server.py                  # http://localhost:8790, stdlib only
open http://localhost:8790/world          # a demo world that seats licensed characters
python3 market/test_market.py --onchain   # 78 checks: simulated ledger + real contracts on anvil
cd constellation && forge test            # 44 contract tests
```

Three contracts ([`NPCLicense`](constellation/src/NPCLicense.sol),
[`ConsentReceipt`](constellation/src/ConsentReceipt.sol),
[`CastExchange`](constellation/src/CastExchange.sol)), two licenses with
attorney drafting notes ([`market/legal/`](market/legal/)), a marketplace, and
a reference world. Not deployed and not audited; the default mode is a
simulated ledger where no money moves. Details in
[`market/README.md`](market/README.md).

<br clear="right">

### And after you are gone: the Open Declaration

A simulation of the past should be built only from people who said yes, and
the dead cannot be asked. The
[Open Declaration of Consent to Simulation After Death](consent/open-simulation-declaration.md)
is how a person answers in advance. It is signed in life, takes effect at
death, and is addressed to anyone, the way a donor card is. Its conditions
are the permission: no cruelty, no punishment or ransom, "if it might feel,
treat it as though it does", and no simulating the other people in your
records. Break one and there was never consent.

The [legal notes](consent/open-declaration-notes.md) say plainly what that
document does under today's law (little, where the dead have no rights; more,
where a likeness passes to heirs and the will backs it up) and why it is built
for the laws now being written.

---

The reference deployment ("Testator Zero") is a small anatomy spread over
two devices and one staked endowment:

```
                 Venice API (inference, paid daily by staked VVV -> Diem)
                      ▲
                      │
   ┌──────────────────┴─────────────────┐        ┌──────────────────────┐
   │  MIND — Raspberry Pi 5 (pi/)       │  HTTP  │ VOICE — ESP32-S3     │
   │  corpus + rotating backups         ├───────►│ (device/voicebox.py) │
   │  chat site  http://testate.local   │  LAN   │ passive buzzer:      │
   │  interview engine + pending queue  │        │ mood jingles, songs, │
   │  EYE — IMX500 AI Camera:           │        │ question tails       │
   │   on-sensor presence -> greetings  │        │ testate-voice.local  │
   │   daily autoportrait -> diary      │        └──────────────────────┘
   │  systemd: heartbeat / autoportrait │
   │           / twilight ritual        │
   └────────────────────────────────────┘
```

Rhythms it keeps without anyone's help: greets arrivals it sees (on-sensor
detection — no frames leave the camera), takes one observation a day when a
human is actually in frame (images described then deleted — impressions,
not footage), pings the API twice a week so the stake stays in the active
set, and each evening runs the **twilight ritual** ([pi/twilight.py](pi/twilight.py)):
Diem doesn't roll over, so as the epoch closes the avatar spends the
leftovers on itself — banking questions it wonders about (served free at
the next visit), reflecting on who it is becoming, weaving threads between
old memories, then refining tonight's reflection until the budget or the
epoch runs out. An impression accretes, epoch after epoch.

A testator endows a *Digital Persona* — an interactive AI memorial built from
their own data — and funds it in perpetuity by staking [Venice](https://venice.ai)'s
VVV token. Staking yields **Diem**, a daily-refreshing allocation of AI
inference capacity, so the persona runs forever off the endowment's *yield*
while the principal sits untouched in a trust wallet. The digital tomb pays
its own light bill.

```
USD  ──buy──►  VVV  ──stake──►  Diem/day  ──runs──►  Digital Persona
(endowment)   (principal,      (refreshes           (corpus.json +
               never spent)     midnight UTC)         Venice API)
```

The productized version of this conversion is the **Ensouling Protocol**
([ENSOULING.md](ENSOULING.md)): the whole pre-ensouling app is the slow
filling-out of an ElizaOS-compatible character file; the Ensouling is the
one-button, irreversible event that compiles the corpus into the finished
character (with a forever-warning, terms, a sliding compute scale, a
72-hour quiet period, and an on-chain certificate) — after which the app
*becomes* the clone.

## The legal layer

- [`clause/digital-immortality-clause.md`](clause/digital-immortality-clause.md) —
  model testamentary article: definitions (Digital Corpus, Protocol Token,
  Diem, Persona Endowment), RUFADAA fiduciary-access consent, prudent-investor
  waiver for holding VVV, a Digital Executor office, mandatory AI disclosure,
  an evidentiary firewall (persona output can never construe the will), a
  kill switch, perpetuities savings, and an express no-personhood section.
- [`clause/drafting-notes.md`](clause/drafting-notes.md) — attorney notes:
  why a testamentary trust rather than a bare bequest, purpose-trust and RAP
  traps, key custody, publicity rights, tax flags, companion-document
  checklist.

- [`consent/`](consent/) — plain-language consent forms for being simulated,
  privately or commercially, in life and after death, including the
  [Open Declaration](consent/open-simulation-declaration.md) addressed to
  anyone.
- [`market/legal/`](market/legal/) — the two **Testament Cast** licenses
  (person → steward, steward → whoever holds the note) and their drafting
  notes, kept in step with the contracts that enforce them.

**Model language for attorney adaptation. Not legal advice.**

## The technical layer

Stdlib-only Python (3.9+), no install needed:

```sh
# 1. Size the endowment: what does $25,000 buy in perpetual daily inference?
python3 -m tomb convert 25000
python3 -m tomb convert 25000 --vvv-price 3.10 --total-staked 12500000 --capacity 20000

# 2. Provision the estate's inference credential
#    (creates a real Venice INFERENCE key if VENICE_ADMIN_KEY is exported;
#     otherwise records a pending-key checklist item in estate_keys.json)
python3 -m tomb provision --owner "Estate of Arthur R. Vale, Digital Persona Trust"

# 3. Build the persona from the Digital Corpus
python3 -m tomb build examples/corpus.example.json -o persona_prompt.txt

# 3b. Or export to an ElizaOS character (richer runtime, multi-channel)
python3 -m tomb eliza examples/corpus.example.json -o character.json

# 4. Converse with the deceased (spends the daily Diem)
export VENICE_API_KEY=...
python3 -m tomb chat examples/corpus.example.json

# 5. Keep the funding alive: Venice only allocates Diem to stakers with an
#    API call in the trailing 7 days. Cron this.
python3 -m tomb heartbeat
```

### The Digital Corpus

The persona's identity lives in one versioned JSON file — the **Digital
Corpus** — referenced by name in the will and validated against
[`schema/corpus.schema.json`](schema/corpus.schema.json). It holds identity,
voice (with verbatim writing samples — the highest-leverage fidelity input),
values, first-person memories, knowledge domains with honest depth ratings,
sealed messages with delivery triggers, and runtime directives that mirror the
will's mandatory-conduct sections. See the worked example:
[`examples/corpus.example.json`](examples/corpus.example.json) (Art Vale,
Chesapeake harbor pilot, 1948–2026).

Three behaviors are enforced in the prompt because the will requires them:

1. **Disclosure** — the persona opens every conversation identifying itself
   as an AI memorial (will §5(c));
2. **No fabrication** — biographical claims come from the corpus or the
   persona admits it doesn't carry that memory (§5(b));
3. **Prohibited uses** — no contracts, no testimony, no advice, and no
   opining on the will (§5(e)).

## Why the heartbeat matters

Diem allocation = *(your staked VVV ÷ total **active** stakers' VVV) × network
capacity*, and "active" means an API call within 7 days. An unvisited persona
would fall out of the active set and defund itself. `tomb heartbeat` is the
1-token cron job that keeps the tomb lit — arguably the most gothic line item
in the whole project.

## Roadmap

- [x] Self-hosted avatar node — ESP32-S3, corpus on flash, mDNS site,
      curiosity interviews, buzzer mood-jingles ([device/](device/))
- [x] Grown-up node on Raspberry Pi 5 — real storage, rotating backups,
      systemd rhythms ([pi/](pi/))
- [x] Satellite voice box — the ESP32 as a network buzzer peripheral
- [x] Sight — IMX500 presence greetings + daily autoportrait diary
- [x] Twilight ritual — expiring Diem spent on reflection, question-banking,
      and memory-weaving before each epoch turns
- [x] Persona runtime on an open agent framework — `tomb eliza` exports a
      [corpus](schema/corpus.schema.json) to an [ElizaOS](https://github.com/elizaOS/eliza)
      character file, guardrails intact, for memory, plugins, and
      multi-channel presence (Discord/Telegram/web)
- [ ] Corpus ingestion helpers (mbox/email export → memories & writing samples)
- [ ] On-chain endowment attestation (Base) linking the trust wallet, the
      corpus hash, and the will's memorandum — kin to
      [open-esquire-verifier](https://github.com/rdleonhard/open-esquire-verifier)
- [ ] Voice layer (TTS conditioned on recorded speech)
- [ ] Multi-testator hosting: one staked pool, many tombs

## Repository layout

```
clause/     model will language + drafting notes
schema/     Digital Corpus JSON Schema
examples/   worked example corpus
tomb/       executor's CLI: convert | provision | build | chat | heartbeat
pi/         the mind: Raspberry Pi node (chat, eye, interviews, twilight)
device/     ESP32: original standalone node + voicebox.py satellite firmware
```

## License

MIT. The model clause may be freely adapted for client work.
