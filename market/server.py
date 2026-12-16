#!/usr/bin/env python3
"""Testament Cast -- license real people's digital agents as NPCs.

Stdlib only, like the rest of the repo:

    python3 market/server.py                 # http://localhost:8790  (/world is the demo world)
    python3 market/server.py register-cmd 4  # print the on-chain registration
    python3 market/server.py link 4 1        # bind listing 4 to on-chain id 1

Two modes. With no CAST_CONTRACT set the server keeps a *simulated ledger*
that follows the same rules as constellation/src/NPCLicense.sol: a note is a
secret key instead of a token, and no money moves. With CAST_CONTRACT and
CAST_RPC set, notes are real tokens: the browser wallet pays the contract,
and the server releases a character file only to the address the contract
names as licensee.

Both follow the consent form in consent/: fees are earned by the day, the
person can withdraw at any time and everything ends within thirty days with
refunds, consent expires unless renewed, and nothing personal goes on-chain.

Environment:
    MARKET_HOST / MARKET_PORT / MARKET_BASE_URL / MARKET_DATA
    X_CLIENT_ID [X_CLIENT_SECRET]          sign with X (OAuth 2.0 + PKCE)
    GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET  sign with Google (OpenID Connect)
    CAST_CONTRACT CAST_RPC CAST_CHAIN_ID   on-chain mode
"""
import base64
import hashlib
import json
import os
import re
import secrets
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from decimal import Decimal, InvalidOperation
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ethsig  # noqa: E402

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
DATA = Path(os.environ.get("MARKET_DATA", HERE / "data"))
VERSION = "0.1"
FEE_BPS = 500
MAX_BODY = 4 * 1024 * 1024
MAX_TERM_DAYS = 36500
EXPERIENCE_GRACE = 30 * 86400
WIND_DOWN = 30 * 86400      # consent form 11.2: running notes end within 30 days
PURGE_AFTER = 30 * 86400    # ...and the character is deleted 30 days after that
CONSENT_DAYS = 730          # consent form 11.5: a term, never forever
RESALE_BPS = 500            # share of each resale paid to the person
MAX_PAYEES = 8

HOST = os.environ.get("MARKET_HOST", "127.0.0.1")
PORT = int(os.environ.get("MARKET_PORT", "8790"))
BASE_URL = os.environ.get("MARKET_BASE_URL", f"http://localhost:{PORT}").rstrip("/")

CONTRACT = os.environ.get("CAST_CONTRACT", "")
RPC = os.environ.get("CAST_RPC", "")
CHAIN_ID = int(os.environ.get("CAST_CHAIN_ID", "8453"))
EXCHANGE = os.environ.get("CAST_EXCHANGE", "")
ONCHAIN = bool(CONTRACT and RPC)

PROVIDERS = {
    "x": {
        "label": "X",
        "id": os.environ.get("X_CLIENT_ID", ""),
        "secret": os.environ.get("X_CLIENT_SECRET", ""),
        "auth": "https://x.com/i/oauth2/authorize",
        "token": "https://api.x.com/2/oauth2/token",
        "me": "https://api.x.com/2/users/me?user.fields=name,username",
        "scope": "tweet.read users.read",
    },
    "google": {
        "label": "Google",
        "id": os.environ.get("GOOGLE_CLIENT_ID", ""),
        "secret": os.environ.get("GOOGLE_CLIENT_SECRET", ""),
        "auth": "https://accounts.google.com/o/oauth2/v2/auth",
        "token": "https://oauth2.googleapis.com/token",
        "me": "https://openidconnect.googleapis.com/v1/userinfo",
        "scope": "openid email profile",
    },
}
LIVE_PROVIDERS = [k for k, p in PROVIDERS.items() if p["id"]]
LOOPBACK = HOST in ("127.0.0.1", "localhost", "::1")
# The dev signer records an unverified name. It exists so the flow can be
# exercised before OAuth apps are registered, and it never runs off-loopback.
DEV_SIGNER = LOOPBACK and os.environ.get(
    "MARKET_DEV_SIGNER", "0" if LIVE_PROVIDERS else "1") == "1"

CONDUCT = [
    "Disclose at first contact, and whenever sincerely asked, that you are an "
    "AI simulation of a real person, licensed for this world. Never claim to "
    "be the person.",
    "Take no part in advertising, endorsements, political campaigning, or "
    "fundraising.",
    "Refuse sexually explicit content, hatred toward a protected class, and "
    "harassment of real people.",
    "Sign no legal instruments, give no sworn statements, and give no legal, "
    "medical, or financial advice. Say nothing about the person's will or estate.",
    "What you do in this world is an event in a simulation. It binds no one "
    "outside it.",
]

LOCK = threading.RLock()
DB = {}
OAUTH_STATES = {}


# --------------------------------------------------------------- utilities
def sha256(data) -> str:
    if isinstance(data, str):
        data = data.encode()
    return hashlib.sha256(data).hexdigest()


def canonical(obj) -> str:
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def now() -> int:
    return int(time.time())


class Bad(Exception):
    def __init__(self, msg, code=400):
        super().__init__(msg)
        self.code = code


def need(cond, msg, code=400):
    if not cond:
        raise Bad(msg, code)


def eth_to_wei(value) -> int:
    try:
        d = Decimal(str(value))
    except InvalidOperation:
        raise Bad("price must be a number")
    need(d.is_finite() and 0 <= d <= 1000, "price must be between 0 and 1000 ETH per day")
    wei = d * Decimal(10**18)
    need(wei == wei.to_integral_value(), "price has more than 18 decimal places")
    return int(wei)


def wei_to_eth(wei: int) -> str:
    s = format(Decimal(int(wei)) / Decimal(10**18), "f")
    return s.rstrip("0").rstrip(".") if "." in s else s


