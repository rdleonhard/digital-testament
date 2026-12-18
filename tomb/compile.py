"""Compiler v1 -- corpus.json -> character.json (ENSOULING.md section 4).

The five passes:

  1 Inventory    deterministic: map every memory to a region, compute the
                 theme-coverage grid and floors, flag contradictions
  2 Distillation model writes each region FROM EVIDENCE, in batches small
                 enough for a local 8B's context: lore selection+compression
                 (every entry cites its sources), style/adjectives from how
                 the person demonstrably talks, objective trait
                 classification (evidence over self-report), messageExamples
                 chosen by the model but copied VERBATIM from the corpus
  3 Audit        adversarial: every distilled claim is checked against the
                 full text of its cited sources; unsupported -> struck
  4 Conduct      deterministic, never model-discretionary: the will's
                 disclosure/fabrication/prohibitions/taboos injected via
                 eliza._mandatory_lines, exactly as the v0 exporter does
  5 Seal         soulHash + corpusHash over canonical JSON; sealedAt only
                 with --seal (a draft stays unsealed for the mirror moment)

Built for the local brain (ollama on the Jetson reliquary): chunked calls,
JSON response_format, reasoning off, and a resumable --workdir so a 30-60
minute compile survives interruption. Venice is optional and off by
default (the API is offline as of Aug 2026).

    tomb compile corpus.json -o character.json
    tomb compile corpus.json -o character.json --seal
"""

import argparse
import hashlib
import json
import re
import sys
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from .eliza import _mandatory_lines
from .persona import DEFAULT_DISCLOSURE, load_corpus

DEFAULT_URL = "http://192.168.1.174:11434/v1/chat/completions"
DEFAULT_MODEL = "granite4.1:8b-q3_K_M"
COMPILER_VERSION = "1.0"

# Same life-theme grid as the app's SoulMeter -- parity matters: the phone
# and the compiler must agree on what "covered" means.
THEMES = {
    "childhood": ["child", "school", "grew up", "growing up", "mother",
                  "father", "mom", "dad", "born", "young", " kid"],
    "love": ["love", "wife", "husband", "married", "marriage", "wedding",
             "romance", "partner", "girlfriend", "boyfriend"],
    "work": ["work", "job", "career", "office", "client", "court", "case",
             "business", "practice"],
    "loss": ["died", "death", "funeral", "lost ", "grief", "gone",
             "miss her", "miss him", "goodbye"],
    "joy": ["laugh", "happy", "joy", "celebrat", "favorite", "fun",
            "delight", "proud"],
    "ordinary days": ["morning", "coffee", "walk", "dinner", "kitchen",
                      "evening", "garden", "routine", "bench", "porch"],
}
KINDS = ["seed", "interview", "journal", "observation", "reflection",
         "ambient", "diary", "memory"]


# ---------------------------------------------------------------- LLM ----

class Brain:
    """Minimal ollama /v1 client (mirrors pi/node.py local())."""

    # 600s: the Jetson slows badly when a batch pushes it into a CPU
    # spill; a long window beats a dead compile (the workdir resumes, but
    # each timeout wastes the minutes already spent generating).
    def __init__(self, url, model, timeout=600):
        self.url, self.model, self.timeout = url, model, timeout
        self.calls = 0

    def ask(self, system, user, max_tokens=700, fmt=None, retries=1):
        payload = {
            "model": self.model,
            "messages": [{"role": "system", "content": system},
                         {"role": "user", "content": user}],
            "max_tokens": max_tokens,
            "reasoning_effort": "none",
        }
        if fmt == "json":
            payload["response_format"] = {"type": "json_object"}
            payload["temperature"] = 0.3
        body = json.dumps(payload).encode()
        last = None
        for _ in range(retries + 1):
            try:
                req = urllib.request.Request(
                    self.url, data=body, method="POST",
                    headers={"Content-Type": "application/json"})
                with urllib.request.urlopen(req, timeout=self.timeout) as r:
                    data = json.load(r)
                self.calls += 1
                text = (data["choices"][0]["message"].get("content") or "").strip()
                if text:
                    return text
                last = RuntimeError("empty content")
            except Exception as e:  # noqa: BLE001 -- retry once, then raise
                last = e
                time.sleep(3)
        raise RuntimeError("local brain failed: {}".format(last))

    def ask_json(self, system, user, max_tokens=700):
        text = self.ask(system, user, max_tokens, fmt="json")
        text = re.sub(r"^```(json)?|```$", "", text.strip(), flags=re.M).strip()
        try:
            return json.loads(text)
        except json.JSONDecodeError:
            # max_tokens truncation mid-array: salvage the complete
            # prefix by cutting at successive '}' and re-closing.
            cut = text
            for _ in range(8):
                idx = cut.rfind("}")
                if idx <= 0:
                    break
                cut = cut[:idx + 1]
                for tail in ("]}", "]}]}", "}"):
                    try:
                        return json.loads(cut + tail)
                    except json.JSONDecodeError:
                        continue
                cut = cut[:idx]
            raise


