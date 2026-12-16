# Drafting Notes — the Cast licenses

Attorney notes on [likeness-license.md](likeness-license.md) and
[customer-license.md](customer-license.md). Model language; not legal advice.
Every citation below is from memory and must be checked against current law
before anyone relies on it.

## Structure

- **Two contracts, Steward in the middle.** The Principal licenses the Steward
  with a right to sublicense through Notes; the Steward licenses the bearer.
  The alternative (Steward as mere agent, Principal licenses each Customer
  directly) leaves a private individual in privity with every anonymous
  holder. The Principal is instead made an express third-party beneficiary of
  the Customer License (§10(c)).
- **The Steward needs to be an entity.** Both documents leave it bracketed.
  Nothing should be signed until it exists.
- **The contract and the paper must agree.** `NPCLicense.sol` enforces: fees
  held in escrow and earned by the day; withdrawal by the participant or
  representative, irreversible, ending every Note within 30 days with a
  pro-rata refund; a consent term of at most 730 days with express renewal;
  a platform fee fixed per persona at signing and capped at 50%; up to eight
  payees; transfers only through an approved channel; a 5% resale share; a
  steward who can suspend, stop, and revoke but never reopen, re-route, or
  raise a fee. If any of those change in the paper, change the code, and the
  reverse.
- **Three documents, one order.** Where a Principal has signed the Commercial
  Life Simulation Consent ([consent/](../../consent/)), it controls wherever it
  is more protective (Likeness §10(e)). The Likeness License is the commercial
  schedule that sits under it. The Customer License is what the bearer gets.
- **The Consent Receipt is not the consent.** It is a soulbound token holding
  two hashes. It exists so anyone can check that a signed consent stands
  behind a Persona and whether it is still in force. It cannot be transferred
  because the consent form makes the Digital Self unsellable and unpledgeable
  (Part 7) and bars assignment without written consent (Part 16.5). Do not let
  a product team add a transfer function to it.

## The bearer problem