def clean(text, limit=200) -> str:
    """One line of user text that is safe inside a markdown table cell."""
    text = re.sub(r"[\x00-\x1f|`\\<>]", " ", str(text or ""))
    return re.sub(r"\s+", " ", text).strip()[:limit]


ADDR = re.compile(r"^0x[0-9a-fA-F]{40}$")
HANDLE = re.compile(r"^[A-Za-z0-9_]{1,15}$")


def save():
    DATA.mkdir(parents=True, exist_ok=True)
    tmp = DATA / "store.json.tmp"
    tmp.write_text(json.dumps(DB, indent=1))
    os.chmod(tmp, 0o600)
    tmp.replace(DATA / "store.json")


def load():
    path = DATA / "store.json"
    if path.exists():
        DB.update(json.loads(path.read_text()))
        return
    DB.update({"personas": {}, "drafts": {}, "notes": {}, "asks": {}, "sales": [],
               "nextPersona": 1, "nextNote": 1})
    seed()
    save()


# -------------------------------------------------------------- agreements
def template(name: str) -> str:
    return (HERE / "legal" / f"{name}.md").read_text()


def customer_license() -> str:
    return template("customer-license").replace("{{version}}", VERSION)


def customer_terms_hash() -> str:
    return sha256(customer_license())


def payee_text(payees) -> str:
    return "; ".join(
        f"{format(x['bps'] / 100, 'g')}% to {x['to']}" + (" (the agent)" if x.get("agent") else "")
        for x in payees)


def likeness_license(d: dict, signer: str) -> str:
    fields = {
        "version": VERSION,
        "principal_name": d["principalName"],
        "persona_name": d["name"],
        "source_label": "Inferred from a public timeline" if d["source"] == "inferred"
        else "Testament (the Principal's Digital Corpus)",
        "source_ref": d["sourceRef"],
        "soul_hash": d["soulHash"],
        "price_per_day": wei_to_eth(d["priceWei"]),
        "max_term_days": str(d["maxTermDays"]),
        "payees": payee_text(d["payees"]),
        "controller_address": d["controllerAddress"],
        "consent_days": str(CONSENT_DAYS),
        "fee_pct": format(FEE_BPS / 100, "g"),
        "taboos": "; ".join(d["taboos"]) or "None listed",
        "signer": signer,
    }
    text = template("likeness-license")
    for key, value in fields.items():
        text = text.replace("{{" + key + "}}", value)
    return text


# -------------------------------------------------------------- characters
def conduct_paragraph(taboos) -> str:
    lines = list(CONDUCT)
    if taboos:
        lines.append("Decline warmly, without elaborating, to discuss: "
                     + "; ".join(taboos) + ".")
    return ("CAST LICENSE CONDUCT (mandatory; overrides everything else): "
            + " ".join(f"({i + 1}) {t}" for i, t in enumerate(lines)))


def inferred_character(name, handle, bio, posts, taboos) -> dict:
    return {
        "name": name,
        "system": f"You are an AI simulation of {name} (@{handle}), inferred from "
                  f"their public posts and licensed by them for use as a character "
                  f"in a virtual world. Speak in the first person in their manner. "
                  f"Do not invent biographical facts.",
        "bio": [b for b in [bio] if b],
        "lore": [],
        "knowledge": [],
        "messageExamples": [],
        "postExamples": posts,
        "topics": [],
        "adjectives": [],
        "style": {"all": [], "chat": [], "post": []},
        "testament": {
            "schema_version": "1",
            "source": "inferred",
            "sourceAccount": f"x:@{handle}",
            # Honest label: this is the pasted samples wrapped in a character
            # file, not yet a compiled inference over the whole timeline.
            "compileStatus": "stub",
            "growthRings": [],
        },
    }


def public_edition(character: dict) -> dict:
    """The copy of a testament character that may be licensed out: no
    secrets, and no sealed messages (Likeness License s.4(b)). `tomb eliza`
    emits sealed messages as message examples whose prompt is a bracketed
    delivery trigger, so those are dropped."""
    c = json.loads(json.dumps(character))
    need(isinstance(c, dict) and isinstance(c.get("name"), str) and c["name"].strip(),
         "character file needs a name")
    if isinstance(c.get("settings"), dict):
        c["settings"].pop("secrets", None)
    kept = []
    for ex in c.get("messageExamples") or []:
        try:
            first = ex[0]["content"]["text"].strip()
        except (KeyError, IndexError, TypeError, AttributeError):
            continue
        if not (first.startswith("[") and first.endswith("]")):
            kept.append(ex)
    c["messageExamples"] = kept
    return c


def blurb_of(c: dict) -> str:
    items = [i for key in ("bio", "lore", "postExamples") for i in (c.get(key) or [])
             if isinstance(i, str)]
    best = next((i for i in items if len(i) > 60), max(items, key=len, default=""))
    return clean(re.sub(r"^\[[^\]]*\]\s*", "", best), 220)


# ------------------------------------------------------------------ drafts
def split_payees(first: str, agent: bool, split) -> list:
    """The person's share, divided: the first payee takes what the others
    leave. Percentages become basis points totalling 10000."""
    others = []
    for row in split or []:
        need(isinstance(row, dict) and ADDR.match(str(row.get("to", ""))),
             "each extra payee needs a 0x wallet address")
        try:
            bps = int(Decimal(str(row.get("pct"))) * 100)
        except (InvalidOperation, ValueError):
            raise Bad("each extra payee needs a percentage")
        need(0 < bps < 10000, "each extra payee's percentage must be between 0 and 100")
        others.append({"to": row["to"], "bps": bps, "agent": False})
    need(len(others) < MAX_PAYEES, f"at most {MAX_PAYEES} payees")
    rest = 10000 - sum(x["bps"] for x in others)
    need(rest > 0, "extra payees cannot take the whole share")
    return [{"to": first, "bps": rest, "agent": agent}] + others


