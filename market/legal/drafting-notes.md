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
- **The contract and the paper must agree.** `NPCLicense.sol` enforces:
  consent withdrawal is prospective only (`setActive`), the steward can
  suspend but never reactivate or re-route, renewal requires live consent,
  revocation is steward-only. If any of those change in the paper, change the
  code, and the reverse.

## The bearer problem

A license that follows a token has to bind people who never clicked anything.
The Customer License handles this the way open-source licenses do: the grant
is conditional, so a holder who rejects the terms is simply unlicensed
(§1(c), §5 "conditioned on"; cf. *Jacobsen v. Katzer*, 535 F.3d 1373 (Fed.
Cir. 2008), on conditions vs. covenants). That gets an infringement or
publicity claim against a downstream holder, but not necessarily a contract
claim (indemnity, deletion, Experience Log). Mitigation built into the site:
the Character File is released only to a requester who proves it holds a live
Note, and that request is the acceptance event (§1(c)). Log it.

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
  no floor prices, no "rare NPC" speculation language, no royalty on resale to
  holders. Bulk buyers reselling Notes at a markup is the fact pattern to
  watch.
- **Money transmission.** The contract credits payees directly and the Steward
  holds only its own fee. Keep the Steward out of the flow of the Principal's
  funds. The recall refund in Likeness §9(d) is the one place funds move
  backward; decide who funds it before launch (bracketed).
- **Tax reporting** on payments to Principals (and sanctions screening of both
  sides) needs an operational answer that a pseudonymous X signature does not
  provide.

## Withdrawal vs. fixed terms

A publicity license the person cannot escape for decades is the version of
this product that ends up in a casebook. The draft gives the Principal an
unconditional stop on new sales (§9(b)), lets outstanding Notes run off
(§9(c)), caps exposure through the Principal's own maximum term, and adds a
harm-based recall with refund (§9(d)). A Principal who sets a 50-year maximum
term has agreed to a 50-year tail. The site says that in plain words at the
moment the term is chosen.

## Disclosure and consumer law

The Conduct Floor's AI disclosure tracks the will clause (§5(c)) and the
direction of regulation: EU AI Act Art. 50 transparency duties, state bot- and
deepfake-disclosure laws. Customer §11(c) puts World-specific compliance on
the Customer. Voice is not licensed for audio outside a World (§3(c)(iii));
if voice cloning is added, biometric statutes (Illinois BIPA, Texas, Washington)
need their own consent.

## Privacy

The Character File is personal data about the Principal and about the people
in the Principal's memories. Family members named in a testament corpus have
not consented to anything. The Testament intake should strip or generalize
third parties, and GDPR/UK-GDPR/CCPA analysis is needed before any EU or
California Principal is onboarded.

## Signature

ESIGN (15 U.S.C. § 7001) and UETA support signature by authenticated
affirmation. The site stores the exact text signed, the provider's subject
identifier and handle, timestamp, IP, and user agent, and anchors a hash
on-chain. Keep the full record off-chain and retrievable; a hash proves
nothing if the pre-image is lost. Wills and testamentary trusts are excluded
from ESIGN; this license is neither, but do not let it drift into making
testamentary dispositions.

## Open items

1. Form the Steward entity; fill governing law and dispute resolution.
2. Decide the recall refund source (Likeness §9(d)).
3. Will-clause amendment: commercial licensing authority, in-world
   transactions carve-out.
4. Confirm X developer terms; build archive-upload intake.
5. Check NO FAKES Act status and the state statutes cited above.
6. Age gate (Customer §5(i)) and Principal age verification.
7. Tax reporting and sanctions screening.
