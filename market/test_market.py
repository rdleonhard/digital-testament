#!/usr/bin/env python3
"""End-to-end test of the Cast server on a throwaway data directory.

    python3 market/test_market.py            # simulated ledger
    python3 market/test_market.py --onchain  # also: anvil + the real contract

Stdlib only. The on-chain run needs Foundry (anvil, forge, cast) on PATH.
"""
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
A1 = "0x00000000000000000000000000000000000000a1"
B2 = "0x00000000000000000000000000000000000000b2"
# anvil's well-known development accounts; worthless outside a local chain
STEWARD_PK = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
BUYER_PK = "0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d"
BUYER = "0x70997970C51812dc3A010C7d01b50e0d17dc79C8"
OTHER_PK = "0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a"
OTHER = "0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC"


class Client:
    def __init__(self, port):
        self.base = f"http://127.0.0.1:{port}/api/"

    def call(self, path, body=None):
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(self.base + path, data,
                                     {"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=10) as r:
                return r.status, json.load(r)
        except urllib.error.HTTPError as e:
            return e.code, json.load(e)


def serve(port, data, extra=None):
    env = {**os.environ, "MARKET_PORT": str(port), "MARKET_DATA": data,
           "X_CLIENT_ID": "", "GOOGLE_CLIENT_ID": "", **(extra or {})}
    proc = subprocess.Popen([sys.executable, str(HERE / "server.py")], env=env,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    c = Client(port)
    for _ in range(50):
        try:
            c.call("config")
            return proc, c
        except OSError:
            time.sleep(0.1)
    proc.kill()
    raise SystemExit("server did not start")


def check(cond, what):
    print(("  ok   " if cond else "  FAIL ") + what)
    if not cond:
        raise SystemExit(1)


def listing(c, **over):
    body = {"source": "inferred", "principalName": "Test Person", "handle": "@test_person",
            "bio": "Tester.", "samplePosts": ["hello | world", "second\npost"],
            "taboos": ["my `ex`"], "pricePerDay": "0.002", "maxTermDays": 365,
            "payee": "agent", "payeeAddress": A1, "controllerAddress": B2, **over}
    return c.call("drafts", body)


def age(tmp, sub, port, edit, extra=None):
    """Stop the server, let `edit` rewrite the store (to move time), restart."""
    store = Path(tmp) / sub / "store.json"
    db = json.loads(store.read_text())
    edit(db)
    store.write_text(json.dumps(db))
    return serve(port, f"{tmp}/{sub}", extra)


def shift(db, seconds):
    """Make everything in the store `seconds` older."""
    for n in db["notes"].values():
        n["issuedAt"] -= seconds
        n["expiresAt"] -= seconds
    for p in db["personas"].values():
        for k in ("signedAt", "consentEnds"):
            p[k] -= seconds
        for k in ("withdrawnAt", "endsAt"):
            if p[k]:
                p[k] -= seconds


DAY = 86400


def near(amount, want, slack=0.0001):
    """Amounts earned by the second drift with the test's own running time."""
    return abs(float(amount) - want) <= slack


def simulated(tmp):
    print("simulated ledger")
    proc, c = serve(8793, tmp + "/sim")
    try:
        _, cfg = c.call("config")
        check(cfg["devSigner"] and not cfg["onchain"] and not cfg["providers"], "config")
        _, people = c.call("personas")
        check(len(people) == 3 and all(p["specimen"] and p["active"] for p in people), "three specimens seeded")

        check(c.call("checkout", {"items": [{"personaId": "1", "termDays": 30, "qty": 1}]})[0] == 400,
              "checkout refused without accepting the terms")
        code, out = c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": "1", "termDays": 30, "qty": 2},
            {"personaId": "2", "termDays": 90, "qty": 1}]})
        check(code == 200 and len(out["notes"]) == 3 and out["total"] == "0.375", "bulk checkout")
        n = out["notes"][0]
        code, soul = c.call(f"soul/{n['id']}?key={n['key']}")
        check(code == 200 and soul["system"].startswith("CAST LICENSE CONDUCT"), "character delivered with conduct")
        check(all(not ex[0]["content"]["text"].startswith("[") for ex in soul["messageExamples"]),
              "sealed messages stripped from the testament")
        check(c.call(f"soul/{n['id']}?key=nope")[0] == 403, "wrong key refused")
        check(c.call(f"notes/{n['id']}/transfer", {"key": n["key"]})[0] == 404,
              "no hand-to-hand transfer: notes move only through the channel")
        check(c.call(f"experience/{n['id']}", {"key": n["key"], "entries": ["Learned a thing."]})[0] == 200,
              "experience log accepted")
        check(c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": "2", "termDays": 366, "qty": 1}]})[0] == 400, "term above the person's maximum refused")
        check(c.call("personas")[1][0]["earned"] == "0", "nothing is earned up front")

        # ---- resale channel
        ask = {"id": n["id"], "key": n["key"], "price": "0.1"}
        check(c.call("exchange/list", {**ask, "key": "x"})[0] == 403, "only the holder can list")
        check(c.call("exchange/list", ask)[0] == 200, "note listed for resale")
        _, book = c.call("exchange")
        check(len(book) == 1 and book[0]["royalty"] == "0.005", "order book shows the person's 5%")
        check(c.call("exchange/buy", {"id": n["id"], "acceptTerms": True, "termsHash": "00"})[0] == 400,
              "buyer must accept the terms the note was issued under")
        code, got = c.call("exchange/buy", {"id": n["id"], "acceptTerms": True,
                                            "termsHash": book[0]["termsHash"]})
        check(code == 200 and got["royalty"] == "0.005", "resale completes")
        check(c.call(f"soul/{n['id']}?key={n['key']}")[0] == 403, "seller locked out after resale")
        check(c.call(f"soul/{n['id']}?key={got['key']}")[0] == 200, "buyer is the licensee")
        check(near(c.call("personas")[1][0]["earned"], 0.005), "the person was paid on the resale")
        check(c.call("exchange")[1] == [], "ask cleared")

        # ---- time passes: earned by the day, then expiry
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 15 * DAY))
        st = c.call(f"verify/{n['id']}?key={got['key']}")[1]
        check(st["held"] and near(st["earned"], 0.06) and st["paid"] == "0.12", "half the term, half earned")
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 16 * DAY))
        check(c.call(f"verify/{n['id']}")[1]["status"] == "ended", "note ends on its date")
        check(c.call(f"soul/{n['id']}?key={got['key']}")[0] == 403, "ended note delivers nothing")
        check(c.call("exchange/list", {"id": n["id"], "key": got["key"], "price": "1"})[0] == 400,
              "ended note cannot be sold")
        check(c.call(f"notes/{n['id']}/refund", {"key": got["key"]})[0] == 400, "no refund for a full term")

        # ---- listing and signature
        code, d = listing(c)
        check(code == 200 and d["requiredProvider"] == "x", "inferred draft requires X")
        row = [l for l in d["markdown"].split("\n") if l.startswith("| Topics")][0]
        check("`" not in row.split("|")[2], "user text cannot inject markdown into the agreement")
        check(c.call("sign/dev", {"draft": d["draftId"], "token": d["token"], "name": "T"})[0] == 400,
              "signing refused without affirmation")
        check(c.call("sign/dev", {"draft": d["draftId"], "token": "wrong", "name": "T", "affirm": True})[0] == 404,
              "signing refused with a wrong draft token")
        code, signed = c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                           "name": "Test Person", "affirm": True})
        check(code == 200, "dev signature recorded")
        pid, ckey = signed["personaId"], signed["controllerKey"]
        rec = json.loads((Path(tmp) / "sim" / "signatures" / f"{pid}.json").read_text())
        check("DEVELOPMENT SIGNATURE" in rec["text"] and len(rec["salt"]) == 32,
              "signature record stores the exact text, marked unverified, with its salt")
        mine = [p for p in c.call("personas")[1] if p["id"] == pid][0]
        check(mine["consentCommit"] != rec["consentHash"] and rec["consentHash"] not in json.dumps(mine),
              "only a salted commitment is published, never the record hash")
        check(c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                  "name": "x", "affirm": True})[0] == 404, "a draft signs once")
        check(listing(c, handle="not a handle!")[0] == 400, "bad handle refused")
        check(listing(c, payeeAddress="0x12")[0] == 400, "bad wallet refused")
        check(listing(c, pricePerDay="-1")[0] == 400, "negative price refused")
        check(listing(c, maxTermDays=731)[0] == 400, "a note cannot outlast the consent term")
        code, d2 = listing(c, split=[{"to": B2, "pct": "30"}, {"to": A1, "pct": 20}])
        check(code == 200 and "50% to" in d2["markdown"] and "30% to" in d2["markdown"],
              "share can be split across payees")
        check(listing(c, split=[{"to": B2, "pct": 100}])[0] == 400, "split cannot exceed the whole")

        # ---- withdrawal: sales stop now, notes end in 30 days, refunds, deletion
        buy = {"acceptTerms": True, "items": [{"personaId": pid, "termDays": 100, "qty": 1}]}
        held = c.call("checkout", buy)[1]["notes"][0]
        c.call("exchange/list", {"id": held["id"], "key": held["key"], "price": "0.01"})
        check(c.call(f"personas/{pid}/control", {"controllerKey": "wrong", "withdraw": True})[0] == 403,
              "only the person can withdraw consent")
        check(c.call(f"personas/{pid}/control", {"controllerKey": ckey, "paused": True})[1]["status"] == "paused",
              "person pauses sales")
        check(c.call("checkout", buy)[0] == 409, "no sales while paused")
        c.call(f"personas/{pid}/control", {"controllerKey": ckey, "paused": False})
        _, w = c.call(f"personas/{pid}/control", {"controllerKey": ckey, "withdraw": True})
        check(w["status"] == "withdrawn" and not w["active"], "consent withdrawn")
        check(c.call("checkout", buy)[0] == 409, "no new notes after withdrawal")
        check(c.call("exchange")[1] == [], "withdrawn persona's notes leave the resale market")
        check(c.call("exchange/list", {"id": held["id"], "key": held["key"], "price": "0.01"})[0] == 409,
              "and cannot be listed again")
        st = c.call(f"verify/{held['id']}")[1]
        check(st["valid"] and st["endedEarly"] and near(st["refundable"], 0.14),
              "running note winds down: 30 of 100 days kept, 70 refundable")
        check(c.call(f"soul/{held['id']}?key={held['key']}")[0] == 200, "still served during wind-down")
        check(c.call(f"notes/{held['id']}/refund", {"key": held["key"]})[0] == 400, "no refund before it ends")
        check(c.call(f"personas/{pid}/control", {"controllerKey": ckey, "paused": False})[0] == 409,
              "withdrawal cannot be quietly reversed")
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 31 * DAY))
        check(c.call(f"soul/{held['id']}?key={held['key']}")[0] == 403, "ended at the wind-down date")
        code, r = c.call(f"notes/{held['id']}/refund", {"key": held["key"]})
        check(code == 200 and near(r["refunded"], 0.14), "holder refunded the unused days")
        check(c.call(f"notes/{held['id']}/refund", {"key": held["key"]})[0] == 400, "refund pays once")
        mine = [p for p in c.call("personas")[1] if p["id"] == pid][0]
        check(near(mine["earned"], 0.057), "the person keeps what was earned (30 days less 5%)")
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 31 * DAY))
        mine = [p for p in c.call("personas")[1] if p["id"] == pid][0]
        gone = not (Path(tmp) / "sim" / "souls" / f"{pid}.json").exists() \
            and not (Path(tmp) / "sim" / "signatures" / f"{pid}.json").exists()
        check(mine["deleted"] and gone and "Test" not in json.dumps(mine),
              "30 days later the character and the signed record are deleted")

        # ---- consent expires
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 650 * DAY))
        check(c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": "3", "termDays": 30, "qty": 1}]})[0] == 409, "no note may outlast the consent term")
        proc.terminate(); proc.wait()
        proc, c = age(tmp, "sim", 8793, lambda db: shift(db, 30 * DAY))
        check(c.call("personas")[1][2]["status"] == "expired", "consent expires without renewal")
        leaked = json.dumps(c.call("personas")[1])
        check(ckey not in leaked and "controllerKey" not in leaked and A1 not in leaked,
              "no secrets or wallets in the public listing")
    finally:
        proc.terminate()


def run(*cmd, cwd=None):
    out = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if out.returncode:
        raise SystemExit(f"{' '.join(cmd[:3])} failed:\n{out.stderr[-800:]}")
    return out.stdout.strip()


def onchain(tmp):
    print("on-chain (anvil)")
    rpc = "http://127.0.0.1:8546"
    anvil = subprocess.Popen(["anvil", "--port", "8546", "--silent"])
    proc = None
    sol = HERE.parent / "constellation"
    try:
        time.sleep(1.5)
        # list a persona on a plain server first, so there is signed consent to anchor
        proc, c = serve(8794, tmp + "/chain")
        _, d = listing(c, pricePerDay="0.001", split=[{"to": B2, "pct": 25}])
        _, signed = c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                        "name": "Test Person", "affirm": True})
        pid = signed["personaId"]
        terms = c.call("config")[1]["termsHash"]
        proc.terminate(); proc.wait()

        def deploy(name, *args):
            out = run("forge", "create", f"src/{name}.sol:{name}", "--rpc-url", rpc,
                      "--private-key", STEWARD_PK, "--broadcast",
                      *(("--constructor-args", *args) if args else ()), cwd=sol)
            return [l.split()[-1] for l in out.splitlines() if l.startswith("Deployed to:")][0]

        def send(pk, to, sig, *args, value=None):
            run("cast", "send", to, sig, *args, *(("--value", value) if value else ()),
                "--rpc-url", rpc, "--private-key", pk)

        def view(to, sig, *args):
            return run("cast", "call", to, sig, *args, "--rpc-url", rpc).split()[0]

        receipt = deploy("ConsentReceipt")
        contract = deploy("NPCLicense", "500", "0x" + terms, receipt)
        exchange = deploy("CastExchange", contract)
        send(STEWARD_PK, receipt, "bind(address)", contract)
        send(STEWARD_PK, contract, "setChannel(address,bool)", exchange, "true")

        env = {**os.environ, "MARKET_DATA": tmp + "/chain", "CAST_CONTRACT": contract, "CAST_RPC": rpc}
        cmd = subprocess.run([sys.executable, str(HERE / "server.py"), "register-cmd", pid],
                             env=env, capture_output=True, text=True).stdout.strip()
        check("Test" not in cmd and "test_person" not in cmd, "registration carries no name or handle")
        cmd = cmd.replace("--account steward", f"--private-key {STEWARD_PK}")
        subprocess.run(cmd, shell=True, check=True, env=env, capture_output=True)
        subprocess.run([sys.executable, str(HERE / "server.py"), "link", pid, "1"],
                       env=env, check=True, capture_output=True)
        check(view(receipt, "ownerOf(uint256)(address)", "1").lower() == B2, "person holds the consent receipt")
        uri = view(receipt, "tokenURI(uint256)(string)", "1").strip('"')
        import base64
        meta = json.loads(base64.b64decode(uri.split(",", 1)[1]))
        svg = base64.b64decode(meta["image"].split(",", 1)[1]).decode()
        check(svg.startswith("<svg") and "CONSENT RECEIPT" in svg and "consent in force" in svg,
              "receipt certificate is drawn on-chain")
        (Path(tmp) / "receipt.svg").write_text(svg)

        proc, c = serve(8794, tmp + "/chain", {"CAST_CONTRACT": contract, "CAST_RPC": rpc,
                                               "CAST_CHAIN_ID": "31337", "CAST_EXCHANGE": exchange})
        cfg = c.call("config")[1]
        check(cfg["onchain"] and cfg["contract"] == contract, "server is in on-chain mode")
        check(c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": pid, "termDays": 1, "qty": 1}]})[0] == 400, "simulated checkout is off")
        send(BUYER_PK, contract, "issue(address,uint256[],uint32[])", BUYER, "[1]", "[100]",
             value=str(10**15 * 100))
        _, st = c.call("verify/1")
        check(st["valid"] and st["licensee"].lower() == BUYER.lower() and st["personaId"] == pid,
              "server reads the note from the contract")
        check(st["termsHash"] == terms, "note records the customer-terms hash")
        check(view(contract, "owed(address)(uint256)", A1) == "0", "nothing paid up front: the price sits in escrow")

        def soul(pk, note="1"):
            ts = str(int(time.time()))
            sig = run("cast", "wallet", "sign", "--private-key", pk, f"cast-soul:{note}:{ts}")
            return c.call(f"soul/{note}?ts={ts}&sig={sig}")
        code, body = soul(BUYER_PK)
        check(code == 200 and body["license"]["note"] == "1", "holder's signature releases the character")
        check(soul(OTHER_PK)[0] == 403, "a non-holder's signature is refused")
        check(c.call("soul/1?ts=1&sig=0x00")[0] == 401, "stale or malformed proof refused")

        # resale through the channel, and only through it
        out = subprocess.run(["cast", "send", contract, "transferFrom(address,address,uint256)", BUYER, OTHER,
                              "1", "--rpc-url", rpc, "--private-key", BUYER_PK], capture_output=True, text=True)
        check(out.returncode != 0, "a note cannot be handed over outside the channel")
        send(BUYER_PK, contract, "approve(address,uint256)", exchange, "1")
        send(BUYER_PK, exchange, "list(uint256,uint256)", "1", str(10**17))
        send(OTHER_PK, exchange, "buy(uint256,bytes32)", "1", "0x" + terms, value=str(10**17))
        check(soul(BUYER_PK)[0] == 403 and soul(OTHER_PK)[0] == 200, "license follows the note through the exchange")
        check(view(contract, "owed(address)(uint256)", A1) == str(10**17 * 5 // 100 * 75 // 100)
              and view(contract, "owed(address)(uint256)", B2) == str(10**17 * 5 // 100 * 25 // 100),
              "resale royalty split 75/25 between the person's payees")

        # time passes; the person withdraws; the holder is refunded
        def warp(seconds):
            run("cast", "rpc", "evm_increaseTime", str(seconds), "--rpc-url", rpc)
            run("cast", "rpc", "evm_mine", "--rpc-url", rpc)
        warp(10 * DAY)
        send(BUYER_PK, contract, "settle(uint256)", "1")
        got = int(view(contract, "owed(address)(uint256)", A1))
        check(abs(got - (10**16 * 95 // 100 * 75 // 100 + 10**17 * 5 // 100 * 75 // 100)) < 10**12,
              "ten days in, ten days' fee has been earned")
        PERSON_PK = None  # B2 is not an anvil key; impersonate the participant
        run("cast", "rpc", "anvil_impersonateAccount", B2, "--rpc-url", rpc)
        run("cast", "rpc", "anvil_setBalance", B2, "0xde0b6b3a7640000", "--rpc-url", rpc)
        run("cast", "send", contract, "withdrawConsent(uint256)", "1", "--rpc-url", rpc,
            "--from", B2, "--unlocked")
        check(view(contract, "isOpen(uint256)(bool)", "1") == "false", "withdrawal closes the persona at once")
        check(view(contract, "isValid(uint256)(bool)", "1") == "true", "the running note winds down")
        warp(30 * DAY + 5)
        check(view(contract, "isValid(uint256)(bool)", "1") == "false", "and ends thirty days later")
        send(OTHER_PK, contract, "refund(uint256)", "1")
        back = int(view(contract, "owed(address)(uint256)", OTHER))
        check(abs(back - 10**15 * 60) < 10**13, "holder reclaims about sixty unused days from escrow")
        check(c.call("verify/1")[1]["licensee"] is None, "server never names a licensee for an ended note")
        return (Path(tmp) / "receipt.svg").read_text()
    finally:
        if proc:
            proc.terminate()
        anvil.terminate()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        simulated(tmp)
        if "--onchain" in sys.argv:
            svg = onchain(tmp)
            if "--save-receipt" in sys.argv:
                (HERE / "receipt.sample.svg").write_text(svg)
    print("all passed")