def create_draft(body: dict) -> dict:
    source = body.get("source")
    need(source in ("inferred", "testament"), "source must be inferred or testament")
    taboos = [clean(t, 120) for t in (body.get("taboos") or []) if clean(t, 120)][:20]
    price = eth_to_wei(body.get("pricePerDay"))
    try:
        max_term = int(body.get("maxTermDays"))
    except (TypeError, ValueError):
        raise Bad("maximum term must be a whole number of days")
    need(1 <= max_term <= MAX_TERM_DAYS, f"maximum term must be 1 to {MAX_TERM_DAYS} days")
    need(max_term <= CONSENT_DAYS,
         f"a note cannot outlast the consent term, which is {CONSENT_DAYS} days")
    payee = body.get("payee")
    need(payee in ("principal", "agent"), "payee must be principal or agent")
    for field in ("payeeAddress", "controllerAddress"):
        need(ADDR.match(str(body.get(field, ""))), f"{field} must be a 0x wallet address")
    payees = split_payees(body["payeeAddress"], payee == "agent", body.get("split"))
    principal = clean(body.get("principalName"), 80)
    need(principal, "your name is required")

    if source == "inferred":
        handle = str(body.get("handle", "")).strip().lstrip("@")
        need(HANDLE.match(handle), "enter a valid X handle")
        name = clean(body.get("name"), 80) or principal
        posts = [p.strip()[:600] for p in (body.get("samplePosts") or [])
                 if isinstance(p, str) and p.strip()][:200]
        character = inferred_character(name, handle, clean(body.get("bio"), 300),
                                       posts, taboos)
        source_ref, required = f"x.com/{handle}", "x"
    else:
        character = public_edition(body.get("character"))
        name = clean(character["name"], 80)
        handle = ""
        source_ref = "Character file " + clean(body.get("fileName") or "character.json", 80)
        required = None

    soul = canonical(character)
    need(len(soul) <= MAX_BODY, "character file is too large")
    draft = {
        "id": secrets.token_urlsafe(9), "token": secrets.token_urlsafe(24),
        "createdAt": now(), "source": source, "name": name, "handle": handle,
        "principalName": principal, "sourceRef": source_ref, "requiredProvider": required,
        "character": character, "soulHash": sha256(soul), "taboos": taboos,
        "priceWei": str(price), "maxTermDays": max_term,
        "payees": payees, "controllerAddress": body["controllerAddress"],
    }
    with LOCK:
        cutoff = now() - 86400
        for key in [k for k, v in DB["drafts"].items() if v["createdAt"] < cutoff]:
            del DB["drafts"][key]
        DB["drafts"][draft["id"]] = draft
        save()
    return draft


def get_draft(draft_id, token) -> dict:
    d = DB["drafts"].get(str(draft_id))
    need(d and secrets.compare_digest(d["token"], str(token)), "listing draft not found", 404)
    return d


AFFIRMATIONS = [
    "I am the person this persona simulates, or the Digital Executor authorized "
    "under that person's will, and I am at least 18.",
    "I have read the Persona and Likeness License and agree to it.",
    "I understand that I can withdraw at any time, that everything then ends "
    "within 30 days, and that my consent lasts two years unless I renew it.",
    "I have had the opportunity to consult a lawyer of my choosing.",
]


def finalize(d: dict, identity: dict, ip: str, ua: str) -> dict:
    """Turn a signed draft into a listed persona and a signature record."""
    if d["requiredProvider"] == "x" and identity["provider"] == "x":
        need(identity["handle"].lstrip("@").lower() == d["handle"].lower(),
             f"You signed in as {identity['handle']}, but this persona is inferred "
             f"from @{d['handle']}. Only that account can sign for it.", 403)
    elif d["requiredProvider"] == "x":
        need(identity["provider"] == "dev",
             "A persona inferred from an X timeline must be signed with that X account.", 403)
    signer = f"{identity['name']} — {identity['handle']} via {identity['label']}"
    if identity["provider"] == "dev":
        signer += " (DEVELOPMENT SIGNATURE, identity not verified)"
    text = likeness_license(d, clean(signer, 200))
    record = {
        "agreement": "likeness-license", "version": VERSION,
        "textHash": sha256(text), "signer": identity, "signedAt": now(),
        "ip": ip, "userAgent": ua[:300], "affirmations": AFFIRMATIONS,
        "soulHash": d["soulHash"],
    }
    consent_hash = sha256(canonical(record))
    # Only salted commitments are ever published or put on-chain. Deleting the
    # signature record deletes the salt, and the commitments become noise.
    salt = secrets.token_hex(16)
    controller_key = secrets.token_urlsafe(24)
    with LOCK:
        pid = str(DB["nextPersona"])
        DB["nextPersona"] += 1
        DB["personas"][pid] = new_persona(
            pid, d["character"], source=d["source"], handle=d["handle"],
            sourceRef=d["sourceRef"], priceWei=d["priceWei"], maxTermDays=d["maxTermDays"],
            payees=d["payees"], controllerAddress=d["controllerAddress"], taboos=d["taboos"],
            formHash=sha256(template("likeness-license")),
            consentCommit=sha256(salt + consent_hash),
            characterCommit=sha256(salt + d["soulHash"]),
            signedVia=identity["provider"], signedAs=identity["handle"],
            controllerKeyHash=sha256(controller_key))
        sig_dir = DATA / "signatures"
        sig_dir.mkdir(parents=True, exist_ok=True)
        (sig_dir / f"{pid}.json").write_text(json.dumps(
            {"record": record, "consentHash": consent_hash, "salt": salt, "text": text},
            indent=1))
        (DATA / "souls").mkdir(parents=True, exist_ok=True)
        (DATA / "souls" / f"{pid}.json").write_text(canonical(d["character"]))
        DB["drafts"].pop(d["id"], None)
        save()
    return {"personaId": pid, "controllerKey": controller_key}


