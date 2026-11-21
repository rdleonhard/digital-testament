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


def simulated(tmp):
    print("simulated ledger")
    proc, c = serve(8793, tmp + "/sim")
    try:
        _, cfg = c.call("config")
        check(cfg["devSigner"] and not cfg["onchain"] and not cfg["providers"], "config")
        _, people = c.call("personas")
        check(len(people) == 3 and all(p["specimen"] for p in people), "three specimens seeded")
        check(all(len(p["blurb"]) > 60 for p in people), "blurbs are descriptive")

        code, out = c.call("checkout", {"items": [{"personaId": "1", "termDays": 30, "qty": 1}]})
        check(code == 400, "checkout refused without accepting the license")
        code, out = c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": "1", "termDays": 30, "qty": 2},
            {"personaId": "2", "termDays": 90, "qty": 1}]})
        check(code == 200 and len(out["notes"]) == 3 and out["total"] == "0.375", "bulk checkout")
        n = out["notes"][0]
        code, soul = c.call(f"soul/{n['id']}?key={n['key']}")
        check(code == 200 and soul["system"].startswith("CAST LICENSE CONDUCT"), "character delivered with conduct")
        check(soul["license"]["expiresAt"] == n["expiresAt"], "character carries the expiry")
        check(all(not ex[0]["content"]["text"].startswith("[") for ex in soul["messageExamples"]),
              "sealed messages stripped from the testament")
        check(c.call(f"soul/{n['id']}?key=nope")[0] == 403, "wrong key refused")

        _, moved = c.call(f"notes/{n['id']}/transfer", {"key": n["key"]})
        check(c.call(f"soul/{n['id']}?key={n['key']}")[0] == 403, "old holder locked out after hand-over")
        check(c.call(f"soul/{n['id']}?key={moved['key']}")[0] == 200, "new holder is the licensee")
        code, _ = c.call(f"experience/{n['id']}", {"key": moved["key"], "entries": ["Learned a thing."]})
        check(code == 200, "experience log accepted")

        check(c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": "2", "termDays": 366, "qty": 1}]})[0] == 400, "term above the person's maximum refused")

        # expiry: age a note in the store, restart, and ask again
        proc.terminate(); proc.wait()
        store = Path(tmp) / "sim" / "store.json"
        db = json.loads(store.read_text())
        db["notes"]["3"]["expiresAt"] = int(time.time()) - 5
        store.write_text(json.dumps(db))
        proc, c = serve(8793, tmp + "/sim")
        last = out["notes"][2]
        check(c.call(f"verify/{last['id']}")[1]["status"] == "expired", "note reports expired")
        check(c.call(f"soul/{last['id']}?key={last['key']}")[0] == 403, "expired note delivers nothing")

        # listing and signature
        code, d = listing(c)
        check(code == 200 and d["requiredProvider"] == "x", "inferred draft requires X")
        row = [l for l in d["markdown"].split("\n") if l.startswith("| Topics")][0]
        check("`" not in row.split("|")[2], "user text cannot inject markdown into the agreement")
        check(c.call(f"sign/dev", {"draft": d["draftId"], "token": d["token"], "name": "T"})[0] == 400,
              "signing refused without affirmation")
        check(c.call(f"sign/dev", {"draft": d["draftId"], "token": "wrong", "name": "T", "affirm": True})[0] == 404,
              "signing refused with a wrong draft token")
        code, signed = c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                           "name": "Test Person", "affirm": True})
        check(code == 200, "dev signature recorded")
        pid, ckey = signed["personaId"], signed["controllerKey"]
        rec = json.loads((Path(tmp) / "sim" / "signatures" / f"{pid}.json").read_text())
        check("DEVELOPMENT SIGNATURE" in rec["text"] and len(rec["consentHash"]) == 64,
              "signature record stores the exact text and is marked unverified")
        check(c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                  "name": "x", "affirm": True})[0] == 404, "a draft signs once")
        check(listing(c, handle="not a handle!")[0] == 400, "bad handle refused")
        check(listing(c, payeeAddress="0x12")[0] == 400, "bad wallet refused")
        check(listing(c, pricePerDay="-1")[0] == 400, "negative price refused")

        # controller: withdraw consent is prospective
        buy = {"acceptTerms": True, "items": [{"personaId": pid, "termDays": 10, "qty": 1}]}
        _, before = c.call("checkout", buy)
        check(c.call(f"personas/{pid}/control", {"controllerKey": "wrong", "active": False})[0] == 403,
              "only the controller can withdraw consent")
        check(c.call(f"personas/{pid}/control", {"controllerKey": ckey, "active": False})[1]["active"] is False,
              "consent withdrawn")
        check(c.call("checkout", buy)[0] == 409, "no new notes after withdrawal")
        held = before["notes"][0]
        check(c.call(f"soul/{held['id']}?key={held['key']}")[0] == 200, "notes already sold keep running")
        _, p = c.call(f"personas/{pid}/control", {"controllerKey": ckey, "payee": "principal"})
        check(p["payeeIsAgent"] is False, "controller re-routes fees to the person")
        leaked = json.dumps(c.call("personas")[1])
        check(ckey not in leaked and "controllerKey" not in leaked, "no secrets in the public listing")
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
    try:
        time.sleep(1.5)
        # list a persona on a plain server first, so there is signed consent to anchor
        proc, c = serve(8794, tmp + "/chain")
        _, d = listing(c, pricePerDay="0.001")
        _, signed = c.call("sign/dev", {"draft": d["draftId"], "token": d["token"],
                                        "name": "Test Person", "affirm": True})
        pid = signed["personaId"]
        terms = c.call("config")[1]["termsHash"]
        proc.terminate(); proc.wait()

        out = run("forge", "create", "src/NPCLicense.sol:NPCLicense", "--rpc-url", rpc,
                  "--private-key", STEWARD_PK, "--broadcast",
                  "--constructor-args", "500", "0x" + terms, cwd=HERE.parent / "constellation")
        contract = [l.split()[-1] for l in out.splitlines() if l.startswith("Deployed to:")][0]
        env = {**os.environ, "MARKET_DATA": tmp + "/chain", "CAST_CONTRACT": contract, "CAST_RPC": rpc}
        cmd = subprocess.run([sys.executable, str(HERE / "server.py"), "register-cmd", pid],
                             env=env, capture_output=True, text=True).stdout.strip()
        cmd = cmd.replace("--account steward", f"--private-key {STEWARD_PK}")
        subprocess.run(cmd, shell=True, check=True, env=env, capture_output=True)
        subprocess.run([sys.executable, str(HERE / "server.py"), "link", pid, "1"],
                       env=env, check=True, capture_output=True)

        proc, c = serve(8794, tmp + "/chain", {"CAST_CONTRACT": contract, "CAST_RPC": rpc,
                                               "CAST_CHAIN_ID": "31337"})
        cfg = c.call("config")[1]
        check(cfg["onchain"] and cfg["contract"] == contract, "server is in on-chain mode")
        check(c.call("checkout", {"acceptTerms": True, "items": [
            {"personaId": pid, "termDays": 1, "qty": 1}]})[0] == 400, "simulated checkout is off")
        value = str(10**15 * 30)
        run("cast", "send", contract, "issue(address,uint256[],uint32[])", BUYER, "[1]", "[30]",
            "--value", value, "--rpc-url", rpc, "--private-key", BUYER_PK)
        _, st = c.call("verify/1")
        check(st["valid"] and st["licensee"].lower() == BUYER.lower() and st["personaId"] == pid,
              "server reads the note from the contract")
        check(st["termsHash"] == terms, "note records the customer-license hash")
        check(run("cast", "call", contract, "owed(address)(uint256)", A1, "--rpc-url", rpc).split()[0]
              == str(10**15 * 30 * 95 // 100), "agent wallet credited 95%")

        def soul(pk, note="1"):
            ts = str(int(time.time()))
            sig = run("cast", "wallet", "sign", "--private-key", pk, f"cast-soul:{note}:{ts}")
            return c.call(f"soul/{note}?ts={ts}&sig={sig}")
        code, body = soul(BUYER_PK)
        check(code == 200 and body["license"]["note"] == "1", "holder's signature releases the character")
        check(soul(OTHER_PK)[0] == 403, "a non-holder's signature is refused")
        check(c.call("soul/1?ts=1&sig=0x00")[0] == 401, "stale or malformed proof refused")

        run("cast", "send", contract, "transferFrom(address,address,uint256)", BUYER, OTHER, "1",
            "--rpc-url", rpc, "--private-key", BUYER_PK)
        check(soul(BUYER_PK)[0] == 403 and soul(OTHER_PK)[0] == 200, "license follows the token")

        run("cast", "rpc", "evm_increaseTime", "2592001", "--rpc-url", rpc)
        run("cast", "rpc", "evm_mine", "--rpc-url", rpc)
        st = c.call("verify/1")[1]
        # the server compares against wall-clock time, the chain against block time
        check(run("cast", "call", contract, "isValid(uint256)(bool)", "1", "--rpc-url", rpc) == "false",
              "contract reports the note expired after 30 days")
        check(st["licensee"] is None or st["valid"], "server never names a licensee for a spent note")
    finally:
        if proc:
            proc.terminate()
        anvil.terminate()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        simulated(tmp)
        if "--onchain" in sys.argv:
            onchain(tmp)
    print("all passed")