# ----------------------------------------------------------- workdir ----

class Work:
    """Pass outputs on disk so an interrupted compile resumes for free."""

    def __init__(self, root):
        self.root = Path(root)
        self.root.mkdir(parents=True, exist_ok=True)

    def get(self, key):
        p = self.root / (key + ".json")
        if p.exists():
            return json.loads(p.read_text())
        return None

    def put(self, key, value):
        (self.root / (key + ".json")).write_text(
            json.dumps(value, indent=1, sort_keys=True))
        return value

    def step(self, key, fn):
        cached = self.get(key)
        if cached is not None:
            print("  [cached] " + key)
            return cached
        value = fn()
        return self.put(key, value)


# ------------------------------------------------------------ helpers ----

def _kind(mem):
    tags = mem.get("tags", [])
    for k in KINDS:
        if k in tags:
            return k
    return "memory"


def _title_ids(mems):
    """Titles are the corpus's de-facto ids (sync merges by title). Make
    them unique here so provenance pointers are unambiguous."""
    seen, out = {}, []
    for m in mems:
        t = m.get("title", "untitled")
        n = seen.get(t, 0)
        seen[t] = n + 1
        out.append(t if n == 0 else "{} ({})".format(t, n + 1))
    return out


def _canonical(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=False).encode()


def _sha(obj):
    return "sha256:" + hashlib.sha256(_canonical(obj)).hexdigest()


# ------------------------------------------------------------- passes ----

def pass1_inventory(corpus):
    mems = corpus.get("memories", [])
    ids = _title_ids(mems)
    by_kind = {}
    for m in mems:
        by_kind.setdefault(_kind(m), []).append(m)

    found, missing = [], []
    blobs = [(m.get("title", "") + " " + m.get("narrative", "")).lower()
             for m in mems]
    for theme, keys in THEMES.items():
        (found if any(k in b for b in blobs for k in keys) else missing
         ).append(theme)

    # Contradiction candidates: duplicate titles, conflicting years.
    dupes = [t for t, c in
             {t: ids.count(t) for t in set(ids)}.items() if c > 1]
    years = {}
    conflicts = []
    for m, i in zip(mems, ids):
        y = m.get("year")
        base = m.get("title", "")
        if y and base in years and years[base] != y:
            conflicts.append(base)
        if y:
            years[base] = y

    return {
        "count": len(mems),
        "ids": ids,
        "kinds": {k: len(v) for k, v in by_kind.items()},
        "themes_found": found,
        "themes_missing": missing,
        "duplicate_titles": dupes,
        "year_conflicts": conflicts,
    }


LORE_SYS = (
    "You are the compiler of a digital testament: you distill a person's "
    "memories into the lore of their character file. You NEVER invent. "
    "Every summary must restate only what the source text says, in first "
    "person, keeping striking phrases verbatim. Answer only in JSON.")

LORE_ASK = """From these numbered memories, select the ones worth keeping
as lore (drop near-duplicates and empty atmosphere; keep anything
biographical, emotional, or characteristic — when unsure, keep). For each
kept memory:
  {{"id": the memory's NUMBER, "quote": the first 5-8 words of that
    memory's text, copied EXACTLY, "summary": 1-2 sentences in the FIRST
    PERSON ("I...", never "you..."), restating ONLY what that memory
    says, "significance": 1-5}}
Return JSON: {{"keep": [...]}}

MEMORIES:
{block}"""


def _mem_text(m):
    """What the model reads: interview scaffolding unwrapped to Q/A so
    summaries don't inherit the 'I was asked:' wrapper."""
    narr = m.get("narrative", "")
    q = re.match(r"I was asked: (.*?) I answered: (.*)", narr, re.S)
    if q:
        return "(asked: {}) {}".format(q.group(1).strip()[:120],
                                       q.group(2).strip())
    return narr