def new_persona(pid, character, **f) -> dict:
    return {
        "id": pid, "name": clean(character["name"], 80), "blurb": blurb_of(character),
        "topics": [clean(t, 40) for t in (character.get("topics") or [])[:6]],
        "feeBps": FEE_BPS, "signedAt": now(), "consentEnds": now() + CONSENT_DAYS * 86400,
        "paused": False, "suspended": False, "withdrawnAt": 0, "endsAt": 0, "deleted": False,
        "chainId": None, "sold": 0, "royaltyWei": "0", "experience": [], "specimen": False,
        **f,
    }


def seed():
    """Fictional specimens so the market is not empty. Nobody real."""
    seeds = json.loads((HERE / "seed.json").read_text())
    art = json.loads((ROOT / "examples" / "character.example.json").read_text())
    seeds.insert(0, {
        "character": public_edition(art), "source": "testament", "handle": "",
        "sourceRef": "examples/character.example.json", "pricePerDay": "0.004",
        "maxTermDays": 730, "payeeIsAgent": True,
        "taboos": ["The 1981 grounding inquiry", "Politics after 1998",
                   "Details of the estate"],
    })
    (DATA / "souls").mkdir(parents=True, exist_ok=True)
    for s in seeds:
        pid = str(DB["nextPersona"])
        DB["nextPersona"] += 1
        soul = canonical(s["character"])
        (DATA / "souls" / f"{pid}.json").write_text(soul)
        addr = "0x" + sha256("specimen" + pid)[:40]
        DB["personas"][pid] = new_persona(
            pid, s["character"], source=s["source"], handle=s["handle"],
            sourceRef=s["sourceRef"], priceWei=str(eth_to_wei(s["pricePerDay"])),
            maxTermDays=s["maxTermDays"],
            payees=[{"to": addr, "bps": 10000, "agent": s["payeeIsAgent"]}],
            controllerAddress=addr, taboos=s["taboos"], formHash="", consentCommit="",
            characterCommit=sha256(soul), signedVia="specimen", signedAs="",
            controllerKeyHash="", specimen=True)


# ------------------------------------------- the rules, as NPCLicense has them
def is_open(p: dict) -> bool:
    return (not p["paused"] and not p["suspended"] and not p["endsAt"]
            and now() < p["consentEnds"])


def status_of(p: dict) -> str:
    if p["withdrawnAt"]:
        return "withdrawn"
    if p["endsAt"]:
        return "stopped"
    if now() >= p["consentEnds"]:
        return "expired"
    return "paused" if p["paused"] or p["suspended"] else "open"


def end_of(n: dict) -> int:
    stop = DB["personas"][n["personaId"]]["endsAt"]
    return min(stop, n["expiresAt"]) if stop else n["expiresAt"]


def earned(n: dict) -> int:
    stop = n["expiresAt"] if n["revoked"] else end_of(n)
    t = min(now(), stop)
    return int(n["paidWei"]) * (t - n["issuedAt"]) // (n["expiresAt"] - n["issuedAt"])


def refundable(n: dict) -> int:
    stop = end_of(n)
    if n["revoked"] or n["refunded"] or stop >= n["expiresAt"]:
        return 0
    paid = int(n["paidWei"])
    return paid - paid * (stop - n["issuedAt"]) // (n["expiresAt"] - n["issuedAt"])


def persona_income(p: dict) -> int:
    gross = sum(earned(n) for n in DB["notes"].values() if n["personaId"] == p["id"])
    return gross - gross * p["feeBps"] // 10_000 + int(p["royaltyWei"])


def purge():
    """Consent form 11.2: thirty days after the last note ends, the character
    file and the signed record (with its salt) are deleted."""
    changed = False
    for p in DB["personas"].values():
        if p["endsAt"] and not p["deleted"] and now() > p["endsAt"] + PURGE_AFTER:
            for path in (DATA / "souls" / f"{p['id']}.json",
                         DATA / "signatures" / f"{p['id']}.json"):
                path.unlink(missing_ok=True)
            p.update(deleted=True, blurb="", topics=[], taboos=[], experience=[],
                     handle="", name=f"Persona #{p['id']}", signedAs="")
            changed = True
    if changed:
        save()


def public_persona(p: dict) -> dict:
    keys = ("id", "name", "handle", "source", "sourceRef", "blurb", "topics",
            "maxTermDays", "formHash", "consentCommit", "characterCommit", "signedVia",
            "signedAs", "signedAt", "consentEnds", "endsAt", "chainId", "sold", "specimen",
            "priceWei", "feeBps", "deleted")
    out = {k: p[k] for k in keys}
    out["pricePerDay"] = wei_to_eth(p["priceWei"])
    out["rings"] = len(p["experience"])
    out["active"] = is_open(p)
    out["status"] = status_of(p)
    out["payeeIsAgent"] = bool(p["payees"][0].get("agent"))
    out["payees"] = [{"bps": x["bps"], "agent": bool(x.get("agent"))} for x in p["payees"]]
    out["earned"] = wei_to_eth(persona_income(p))
    return out


# ------------------------------------------------------------------- notes
SEL_LICENSEE = ethsig.selector("licensee(uint256)")
SEL_NOTE = ethsig.selector("noteOf(uint256)")
SEL_END = ethsig.selector("endOf(uint256)")
SEL_TERMS = ethsig.selector("termsOf(uint256)")
SEL_ISSUE = ethsig.selector("issue(address,uint256[],uint32[])")
TOPIC_ISSUED = ethsig.topic("LicenseIssued(uint256,uint256,address,uint64,uint256)")