A license that follows a token has to bind people who never clicked anything.
The Customer License handles this the way open-source licenses do: the grant
is conditional, so a holder who rejects the terms is simply unlicensed
(§1(c), §5 "conditioned on"; cf. *Jacobsen v. Katzer*, 535 F.3d 1373 (Fed.
Cir. 2008), on conditions vs. covenants). That gets an infringement or
publicity claim against a downstream holder, but not necessarily a contract
claim (indemnity, deletion, Experience Log). Mitigation built into the site:
the Character File is released only to a requester who proves it holds a live
Note, and that request is the acceptance event. Since v2 there is a second, stronger one:
a Note can only move through a Resale Channel, and `CastExchange.buy` requires
the buyer to pass the hash of the Customer License the Note was issued under
and emits `TermsAccepted`. Every holder after the first has therefore accepted
in a signed transaction (§1(b)-(c)). That is the answer to consent-form Part 6
item 6 ("channels that bind the new holder to these same rules and keep paying
your share").

"Bearer note" is used commercially, not in the UCC sense. A Note is not a
promise to pay money and is not meant to be a negotiable instrument; say so if
a counterparty raises Article 3.

## Right of publicity

- **Living persons:** consent by signed license is the standard cure. State
  law varies in what is protected (name, voice, likeness, persona).
- **Digital-replica contract statutes.** California Labor Code § 927
  (AB 2602, 2024) and New York Gen. Oblig. Law § 5-302 make certain
  digital-replica provisions unenforceable unless the contract gives a
  *reasonably specific description of the intended uses* or the individual was
  represented by counsel or a union. Those statutes are aimed at
  performer/services contracts and may not reach this license, but the
  drafting assumes they might: §3(b) is the specific description, and §13
  records the opportunity for counsel. Do not broaden §3(b) to "any use now
  known or later devised".
- **Post-mortem rights** are statutory and uneven: California Civ. Code
  § 3344.1 (70 years; amended by AB 1836 for digital replicas), New York Civ.
  Rights Law § 50-f (40 years), Tennessee's ELVIS Act, Illinois' 2024–25
  amendments, and no post-mortem right at all in some states. Domicile at
  death usually controls. §10(a) is written as a license of whatever
  post-mortem right exists.
- **Federal:** check the status of the NO FAKES Act and any successor before
  launch. If enacted it likely sets its own consent formalities and term
  limits for digital-replica licenses.
- **The 50-year horizon.** The business thesis is that the buyers are decades
  away. Once a post-mortem right lapses, the license is no longer what keeps a
  competitor out. What does is control of the *authentic* Character File
  (confidentiality, copyright in the Principal's own writings, and the
  on-chain consent hash as provenance). Draft and operate so that the file
  never becomes public: §4(b) of the Customer License is load-bearing.

## Inferred personas and X

- Signing through the X account proves control of the account, which is what
  §4(a) relies on. It does not prove the legal name. If the legal name
  matters (tax reporting, estate matching), collect it separately.
- **X's terms.** The user owns their posts, but X's developer terms have
  restricted using X content obtained through the API to train or fine-tune
  models. Building the Character File by crawling the timeline may breach
  those terms even with the author's consent. The safer intake is the
  account's own data archive, uploaded by the Principal. The site currently
  takes pasted sample posts and does not crawl. Confirm the current developer
  agreement before building a crawler.
- Replies and quote-posts contain other people's words. §4(a) excludes them
  from Source Materials; the compiler has to actually do that.
- Parody and commentary accounts, shared accounts, and brand accounts are not
  a natural person's persona. Screen them out at intake.

## Tension with the will clause

The model testamentary article forbids the Digital Persona from "contracting
or incurring obligations" (§5(e)) and denies it personhood (§9). The Cast
product wants the Persona to "interact and transact". The licenses reconcile
this by treating in-world acts as events in a simulation that bind no one
outside it (Likeness §8(c), Customer §6(d)), and by making agent-wallet assets
the Principal's property (Likeness §5(c)). That is enough for in-world
currency. It is not enough if a World lets characters hold assets with
real-money value, sign on-chain transactions, or contract with users. For that
the will needs the same carve-out drafted for advisory signals
([amendment-advisory-signals.md](../../clause/amendment-advisory-signals.md)):
pre-authorized, band-limited, executor-supervised. The will should also
expressly authorize the Digital Executor to license the Persona commercially;
the current article contemplates family conversation, and a commercial NPC is
a different use that a fiduciary should not infer.

Other estate points: license income after death is estate or trust income
(fiduciary accounting, possibly IRD); a commercially exploitable persona has
estate-tax value; a Digital Executor who licenses the decedent to strangers
needs clear authority and exculpation.

## Money

- **Agent as payee.** Software cannot own property. Likeness §5(c) says whose
  it is. If the agent wallet is meant to be insulated from the Principal's
  creditors or to outlive the estate, it belongs in the Persona trust, not in
  a bare wallet.
- **Securities.** A Note is a consumptive, expiring license with no revenue
  share (Customer §7(c)). Keep it that way in the product and the marketing:
  no floor prices, no "rare NPC" speculation language, no revenue to holders.
  The resale exchange added in v2 makes this harder, not easier: a secondary
  market is one of the facts regulators look for. What keeps a Note
  consumptive is that it only ever loses time, cannot be renewed, ends early
  if the person withdraws, and pays its resale share to the Principal and not
  to holders. Bulk buyers reselling at a markup is still the fact pattern to
  watch, and the exchange should be reviewed by securities counsel before any
  mainnet launch.
- **Money transmission.** The contract credits payees directly and the Steward
  holds only its own fee. Keep the Steward out of the flow of the Principal's
  funds. Refunds on withdrawal come out of escrowed, unearned fees only
  (Likeness §5(g), §9(c)), so nothing already paid to a Principal moves
  backward. The licensing contract itself now holds Customer funds in escrow;
  whether that makes the Steward (as the party able to revoke and stop) a
  money transmitter or custodian needs an answer before launch.
- **Tax reporting** on payments to Principals (and sanctions screening of both
  sides) needs an operational answer that a pseudonymous X signature does not
  provide.

## Withdrawal vs. fixed terms

A publicity license the person cannot escape is the version of this product
that ends up in a casebook. The first draft let outstanding Notes run to
expiry after withdrawal. The consent form does not allow that (Part 11.2:
sales stop within 24 hours, running Experiences end within 30 days, unused
time refunded), so v2 gives every Note a floating end date: the earlier of
its own term and 30 days after withdrawal. The price is escrowed and earned by
the day precisely so the refund never depends on anyone's solvency. The
Customer License says this in §1(d) and §8(a), and limits the Customer's remedy
for a withdrawal to that refund. Consent also expires on its own after two
years (Part 11.5), and no Note can be sold past that date.

Death now defaults to ending the Persona (Likeness §10(a), consent Part 12).
The original pitch (characters living on for fifty years) is available only
through the Principal's express choice, renewed by a representative who can
narrow but never widen, and capped at the bracketed ten years. A longer
horizon needs the will and the trust, not this license; see
[amendment-commercial-continuation.md](../../clause/amendment-commercial-continuation.md).

## Privacy

The Character File is personal data about the Principal and about the people
in the Principal's memories. Family members named in a testament corpus have
not consented to anything. The Testament intake should strip or generalize
third parties, and GDPR/UK-GDPR/CCPA analysis is needed before any EU or
California Principal is onboarded.

## Signature

ESIGN (15 U.S.C. § 7001) and UETA support signature by authenticated
affirmation. The site stores the exact text signed, the provider's subject
identifier and handle, timestamp, IP, and user agent, off-chain. What goes
on-chain is a salted commitment to that record, never the record or its plain
hash, because a hash of guessable data can be reversed by guessing (consent
Part 3.1: nothing personal on a ledger that cannot be erased). A commitment
proves nothing once the pre-image and salt are gone. That is deliberate: the
site deletes both 30 days after the last Note ends. It also means the Steward
loses its own evidence of consent at that point. Decide what minimum record
the Steward may lawfully keep for limitations purposes (Likeness §9(f) leaves
room for it) and where it is kept. Wills and testamentary trusts are excluded
from ESIGN; this license is neither, but do not let it drift into making
testamentary dispositions.

## Open items

1. Form the Steward entity; fill governing law and dispute resolution.
2. Escrow: custody and money-transmission analysis for the licensing contract.
3. Will-clause amendment: commercial licensing authority, in-world
   transactions carve-out, continuation after death.
4. Confirm X developer terms; build archive-upload intake.
5. Check NO FAKES Act status and the state statutes cited above.
6. Age gate (Customer §5(i)) and Principal age verification.
7. Tax reporting and sanctions screening.
8. Securities review of the resale exchange.
9. Not yet enforced in code: adults-only and age checks (consent Part 6 item
   7); a cap on concurrent copies; the Family Line default for payees; a pause
   that also unseats running Notes; the 24-hour clock on a withdrawal sent to
   the Steward on paper and not from the Participant Wallet.
10. The contracts are unaudited and have not been deployed. Audit before
    mainnet.
