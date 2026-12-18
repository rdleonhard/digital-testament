# Testament Cast

*License real people as the characters in a virtual world.*

A person signs a license to be simulated and sets a daily fee. A customer
buys **notes** in bulk. Each note is an ERC-721 that works as a bearer
instrument: whoever holds it holds a license to run that person's agent as an
NPC, and the token itself says when the license ends. The fee is held in
escrow and earned by the day, by the person, the people they name, or a wallet
the agent operates. A digital testament (the soul file from the
[Ensouling Protocol](../ENSOULING.md)) can be listed the same way.

The rules come from the consent form in [`../consent/`](../consent/), and the
contracts enforce them:

| The form says | The code does |
|---|---|
| Nothing personal on a blockchain | The chain gets wallets, prices, and salted commitments. No name, no handle. Delete the record and its salt, and the commitments mean nothing. |
| Your digital self is never property | The consent receipt is soulbound. `transferFrom` reverts for everyone, always. |
| Withdraw any time; everything ends in 30 days; unused time refunded | `withdrawConsent` closes sales in that block and moves every note's end date. Holders call `refund`. |
| Money correctly paid is never taken back | Refunds come only from escrow that has not been earned yet. |
| Consent lasts two years; silence is not renewal | No note can be issued past `consentEnds`. Only the person can `renewConsent`. |
| No resale except through channels that bind the buyer and pay your share | Notes move only through an approved channel. `CastExchange.buy` requires the terms hash and pays 5% to the person. |
| At least half of what is charged | The platform fee is fixed per persona at signing and capped at 50% in the contract. |
| Pay yourself, people you choose, or a non-profit | Up to eight payees, split in basis points, changeable only by the person. |
| A representative can pause or end, never widen | The representative address can pause and withdraw. Nothing else. |

```sh
python3 market/server.py          # http://localhost:8790, stdlib only
python3 market/test_market.py     # end-to-end test, simulated ledger
python3 market/test_market.py --onchain   # plus the real contracts on anvil
```

## Pieces

| | |
|---|---|
| [`NPCLicense.sol`](../constellation/src/NPCLicense.sol) | The note and its escrow. Bulk `issue`, daily vesting, `refund`, `withdrawConsent`, `renewConsent`, payee splits, channel-only transfers. |
| [`ConsentReceipt.sol`](../constellation/src/ConsentReceipt.sol) | The soulbound receipt, with a certificate drawn on-chain. [Sample](receipt.sample.svg), as returned by `tokenURI` in the anvil test. |
| [`CastExchange.sol`](../constellation/src/CastExchange.sol) | Resale of notes: `list`, `buy` with on-chain acceptance of the terms, 5% to the person. |
| [`server.py`](server.py) | Listings, signing, checkout, resale, refunds, character-file delivery, experience logs, deletion. |
| [`index.html`](index.html) | The site: market and cart, resale, list yourself, my notes, my listings, consent receipts, verify, licenses. |
| [`world.html`](world.html) | A reference world at `/world`. Seats a character only while its note is live, rechecks the ledger, returns experience logs. |
| [`legal/likeness-license.md`](legal/likeness-license.md) | Person → Steward. Signed with the person's X or Google account. |
| [`legal/customer-license.md`](legal/customer-license.md) | Steward → whoever holds the note. Its hash is recorded in every note. |
| [`legal/drafting-notes.md`](legal/drafting-notes.md) | Attorney notes and open items. Read before using either license. |

## How a persona gets listed

1. **Source.** Either an X handle (the agent is inferred from the person's
   public timeline) or an uploaded testament character file. Testament files
   are reduced to a public edition first: secrets and sealed messages removed.
2. **Terms.** Daily fee, longest note they will sell, and who is paid: their
   own wallet, the agent's, or a split with family or a non-profit.