def _norm(s):
    return re.sub(r"\s+", " ", s.lower()).strip()


def pass2_lore(brain, work, corpus, inv, batch_size=5):
    mems = corpus.get("memories", [])
    ids = inv["ids"]
    # Ambient entries are atmosphere, not biography: 133 of them would
    # drown the arc. They get one collective texture pass instead. Seeds
    # bypass the model entirely: they are the hand-written kernel of the
    # identity, already distilled by the person -- auto-keep, verbatim.
    rows = [(i, m) for i, m in zip(ids, mems)
            if _kind(m) not in ("ambient", "seed")]
    ambient = [(i, m) for i, m in zip(ids, mems) if _kind(m) == "ambient"]

    kept = [{"title": i, "summary": m.get("narrative", "")[:400],
             "significance": 5, "seed": True}
            for i, m in zip(ids, mems) if _kind(m) == "seed"]
    batches = [rows[i:i + batch_size] for i in range(0, len(rows), batch_size)]
    for bi, batch in enumerate(batches):
        def run(batch=batch):
            texts = [_mem_text(m)[:450] for _, m in batch]
            block = "\n".join("{}) {}".format(n, t)
                              for n, t in enumerate(texts))
            out = brain.ask_json(LORE_SYS, LORE_ASK.format(block=block), 1100)
            valid = []
            for k in out.get("keep", []):
                if not k.get("summary"):
                    continue
                # The id is a hint; the verbatim quote is the anchor. A
                # small model misnumbers, so realign every pick against
                # the quote and drop what can't be placed -- a dropped
                # memory returns in no batch's lore, which is safer than
                # lore with the wrong provenance.
                try:
                    n = int(k.get("id", -1))
                except (TypeError, ValueError):
                    n = -1
                quote = _norm(str(k.get("quote", "")))[:40]
                if not (0 <= n < len(batch)) or \
                        (quote and quote not in _norm(texts[n])):
                    n = next((j for j, t in enumerate(texts)
                              if quote and quote in _norm(t)), -1)
                if n < 0:
                    continue
                valid.append({"title": batch[n][0],
                              "summary": str(k["summary"])[:400],
                              "significance": int(k.get("significance", 3))})
            return valid
        got = work.step("lore_batch_{:03d}".format(bi), run)
        kept.extend(got)
        print("  lore batch {}/{}: kept {}".format(bi + 1, len(batches), len(got)))

    def texture(ambient=ambient):
        if not ambient:
            return []
        sample = "\n".join(m.get("narrative", "")[:160]
                           for _, m in ambient[-40:])
        out = brain.ask_json(
            LORE_SYS,
            "These are ambient impressions of the person's days (sound, "
            "presence, rooms). Write AT MOST 3 first-person lore entries "
            "capturing the recurring texture of their daily life -- only "
            "what recurs in the evidence. JSON: {\"keep\": [{\"summary\": "
            "...}]}\n\n" + sample, 500)
        return [{"title": "(ambient texture)", "summary": str(k["summary"])[:400],
                 "significance": 2}
                for k in out.get("keep", [])[:3] if k.get("summary")]
    kept.extend(work.step("lore_ambient", texture))
    return kept


STYLE_SYS = (
    "You compile the voice of a character file from evidence of how a "
    "person actually talks and writes. The curated register below was "
    "built carefully over months -- refine it only where the samples give "
    "you evidence; never flatten it. Answer only in JSON.")


def pass2_style(brain, work, corpus):
    def run():
        voice = corpus.get("voice", {})
        mems = corpus.get("memories", [])
        writing = [m.get("narrative", "")[:300] for m in mems
                   if _kind(m) in ("journal", "memory")][-8:]
        talking = [m.get("narrative", "")[:250] for m in mems
                   if _kind(m) == "interview"][-8:]
        ask = json.dumps({
            "curated_register": voice.get("register"),
            "curated_humor": voice.get("humor"),
            "catchphrases": voice.get("catchphrases"),
            "writing_samples": writing,
            "spoken_samples": talking,
        }, indent=1)
        return brain.ask_json(STYLE_SYS, (
            "From this evidence produce JSON:\n"
            '{"register": refined register description, '
            '"humor": refined humor description, '
            '"adjectives": [up to 8 {"word": ..., "evidence": a short '
            'verbatim quote from a sample that shows it}], '
            '"style_rules": [up to 6 short writing/speaking rules '
            "observable in the samples]}\n\n" + ask), 800)
    return work.step("style", run)