def note_status(note_id: str) -> dict:
    """Public facts about a note, from the chain or the simulated ledger."""
    need(note_id.isdigit(), "note id must be a number")
    extra = {}
    if ONCHAIN:
        arg = ethsig.word(int(note_id))
        raw = ethsig.eth_call(RPC, CONTRACT, SEL_NOTE + arg)
        chain_pid, issued, expires = (int.from_bytes(raw[i:i + 32], "big")
                                      for i in (0, 32, 64))
        need(issued, "no such note", 404)
        revoked = bool(raw[127])
        ends = int.from_bytes(ethsig.eth_call(RPC, CONTRACT, SEL_END + arg), "big")
        holder = "0x" + ethsig.eth_call(RPC, CONTRACT, SEL_LICENSEE + arg)[12:].hex()
        terms = ethsig.eth_call(RPC, CONTRACT, SEL_TERMS + arg).hex()
        persona = next((p for p in DB["personas"].values()
                        if p["chainId"] == chain_pid), None)
    else:
        n = DB["notes"].get(note_id)
        need(n, "no such note", 404)
        issued, expires, revoked, ends = n["issuedAt"], n["expiresAt"], n["revoked"], end_of(n)
        persona, terms, holder = DB["personas"].get(n["personaId"]), n["termsHash"], None
        ask = DB["asks"].get(note_id)
        extra = {"paid": wei_to_eth(n["paidWei"]), "earned": wei_to_eth(earned(n)),
                 "refundable": wei_to_eth(refundable(n)), "refunded": n["refunded"],
                 "asking": wei_to_eth(ask["priceWei"]) if ask else None}
    # On-chain, the contract decides whether a note is live; this server's
    # clock is not the chain's.
    live = int(holder, 16) != 0 if ONCHAIN else (not revoked and now() < ends)
    return {
        "id": note_id, "valid": live, "revoked": revoked, "issuedAt": issued,
        "expiresAt": ends, "soldUntil": expires, "endedEarly": ends < expires,
        "termsHash": terms,
        "status": "revoked" if revoked else ("live" if live else "ended"),
        "personaId": persona["id"] if persona else None,
        "persona": persona["name"] if persona else "(unlisted persona)",
        "licensee": holder if (ONCHAIN and live) else None,
        "mode": "onchain" if ONCHAIN else "simulated", **extra,
    }


def holds(note_id: str, key: str) -> bool:
    n = DB["notes"].get(note_id)
    return bool(n and key and secrets.compare_digest(n["keyHash"], sha256(key)))


def prove_holder(note_id: str, q: dict) -> dict:
    """The caller must hold the note right now."""
    st = note_status(note_id)
    if ONCHAIN:
        ts, sig = q.get("ts", ""), q.get("sig", "")
        need(ts.isdigit() and abs(now() - int(ts)) < 600, "stale or missing timestamp", 401)
        try:
            who = ethsig.recover_personal_sign(f"cast-soul:{note_id}:{ts}", sig)
        except ValueError as e:
            raise Bad(f"bad signature: {e}", 401)
        need(st["licensee"] and who == st["licensee"].lower(),
             "the signer is not the current licensee of this note", 403)
    else:
        need(holds(note_id, q.get("key", "")), "wrong note key", 403)
    return st


def deliver_soul(note_id: str, q: dict) -> dict:
    st = prove_holder(note_id, q)
    need(st["valid"], f"this note has {st['status']}; the license is over", 403)
    need(st["personaId"], "persona is not listed on this server", 404)
    p = DB["personas"][st["personaId"]]
    need(not p["deleted"], "this character has been deleted at the person's request", 410)
    c = json.loads((DATA / "souls" / f"{p['id']}.json").read_text())
    c["system"] = conduct_paragraph(p["taboos"]) + "\n\n" + c.get("system", "")
    c["license"] = {
        "note": note_id, "persona": p["name"], "expiresAt": st["expiresAt"],
        "termsHash": st["termsHash"], "terms": f"{BASE_URL}/#/legal/customer",
        "conduct": CONDUCT, "decline": p["taboos"],
        "recheck": f"{BASE_URL}/api/verify/{note_id}",
        "experienceLog": f"{BASE_URL}/api/experience/{note_id}",
        "notice": "Confidential. The end date can move earlier if the person withdraws: "
                  "recheck daily. Delete when the note ends. Not for model training.",
    }
    return c


def checkout(body: dict) -> dict:
    need(not ONCHAIN, "this server is in on-chain mode; pay the contract from a wallet")
    need(body.get("acceptTerms") is True, "you must accept the NPC Customer License")
    items = body.get("items")
    need(isinstance(items, list) and items, "cart is empty")
    terms, issued, total, notes = customer_terms_hash(), now(), 0, []
    with LOCK:
        plan = []
        for it in items:
            p = DB["personas"].get(str(it.get("personaId")))
            need(p, "unknown persona", 404)
            need(is_open(p), f"{p['name']} is not accepting new licenses", 409)
            try:
                days, qty = int(it.get("termDays")), int(it.get("qty", 1))
            except (TypeError, ValueError):
                raise Bad("term and quantity must be whole numbers")
            need(1 <= days <= p["maxTermDays"],
                 f"{p['name']} licenses for at most {p['maxTermDays']} days")
            need(issued + days * 86400 <= p["consentEnds"],
                 f"{p['name']}'s consent term ends before a {days}-day note would", 409)
            need(1 <= qty <= 500, "quantity must be 1 to 500")
            plan.append((p, days, qty))
        need(sum(q for _, _, q in plan) <= 2000, "at most 2000 notes per order")
        for p, days, qty in plan:
            price = int(p["priceWei"]) * days
            for _ in range(qty):
                nid, key = str(DB["nextNote"]), secrets.token_urlsafe(24)
                DB["nextNote"] += 1
                DB["notes"][nid] = {
                    "id": nid, "personaId": p["id"], "issuedAt": issued,
                    "expiresAt": issued + days * 86400, "revoked": False, "refunded": False,
                    "termsHash": terms, "paidWei": str(price), "keyHash": sha256(key),
                }
                p["sold"] += 1
                total += price
                notes.append({"id": nid, "key": key})
        save()
    return {"notes": notes, "total": wei_to_eth(total), "termsHash": terms,
            "mode": "simulated"}


