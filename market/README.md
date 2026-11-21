# Testament Cast

*License real people as the characters in a virtual world.*

A person signs a license to be simulated and sets a daily fee. A customer
buys **notes** in bulk. Each note is an ERC-721 that works as a bearer
instrument: whoever holds it holds a license to run that person's agent as an
NPC, and the token itself says when the license ends. The fee goes to the
person or to a wallet the agent operates. A digital testament (the soul file
from the [Ensouling Protocol](../ENSOULING.md)) can be listed the same way.

```sh
python3 market/server.py          # http://localhost:8790, stdlib only
python3 market/test_market.py     # end-to-end test, simulated ledger
python3 market/test_market.py --onchain   # plus the real contract on anvil
```

## Pieces

| | |
|---|---|
| [`../constellation/src/NPCLicense.sol`](../constellation/src/NPCLicense.sol) | The note. Bulk `issue`, `renew`, `licensee(id)`, on-chain expiry, pull payments, person-controlled consent. 12 Foundry tests. |
| [`server.py`](server.py) | Listings, signing, checkout, character-file delivery, experience logs. |
| [`index.html`](index.html) | The site: market and cart, list yourself, my notes, my listings, verify, licenses. |
| [`legal/likeness-license.md`](legal/likeness-license.md) | Person → Steward. Signed with the person's X or Google account. |
| [`legal/customer-license.md`](legal/customer-license.md) | Steward → whoever holds the note. Its hash is recorded in every note. |
| [`legal/drafting-notes.md`](legal/drafting-notes.md) | Attorney notes and open items. Read before using either license. |

## How a persona gets listed

1. **Source.** Either an X handle (the agent is inferred from the person's
   public timeline) or an uploaded testament character file. Testament files
   are reduced to a public edition first: secrets and sealed messages removed.
2. **Terms.** Daily fee, longest note they will sell, and the payee: their own
   wallet or the agent's.
3. **Signature.** The server renders the Likeness License with those terms and
   the person signs by authenticating. A persona inferred from `@handle` can
   only be signed by the X account `@handle`. The server stores the exact text
   signed, the provider's account id, time, IP, and user agent, and hashes the
   record into `consentHash`.
4. **Registration.** In on-chain mode the steward anchors `soulHash` and
   `consentHash` with `registerPersona` (`server.py register-cmd <id>` prints
   the command), then `server.py link <id> <on-chain id>`.

After that the person, not the steward, controls price, payee, and consent.
Withdrawing consent stops new notes and renewals; notes already sold run until
they expire. The contract enforces this and so does the license.

## How a world uses a note

```
GET  /api/verify/<note>        is it live, which persona, when does it expire
GET  /api/soul/<note>          the character file, to the current holder only
POST /api/experience/<note>    what the character said, did, and learned
```

The character file is an ElizaOS character with the license's mandatory
conduct prepended to `system` and a `license` block carrying the expiry. Proof
of holding is a wallet signature over `cast-soul:<note>:<unix time>`, checked
against `licensee(note)` on the contract. Delivery stops at expiry.

## Two modes

**Simulated ledger** (default, nothing configured). No money moves. A note is
a secret key instead of a token; handing it over rotates the key. Same rules
as the contract. This is what runs out of the box.

**On-chain.** Set `CAST_CONTRACT`, `CAST_RPC`, `CAST_CHAIN_ID`. Deploy with:

```sh
cd constellation
forge create src/NPCLicense.sol:NPCLicense --rpc-url $CAST_RPC --account steward \
  --broadcast --constructor-args 500 0x<termsHash from /api/config>
```

## Signing providers

| Variable | Enables |
|---|---|
| `X_CLIENT_ID` (`X_CLIENT_SECRET` for a confidential client) | Sign with X. Callback: `<MARKET_BASE_URL>/api/sign/callback/x` |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | Sign with Google. Callback: `<MARKET_BASE_URL>/api/sign/callback/google` |

With neither set, and only when bound to loopback, a **development signer**
records a typed name with no identity check. Listings signed that way are
marked unverified everywhere they appear.

## Status

Verified: the contract (Foundry), every server flow in both modes
(`test_market.py`, including wallet-signature delivery against the contract on
anvil), and the site in a browser on the simulated ledger.

Not yet verified or built:

- **The X and Google sign-in round trips.** Written to each provider's
  documented OAuth flow but never run against a real app registration.
- **The in-browser wallet purchase.** The calldata it builds matches what the
  on-chain test sends with `cast`, but it has not been driven through a wallet.
- **Timeline inference.** An X listing wraps the pasted sample posts in a
  character file marked `compileStatus: stub`. No crawler, by design, until
  X's developer terms are confirmed (see the drafting notes).
- **Growth rings.** Experience logs are accepted and stored for the
  controller's review; merging them into the character file is not built.
- Nothing is deployed. No rate limiting, no admin UI, JSON-file storage.

State lives in `market/data/` (git-ignored): signature records, character
files, and the ledger. Back it up; a consent hash is useless without the
record it hashes.