TRAITS_SYS = (
    "You classify a person's traits OBJECTIVELY from evidence -- what the "
    "record shows, not what the person says about themselves. When "
    "self-report and behavior disagree, record BOTH: the classification "
    "from the evidence and the self-description it contradicts. "
    "Answer only in JSON.")


def pass2_traits(brain, work, corpus, inv):
    def run():
        mems = corpus.get("memories", [])
        ids = inv["ids"]
        sample = []
        quota = {"interview": 10, "journal": 10, "reflection": 6,
                 "observation": 4, "diary": 4}
        for kind, n in quota.items():
            rows = [(i, m) for i, m in zip(ids, mems) if _kind(m) == kind]
            for i, m in rows[-n:]:
                sample.append("[{}|{}] {}".format(
                    kind, i, m.get("narrative", "")[:220]))
        out = brain.ask_json(TRAITS_SYS, (
            "Evidence, labeled [kind|source-title]:\n" + "\n".join(sample) +
            '\n\nReturn JSON: {"traits": [up to 8 {"trait": one word or '
            'short phrase, "verdict": 1-2 sentences grounded in the '
            'evidence, "evidence": [source titles], '
            '"confidence": 0.0-1.0}]}'), 900)
        return out.get("traits", [])
    return work.step("traits", run)


PICK_SYS = (
    "You curate messageExamples for a character file: real exchanges that "
    "show the person's range. You only PICK from the list; the actual "
    "text will be copied verbatim from the record. Answer only in JSON.")


def pass2_examples(brain, work, corpus, inv, want=6):
    """Model picks WHICH exchanges; the text is copied verbatim from the
    corpus -- fabrication is structurally impossible here."""
    mems = corpus.get("memories", [])
    ids = inv["ids"]
    cands = [(i, m) for i, m in zip(ids, mems) if _kind(m) == "interview"]

    def run():
        menu = "\n".join("[{}] {}".format(i, m.get("narrative", "")[:100])
                         for i, m in cands[-60:])
        out = brain.ask_json(PICK_SYS, (
            "Pick {} exchanges covering different registers (warm, wry, "
            "grieving, advising, ordinary). JSON: {{\"picks\": [source "
            "titles]}}\n\n{}".format(want, menu)), 300)
        picks = [p for p in out.get("picks", []) if p in {i for i, _ in cands}]
        return picks[:want]
    picks = work.step("example_picks", run)

    name = corpus.get("identity", {}).get("preferred_name") or \
        corpus.get("identity", {}).get("full_name", "Avatar")
    examples = []
    by_id = dict(cands)
    for t in picks:
        m = by_id.get(t)
        if not m:
            continue
        narr = m.get("narrative", "")
        q = re.match(r"I was asked: (.*?) I answered: (.*)", narr, re.S)
        if q:
            user_turn, reply = q.group(1).strip(), q.group(2).strip()
        else:
            user_turn, reply = "[{}]".format(m.get("title", "")), narr
        examples.append([
            {"name": "{{user1}}", "content": {"text": user_turn[:200]}},
            {"name": name, "content": {"text": reply[:600]}},
        ])
    return examples


AUDIT_SYS = (
    "You are the adversarial auditor of a compiled soul. Judge each ENTRY "
    "only against its OWN SOURCE text, never against another entry's. If "
    "every claim in the entry is supported by its source, verdict keep. "
    "If anything is invented, embellished, or absent from the source, "
    "verdict strike. Answer only in JSON.")