3. **Signature.** The server renders the Likeness License with those terms and
   the person signs by authenticating. A persona inferred from `@handle` can
   only be signed by the X account `@handle`. The server stores the exact text
   signed, the provider's account id, time, IP, and user agent, with a random
   salt, and publishes only `sha256(salt + recordHash)`.
4. **Registration.** In on-chain mode the steward registers the commitments
   and payees with `registerPersona` (`server.py register-cmd <id>` prints the
   command), which mints the consent receipt to the person's wallet. Then
   `server.py link <id> <on-chain id>`.

After that the person, not the steward, controls price, payees, and consent.
The steward can suspend a persona, stop it in an emergency, and revoke a note
for breach. The steward cannot reopen a persona, redirect its money, or raise
its fee.

## How a world uses a note

```
GET  /api/verify/<note>        is it live, which persona, when does it end
GET  /api/soul/<note>          the character file, to the current holder only
POST /api/experience/<note>    what the character said, did, and learned
```

The character file is an ElizaOS character with the license's mandatory
conduct prepended to `system` and a `license` block carrying the end date.
Proof of holding is a wallet signature over `cast-soul:<note>:<unix time>`,
checked against `licensee(note)` on the contract. The end date can move
earlier if the person withdraws, so a world rechecks `verify` daily.
[`world.html`](world.html) shows the whole loop in about 300 lines. Its
characters speak only lines from their own character file; no language model
is connected to it.

## Two modes

**Simulated ledger** (default, nothing configured). No money moves. A note is
a secret key instead of a token; a resale rotates the key. Same rules as the
contracts, including daily earning, wind-down, refunds, and deletion. This is
what runs out of the box.

**On-chain.** Set `CAST_CONTRACT`, `CAST_RPC`, `CAST_CHAIN_ID`, and optionally
`CAST_EXCHANGE`. Deploy with:

```sh
cd constellation
forge create src/ConsentReceipt.sol:ConsentReceipt --rpc-url $CAST_RPC --account steward --broadcast
forge create src/NPCLicense.sol:NPCLicense --rpc-url $CAST_RPC --account steward \
  --broadcast --constructor-args 500 0x<termsHash from /api/config> <receipt>
forge create src/CastExchange.sol:CastExchange --rpc-url $CAST_RPC --account steward \
  --broadcast --constructor-args <license>
cast send <receipt> 'bind(address)' <license> --rpc-url $CAST_RPC --account steward
cast send <license> 'setChannel(address,bool)' <exchange> true --rpc-url $CAST_RPC --account steward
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

Verified: the contracts (Foundry, 25 tests across the three), every server
flow in both modes (`test_market.py`: listing, signing, bulk checkout, resale,
daily earning, withdrawal, refund, deletion, and consent expiry on the
simulated ledger; deploy, register, issue, wallet-signature delivery, resale,
withdrawal, and refund against the real contracts on anvil), and the site and
demo world in a browser on the simulated ledger.

Not yet verified or built:

- **The X and Google sign-in round trips.** Written to each provider's
  documented OAuth flow but never run against a real app registration.
- **The in-browser wallet purchase.** The calldata it builds matches what the
  on-chain test sends with `cast`, but it has not been driven through a wallet.
  On-chain resale and refunds have no buttons yet; they are contract calls.
- **Timeline inference.** An X listing wraps the pasted sample posts in a
  character file marked `compileStatus: stub`. No crawler, by design, until
  X's developer terms are confirmed (see the drafting notes).
- **Growth rings.** Experience logs are accepted and stored for the
  person's review; merging them into the character file is not built.
- **Parts of the consent form the code does not enforce yet:** age checks, a
  cap on concurrent copies, the Family Line default, and a pause that also
  unseats running notes. Listed in the drafting notes.
- Nothing is deployed and the contracts are unaudited. No rate limiting, no
  admin UI, JSON-file storage.

State lives in `market/data/` (git-ignored): signature records, character
files, and the ledger. Back it up while consent is live; a commitment is
useless without the record and salt behind it. After a withdrawal the server
deletes them on purpose.