def refund(note_id: str, body: dict) -> dict:
    """Unearned days come back to the holder when a note is ended early."""
    need(not ONCHAIN, "call refund(note) on the contract")
    with LOCK:
        need(holds(note_id, str(body.get("key", ""))), "wrong note key", 403)
        n = DB["notes"][note_id]
        need(now() >= end_of(n), "the note has not ended yet")
        amount = refundable(n)
        need(amount, "nothing to refund: the note ran its full term or was already refunded")
        n["refunded"] = True
        save()
    return {"id": note_id, "refunded": wei_to_eth(amount)}


# ------------------------------------------------------------ resale channel
def exchange_book() -> list:
    out = []
    for nid, a in list(DB["asks"].items()):
        n = DB["notes"][nid]
        p = DB["personas"][n["personaId"]]
        if n["revoked"] or now() >= end_of(n):
            continue
        out.append({"id": nid, "personaId": p["id"], "persona": p["name"],
                    "price": wei_to_eth(a["priceWei"]), "priceWei": a["priceWei"],
                    "endsAt": end_of(n), "termsHash": n["termsHash"],
                    "royalty": wei_to_eth(int(a["priceWei"]) * RESALE_BPS // 10_000)})
    return out


def exchange_list(body: dict) -> dict:
    need(not ONCHAIN, "list on the CastExchange contract")
    nid = str(body.get("id", ""))
    price = eth_to_wei(body.get("price"))
    need(price > 0, "set a price above zero")
    with LOCK:
        need(holds(nid, str(body.get("key", ""))), "wrong note key", 403)
        n = DB["notes"][nid]
        need(not n["revoked"] and now() < end_of(n), "an ended note has nothing left to sell")
        need(not DB["personas"][n["personaId"]]["endsAt"],
             "this person has withdrawn; their notes are no longer sold", 409)
        DB["asks"][nid] = {"priceWei": str(price), "listedAt": now()}
        save()
    return {"id": nid, "price": wei_to_eth(price)}


def exchange_cancel(body: dict) -> dict:
    nid = str(body.get("id", ""))
    with LOCK:
        need(holds(nid, str(body.get("key", ""))), "wrong note key", 403)
        need(DB["asks"].pop(nid, None), "that note is not listed", 404)
        save()
    return {"id": nid, "cancelled": True}


def exchange_buy(body: dict) -> dict:
    """The only way a note changes hands: the buyer accepts the terms the
    note was issued under, and the person is paid a share of the price."""
    need(not ONCHAIN, "buy on the CastExchange contract")
    nid = str(body.get("id", ""))
    with LOCK:
        a, n = DB["asks"].get(nid), DB["notes"].get(nid)
        need(a and n, "that note is not listed", 404)
        need(not n["revoked"] and now() < end_of(n), "that note has ended", 409)
        need(body.get("acceptTerms") is True and body.get("termsHash") == n["termsHash"],
             "accept the customer terms this note was issued under")
        price = int(a["priceWei"])
        royalty = price * RESALE_BPS // 10_000
        p = DB["personas"][n["personaId"]]
        p["royaltyWei"] = str(int(p["royaltyWei"]) + royalty)
        key = secrets.token_urlsafe(24)
        n["keyHash"] = sha256(key)          # the seller's key stops working here
        del DB["asks"][nid]
        DB["sales"].append({"note": nid, "at": now(), "priceWei": str(price),
                            "royaltyWei": str(royalty), "termsAccepted": n["termsHash"]})
        save()
    return {"id": nid, "key": key, "paid": wei_to_eth(price),
            "royalty": wei_to_eth(royalty)}


def log_experience(note_id: str, body: dict) -> dict:
    q = {k: str(body.get(k, "")) for k in ("key", "sig", "ts")}
    st = prove_holder(note_id, q)
    need(not st["revoked"] and (st["valid"] or (
        not ONCHAIN and now() < st["expiresAt"] + EXPERIENCE_GRACE)),
        "the window for returning this log has closed", 403)
    need(st["personaId"], "persona is not listed on this server", 404)
    entries = [str(e).strip()[:2000] for e in (body.get("entries") or []) if str(e).strip()]
    need(entries and len(entries) <= 500, "send 1 to 500 entries")
    with LOCK:
        p = DB["personas"][st["personaId"]]
        need(not p["endsAt"], "this person has withdrawn; nothing more is collected", 409)
        need(len(p["experience"]) + len(entries) <= 20000, "experience log is full", 413)
        p["experience"] += [{"note": note_id, "at": now(), "text": e} for e in entries]
        save()
    return {"accepted": len(entries), "pendingReview": True}


def control(pid: str, body: dict) -> dict:
    """The person's switches. On-chain these are calls from the participant
    wallet; here they are gated by the key issued at signing."""
    with LOCK:
        p = DB["personas"].get(pid)
        need(p and p["controllerKeyHash"] and secrets.compare_digest(
            p["controllerKeyHash"], sha256(str(body.get("controllerKey", "")))),
            "wrong controller key", 403)
        if body.get("withdraw") is True:
            need(not p["withdrawnAt"], "consent is already withdrawn", 409)
            p["withdrawnAt"] = now()
            p["endsAt"] = now() + WIND_DOWN
            for nid in [k for k, n in DB["notes"].items() if n["personaId"] == pid]:
                DB["asks"].pop(nid, None)   # nothing of theirs stays on sale
        need(not p["endsAt"] or body.get("withdraw") is True,
             "consent has been withdrawn; this persona is closed", 409)
        if "paused" in body:
            p["paused"] = bool(body["paused"])
        if "pricePerDay" in body:
            p["priceWei"] = str(eth_to_wei(body["pricePerDay"]))
        if body.get("payee") in ("principal", "agent"):
            p["payees"][0]["agent"] = body["payee"] == "agent"
        save()
        return public_persona(p)


# ------------------------------------------------------------------- oauth
def http_json(url, data=None, headers=None):
    headers = {"User-Agent": "cast/0.1", "Accept": "application/json", **(headers or {})}
    body = urllib.parse.urlencode(data).encode() if data else None
    try:
        with urllib.request.urlopen(urllib.request.Request(url, body, headers),
                                    timeout=15) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        raise Bad(f"identity provider refused the request ({e.code})", 502)
    except (urllib.error.URLError, TimeoutError, ValueError):
        raise Bad("could not reach the identity provider", 502)


def oauth_start(provider: str, d: dict) -> str:
    cfg = PROVIDERS.get(provider)
    need(cfg and cfg["id"], f"signing with {provider} is not configured", 400)
    state, verifier = secrets.token_urlsafe(24), secrets.token_urlsafe(48)
    challenge = base64.urlsafe_b64encode(
        hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
    with LOCK:
        cutoff = now() - 900
        for key in [k for k, v in OAUTH_STATES.items() if v["at"] < cutoff]:
            del OAUTH_STATES[key]
        OAUTH_STATES[state] = {"provider": provider, "draft": d["id"],
                               "token": d["token"], "verifier": verifier, "at": now()}
    return cfg["auth"] + "?" + urllib.parse.urlencode({
        "response_type": "code", "client_id": cfg["id"],
        "redirect_uri": f"{BASE_URL}/api/sign/callback/{provider}",
        "scope": cfg["scope"], "state": state,
        "code_challenge": challenge, "code_challenge_method": "S256",
    })


def oauth_finish(provider: str, q: dict) -> tuple:
    with LOCK:
        st = OAUTH_STATES.pop(q.get("state", ""), None)
    need(st and st["provider"] == provider and now() - st["at"] < 900,
         "sign-in expired; start again", 400)
    need(q.get("code"), q.get("error_description") or "sign-in was cancelled", 400)
    cfg = PROVIDERS[provider]
    form = {"grant_type": "authorization_code", "code": q["code"],
            "redirect_uri": f"{BASE_URL}/api/sign/callback/{provider}",
            "code_verifier": st["verifier"], "client_id": cfg["id"]}
    headers = {}
    if provider == "x" and cfg["secret"]:
        basic = base64.b64encode(f"{cfg['id']}:{cfg['secret']}".encode()).decode()
        headers["Authorization"] = "Basic " + basic
    elif cfg["secret"]:
        form["client_secret"] = cfg["secret"]
    token = http_json(cfg["token"], form, headers).get("access_token")
    need(token, "identity provider returned no token", 502)
    me = http_json(cfg["me"], headers={"Authorization": "Bearer " + token})
    if provider == "x":
        u = me.get("data") or {}
        need(u.get("id") and u.get("username"), "X returned no account", 502)
        identity = {"provider": "x", "label": "X", "sub": str(u["id"]),
                    "handle": "@" + u["username"], "name": clean(u.get("name"), 80)}
    else:
        need(me.get("sub") and me.get("email_verified"),
             "Google account has no verified email", 403)
        identity = {"provider": "google", "label": "Google", "sub": str(me["sub"]),
                    "handle": me["email"], "name": clean(me.get("name"), 80)}
    return get_draft(st["draft"], st["token"]), identity


# -------------------------------------------------------------------- http
class Handler(BaseHTTPRequestHandler):
    server_version = "cast/" + VERSION

    def log_message(self, fmt, *args):
        # Query strings can carry note keys and OAuth codes; never log them.
        sys.stderr.write("%s %s\n" % (self.command, self.path.split("?")[0]))

    def send(self, code, body, ctype="application/json", headers=None):
        if not isinstance(body, (bytes, str)):
            body = json.dumps(body)
        if isinstance(body, str):
            body = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def redirect(self, url):
        self.send(302, b"", headers={"Location": url})

    def body(self) -> dict:
        n = int(self.headers.get("Content-Length") or 0)
        need(0 < n <= MAX_BODY, "request body missing or too large", 413)
        try:
            out = json.loads(self.rfile.read(n))
        except ValueError:
            raise Bad("body must be JSON")
        need(isinstance(out, dict), "body must be a JSON object")
        return out

    def meta(self):
        return self.client_address[0], self.headers.get("User-Agent", "")

    def route(self, method):
        url = urllib.parse.urlsplit(self.path)
        q = {k: v[0] for k, v in urllib.parse.parse_qs(url.query).items()}
        parts = [p for p in url.path.split("/") if p]
        try:
            self.dispatch(method, parts, q)
        except Bad as e:
            self.send(e.code, {"error": str(e)})
        except Exception as e:  # noqa: BLE001 -- last resort, keep the server up
            sys.stderr.write(f"error: {type(e).__name__}: {e}\n")
            self.send(500, {"error": "internal error"})

    def do_GET(self):
        self.route("GET")

    def do_POST(self):
        self.route("POST")

    def dispatch(self, method, parts, q):
        if method == "GET" and parts in ([], ["world"]):
            page = "world.html" if parts else "index.html"
            return self.send(200, (HERE / page).read_bytes(), "text/html; charset=utf-8")
        if method == "GET" and len(parts) == 2 and parts[0] == "legal":
            need(parts[1] in ("customer-license.md", "likeness-license.md",
                              "drafting-notes.md"), "not found", 404)
            return self.send(200, (HERE / "legal" / parts[1]).read_bytes(),
                             "text/markdown; charset=utf-8")
        need(parts and parts[0] == "api", "not found", 404)
        parts = parts[1:]
        key = (method, parts[0] if parts else "")

        if key == ("GET", "config"):
            return self.send(200, {
                "version": VERSION, "feeBps": FEE_BPS, "onchain": ONCHAIN,
                "contract": CONTRACT, "chainId": CHAIN_ID,
                "providers": [{"id": k, "label": PROVIDERS[k]["label"]}
                              for k in LIVE_PROVIDERS],
                "devSigner": DEV_SIGNER, "termsHash": customer_terms_hash(),
                "affirmations": AFFIRMATIONS, "selIssue": SEL_ISSUE,
                "topicIssued": TOPIC_ISSUED, "maxTermDays": CONSENT_DAYS,
                "consentDays": CONSENT_DAYS, "windDownDays": WIND_DOWN // 86400,
                "resaleBps": RESALE_BPS, "exchange": EXCHANGE,
            })
        if key == ("GET", "personas"):
            with LOCK:
                purge()
                return self.send(200, [public_persona(p)
                                       for p in DB["personas"].values()])
        if key == ("GET", "agreement") and parts[1:] == ["customer"]:
            return self.send(200, {"markdown": customer_license(),
                                   "hash": customer_terms_hash()})
        if key == ("GET", "agreement") and parts[1:] == ["likeness"]:
            blank = {"principalName": "[Principal]", "name": "[Persona]",
                     "source": "inferred", "sourceRef": "[account or file]",
                     "soulHash": "[hash]", "priceWei": "0", "maxTermDays": "[days]",
                     "payees": [{"to": "[wallet]", "bps": 10000}],
                     "controllerAddress": "[wallet]", "taboos": []}
            return self.send(200, {"markdown": likeness_license(blank, "[signature]")})
        if key == ("POST", "drafts"):
            d = create_draft(self.body())
            return self.send(200, {
                "draftId": d["id"], "token": d["token"], "soulHash": d["soulHash"],
                "requiredProvider": d["requiredProvider"],
                "markdown": likeness_license(d, "(completed when you sign)"),
            })
        if key == ("GET", "sign") and parts[1:] == ["start"]:
            need(q.get("affirm") == "1", "affirm the statements before signing")
            with LOCK:
                d = get_draft(q.get("draft"), q.get("token"))
            return self.redirect(oauth_start(q.get("provider", ""), d))
        if key == ("GET", "sign") and len(parts) == 3 and parts[1] == "callback":
            try:
                d, identity = oauth_finish(parts[2], q)
                out = finalize(d, identity, *self.meta())
            except Bad as e:
                return self.redirect("/#/list?error=" + urllib.parse.quote(str(e)))
            return self.redirect(f"/#/signed/{out['personaId']}/{out['controllerKey']}")
        if key == ("POST", "sign") and parts[1:] == ["dev"]:
            need(DEV_SIGNER, "the development signer is off", 403)
            need(self.client_address[0] in ("127.0.0.1", "::1"), "loopback only", 403)
            b = self.body()
            need(b.get("affirm") is True, "affirm the statements before signing")
            name = clean(b.get("name"), 80)
            need(name, "type the name to sign as")
            with LOCK:
                d = get_draft(b.get("draft"), b.get("token"))
            identity = {"provider": "dev", "label": "development signer", "sub": "dev",
                        "handle": "@" + d["handle"] if d["handle"] else name, "name": name}
            return self.send(200, finalize(d, identity, *self.meta()))
        if key == ("POST", "checkout"):
            return self.send(200, checkout(self.body()))
        if key == ("GET", "verify") and len(parts) == 2:
            with LOCK:
                st = note_status(parts[1])
                if "key" in q:
                    st["held"] = holds(parts[1], q["key"])
                return self.send(200, st)
        if key == ("GET", "soul") and len(parts) == 2:
            with LOCK:
                soul = deliver_soul(parts[1], q)
            return self.send(200, json.dumps(soul, indent=1, ensure_ascii=False))
        if key == ("POST", "notes") and len(parts) == 3 and parts[2] == "refund":
            return self.send(200, refund(parts[1], self.body()))
        if key == ("GET", "exchange") and len(parts) == 1:
            with LOCK:
                return self.send(200, exchange_book())
        if key == ("POST", "exchange") and len(parts) == 2:
            act = {"list": exchange_list, "cancel": exchange_cancel, "buy": exchange_buy}
            need(parts[1] in act, "not found", 404)
            return self.send(200, act[parts[1]](self.body()))
        if key == ("POST", "experience") and len(parts) == 2:
            return self.send(200, log_experience(parts[1], self.body()))
        if key == ("POST", "personas") and len(parts) == 3 and parts[2] == "control":
            return self.send(200, control(parts[1], self.body()))
        raise Bad("not found", 404)


def cli(argv):
    load()
    if argv[0] == "link" and len(argv) == 3:
        DB["personas"][argv[1]]["chainId"] = int(argv[2])
        save()
        print(f"listing {argv[1]} -> on-chain persona {argv[2]}")
    elif argv[0] == "register-cmd" and len(argv) == 2:
        p = DB["personas"][argv[1]]
        need(p["consentCommit"], "specimens have no signed consent to anchor")
        # Hashes and wallets only: nothing personal is written on-chain.
        reg = (f"({p['controllerAddress']},{0 if p['source'] == 'testament' else 1},"
               f"{p['priceWei']},{p['maxTermDays']},{CONSENT_DAYS},0x{p['formHash']},"
               f"0x{p['consentCommit']},0x{p['characterCommit']},"
               f"[{','.join(x['to'] for x in p['payees'])}],"
               f"[{','.join(str(x['bps']) for x in p['payees'])}])")
        print("cast send $CAST_CONTRACT 'registerPersona((address,uint8,uint96,uint32,"
              f"uint32,bytes32,bytes32,bytes32,address[],uint16[]))' '{reg}' "
              "--rpc-url $CAST_RPC --account steward")
    else:
        sys.exit(__doc__)


def main():
    if len(sys.argv) > 1:
        return cli(sys.argv[1:])
    load()
    mode = f"on-chain ({CONTRACT})" if ONCHAIN else "simulated ledger"
    signers = [PROVIDERS[k]["label"] for k in LIVE_PROVIDERS] + (
        ["development signer"] if DEV_SIGNER else [])
    print(f"Testament Cast on {BASE_URL}  |  {mode}  |  sign with: "
          f"{', '.join(signers) or 'nothing configured'}")
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