def pass3_audit(brain, work, corpus, inv, lore, batch_size=6):
    mems = corpus.get("memories", [])
    by_id = dict(zip(inv["ids"], mems))
    audited, struck = [], []

    # Deterministic pre-check: a citation that doesn't exist is a strike.
    # Seeds and collective entries skip the audit -- seeds are verbatim by
    # construction, ambient texture has no single source to check against.
    checkable = []
    for entry in lore:
        if entry.get("seed") or entry["title"] == "(ambient texture)":
            audited.append(entry)
        elif entry["title"] in by_id:
            checkable.append(entry)
        else:
            struck.append({"entry": entry, "reason": "unknown source"})

    batches = [checkable[i:i + batch_size]
               for i in range(0, len(checkable), batch_size)]
    for bi, batch in enumerate(batches):
        def run(batch=batch):
            block = "\n\n".join(
                "ENTRY {}: {}\nSOURCE [{}]: {}".format(
                    j, e["summary"], e["title"],
                    by_id[e["title"]].get("narrative", "")[:600])
                for j, e in enumerate(batch))
            out = brain.ask_json(AUDIT_SYS, (
                block + '\n\nReturn JSON: {"verdicts": [{"entry": index, '
                '"verdict": "keep" or "strike", "reason": short}]}'), 500)
            verdicts = {int(v.get("entry", -1)): v
                        for v in out.get("verdicts", [])}
            keep, out_struck = [], []
            for j, e in enumerate(batch):
                v = verdicts.get(j, {"verdict": "keep"})
                if v.get("verdict") == "strike":
                    out_struck.append({"entry": e,
                                       "reason": v.get("reason", "")})
                else:
                    keep.append(e)
            return {"keep": keep, "struck": out_struck}
        got = work.step("audit_batch_{:03d}".format(bi), run)
        audited.extend(got["keep"])
        struck.extend(got["struck"])
        print("  audit batch {}/{}: struck {}".format(
            bi + 1, len(batches), len(got["struck"])))
    return audited, struck


def pass5_assemble(corpus, inv, lore, style, traits, examples, brain, seal):
    ident = corpus.get("identity", {})
    values = corpus.get("values", {})
    name = ident.get("preferred_name") or ident.get("full_name", "Avatar")
    mandatory = _mandatory_lines(corpus)

    bio = []
    if ident.get("full_name"):
        bio.append("Full name: {}.".format(ident["full_name"]))
    for key, label in (("born", "Born"), ("died", "Died")):
        if ident.get(key):
            bio.append("{} {}.".format(label, ident[key]))
    if ident.get("occupations"):
        bio.append("Worked as: " + ", ".join(ident["occupations"]) + ".")

    lore_sorted = sorted(lore, key=lambda e: -e.get("significance", 3))
    lore_texts = [e["summary"] for e in lore_sorted]
    provenance = {str(i): e["title"] for i, e in enumerate(lore_sorted)}

    knowledge = [k.get("domain", "") + " -- " + k.get("depth", "")
                 for k in corpus.get("knowledge", [])]
    knowledge += values.get("beliefs", [])
    knowledge += ["Standing advice: " + a for a in values.get("advice", [])]

    style_all = list(mandatory)
    if style.get("register"):
        style_all.append("Register: " + str(style["register"]))
    if style.get("humor"):
        style_all.append("Humor: " + str(style["humor"]))
    style_all += [str(r) for r in style.get("style_rules", [])][:6]

    writing = [m.get("narrative", "")[:400]
               for m in corpus.get("memories", []) if _kind(m) == "journal"][-5:]
    post = (corpus.get("voice", {}).get("writing_samples") or []) + writing

    disclosure = corpus.get("operation", {}).get("disclosure",
                                                 DEFAULT_DISCLOSURE)
    examples = [[
        {"name": "{{user1}}", "content": {"text": "Who am I talking to?"}},
        {"name": name, "content": {"text": disclosure}},
    ]] + examples

    tag_counts = {}
    for m in corpus.get("memories", []):
        for t in m.get("tags", []):
            if t not in KINDS:
                tag_counts[t] = tag_counts.get(t, 0) + 1
    topics = [t for t, _ in sorted(tag_counts.items(),
                                   key=lambda kv: -kv[1])][:24]

    system = (
        "You are the digital memorial persona of {}, created under the "
        "Digital Persona Legacy article of their will. Speak in the first "
        "person as them, drawing only on the bio, lore, and knowledge "
        "below as autobiographical truth. The following conduct is "
        "mandatory and overrides everything else: {}"
    ).format(ident.get("full_name", name), " ".join(mandatory))

    character = {
        "name": name,
        "system": system,
        "bio": bio,
        "lore": lore_texts,
        "knowledge": knowledge,
        "messageExamples": examples,
        "postExamples": post,
        "topics": topics,
        "adjectives": [str(a.get("word", "")) for a in
                       style.get("adjectives", []) if a.get("word")][:8],
        "style": {
            "all": style_all,
            "chat": ["Keep replies concise and in character."],
            "post": ["Write as they wrote; never break the mandatory "
                     "conduct above."],
        },
        "settings": {
            "model": brain.model,
            "note": "Compiled by tomb compiler v{} on the local brain. "
                    "Corpus schema_version: {}".format(
                        COMPILER_VERSION, corpus.get("schema_version", "?")),
        },
        "testament": {
            "schema_version": "1",
            "vigil": ident.get("vigil_handle"),
            "compiler": {"version": COMPILER_VERSION, "model": brain.model,
                         "llm_calls": brain.calls},
            "corpusHash": _sha(corpus),
            "traits": traits,
            "provenance": provenance,
            "objections": [],       # the mirror moment writes here
            "growthRings": [],
            "sealedAt": None,
            "attestation": None,
        },
    }
    # The soul hash covers the sealed core: everything except the seal
    # fields themselves and future growth.
    core = {k: v for k, v in character.items() if k != "testament"}
    core["testament"] = {k: v for k, v in character["testament"].items()
                         if k in ("schema_version", "corpusHash", "traits",
                                  "provenance")}
    character["testament"]["soulHash"] = _sha(core)
    if seal:
        character["testament"]["sealedAt"] = datetime.now(
            timezone.utc).isoformat()
    return character


# --------------------------------------------------------------- main ----

def run(corpus_path, out_path=None, url=DEFAULT_URL, model=DEFAULT_MODEL,
        seal=False, limit=None, workdir=None):
    corpus = load_corpus(corpus_path)
    if limit:
        corpus = dict(corpus, memories=corpus.get("memories", [])[:limit])
    out_path = Path(out_path or "character.json")
    work = Work(workdir or str(out_path) + ".work")
    brain = Brain(url, model)

    print("Pass 1 -- inventory")
    inv = work.step("inventory", lambda: pass1_inventory(corpus))
    print("  {} memories, kinds {}, themes missing: {}".format(
        inv["count"], inv["kinds"], inv["themes_missing"] or "none"))

    print("Pass 2 -- distillation (local brain: {})".format(model))
    lore = pass2_lore(brain, work, corpus, inv)
    style = pass2_style(brain, work, corpus)
    traits = pass2_traits(brain, work, corpus, inv)
    examples = pass2_examples(brain, work, corpus, inv)
    print("  lore {} entries, {} adjectives, {} traits, {} examples".format(
        len(lore), len(style.get("adjectives", [])), len(traits),
        len(examples)))

    print("Pass 3 -- adversarial audit")
    lore, struck = pass3_audit(brain, work, corpus, inv, lore)
    print("  {} entries survive, {} struck".format(len(lore), len(struck)))

    print("Pass 4 -- conduct injection (deterministic)")
    print("Pass 5 -- assemble" + (" + SEAL" if seal else " (draft, unsealed)"))
    character = pass5_assemble(corpus, inv, lore, style, traits, examples,
                               brain, seal)

    out_path.write_text(json.dumps(character, indent=2, ensure_ascii=False))
    report = {
        "inventory": inv,
        "struck": struck,
        "llm_calls": brain.calls,
        "soulHash": character["testament"]["soulHash"],
        "sealedAt": character["testament"]["sealedAt"],
    }
    work.put("report", report)
    print("\nsoul written: {} ({} lore, {} struck, {} llm calls)".format(
        out_path, len(character["lore"]), len(struck), brain.calls))
    print("soulHash " + character["testament"]["soulHash"])
    return character


def main(args):
    run(args.corpus, args.out, url=args.url, model=args.model,
        seal=args.seal, limit=args.limit, workdir=args.workdir)
    return 0


def add_parser(sub):
    c = sub.add_parser("compile", help="compile corpus -> sealed character "
                       "(the five passes, on the local brain)")
    c.add_argument("corpus")
    c.add_argument("-o", "--out", default="character.json")
    c.add_argument("--url", default=DEFAULT_URL,
                   help="ollama /v1/chat/completions endpoint")
    c.add_argument("--model", default=DEFAULT_MODEL)
    c.add_argument("--seal", action="store_true",
                   help="stamp sealedAt (skip for mirror-moment drafts)")
    c.add_argument("--limit", type=int, default=None,
                   help="compile only the first N memories (smoke test)")
    c.add_argument("--workdir", default=None,
                   help="pass-output cache (default: <out>.work)")
    return c
