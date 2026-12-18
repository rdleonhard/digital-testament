# Drafting Notes — Ancestor Simulation Consent

Attorney notes on [ancestor-simulation-consent.md](ancestor-simulation-consent.md).
Model language; not legal advice. Every citation here and in Annex A is from
memory and must be checked against current law before anyone relies on it.

## What changed from the 2023 form

| 2023 form | Problem | Version 2.0 |
|---|---|---|
| "The digital version of you ... may continue to exist" after withdrawal | Makes withdrawal meaningless; incompatible with erasure rights | Stop within 24 hours, delete within 30 days, Deletion Certificate (Part 11). Hard limit (Part 7, item 2) |
| One signature covers everything | Bundled consent is not specific or freely given | Ten separate choices; only one is required (Part 17) |
| Genetic data is required | Not data-minimal | Genetic data is optional; the Simulation can run on records alone |
| Relatives and ancestors not mentioned | Genetic data implicates people who never consented | Part 4: no relative matching, no inferences about living relatives, community consultation, right not to know |
| "Death or suffering" accepted in one line | No limits, no participant safety, no position on the simulated self | Three hardship levels, session safeguards (Part 5), precautionary welfare rules (Part 6), absolute limits (Part 7) |
| Research use "without any compensation" | Research bundled with service; no ethics review; open-ended | Separate opt-in, ethics-committee approval, benefit sharing (Part 9) |
| No operator named, no oversight | Nobody accountable | Ethics Board, Participant Advocate, audits, breach notice (Part 14) |
| No remedy | A right without a remedy | Three-step recourse, six remedy types, eight guarantees (Part 15) |
| Silent on death, minors, capacity, sale of the company, law enforcement | | Parts 2, 12, 14.5, 14.6 |

## Things that must exist before anyone signs

The form is a set of operator promises. Each of these is a build item, not a
drafting item. Do not publish the form until they are real.

1. **The Operator entity.** Bracketed throughout, same as the Steward in the
   Cast licenses.
2. **Ethics Board** with the composition in Part 14.1 and a written charter
   giving it suspension power.
3. **Participant Advocate** with tenure protection (Part 14.2).
4. **Independent Review Panel** rules of procedure (Part 15.3). The
   "binds us, not you" structure is a unilateral undertaking by the Operator,
   not arbitration. Keep it that way so no arbitration statute is triggered
   and no court access is lost.
5. **Remedy fund or insurance** (Part 15.6, item 4). Segregated and
   bankruptcy-remote. A trust or surety bond is cleaner than a ledger entry.
6. **Deletion pipeline** that actually reaches backups and subprocessors in
   the stated windows, and produces the certificate.
7. **Sealed-archive mode** (Part 11.3): keys held so that the Operator cannot
   run the model without the participant.
8. **Consent expiry and renewal reminders** (Part 11.5).
9. **Comprehension-check logging** (Part 18) and a consent-taker who is not on
   commission (signature block).
10. **Counselling vendors** for Parts 4.1, 5.2, and 8.3.

## Open legal items

- **Research regulation.** If any research is federally funded or FDA-
  regulated, the Common Rule (45 C.F.R. part 46) applies and an IRB must
  approve this form. The "short version" page is written to serve as the
  concise key-information section required by § 46.116(a)(5). Part 15.6
  item 1 tracks the ban on exculpatory language in § 46.116(a)(6). Part 8.3
  answers the injury-compensation disclosure. Confirm against the IRB's
  template.
- **GDPR and UK GDPR.** Genetic data is special-category data (art. 9);
  explicit consent is the intended basis. A DPIA is required (art. 35).
  Consider whether "contract" rather than "consent" is the art. 6 basis for
  the core service, because art. 7(4) is hostile to consent bundled with a
  contract. The form keeps genetic data optional partly for this reason.
  Art. 22 is reflected in Part 13, item 6.
- **US genetic-privacy statutes.** Illinois GIPA (private right of action,
  statutory damages), California GIPA, Washington My Health My Data Act,
  Montana and other state genetic-privacy laws, and state biometric laws
  (Illinois BIPA) if body signals or face/voice templates are collected. Each
  has its own consent formalities; some require a standalone authorization.
  GINA's limits are described to participants in Part 8.1, item 4; check that
  the description is still accurate.
- **Neural and body-signal data.** Colorado and California have added neural
  data to their sensitive-data definitions; Chile has constitutional
  neurorights. Part 3 deletes body signals at session end, which is the safest
  position. Do not lengthen retention without re-running this analysis.
- **Minimum payment (Part 15.5, item 3).** Bracketed. A fixed sum risks being
  attacked as a penalty in some jurisdictions; frame it as a floor on agreed
  compensation for a harm that is real but hard to quantify, and set it at a
  defensible figure.
- **Fee shifting and burden of proof (Part 15.6).** These bind the Operator
  contractually. A court will apply its own procedural rules; the clauses
  should still operate as admissions and undertakings.
- **Apology clause (Part 15.5, item 5).** Check local apology-privilege law so
  the Operator can actually give one.
- **Consideration and enforceability.** The form is both a consent and a
  contract. Where the service is free, recite consideration or execute as a
  deed in jurisdictions that need it.
- **Electronic signature.** E-SIGN/UETA or eIDAS. Some genetic-privacy laws
  want a separate written authorization; keep item B capable of standing
  alone.
- **Minors and adults without capacity.** Excluded outright (Part 2.1). If
  the product ever needs proxy consent, that is a different form, with assent
  and court or guardian safeguards.
- **Post-mortem.** Part 12 defaults to deletion. Running a Digital Self after
  death requires the testamentary instrument, not this form.
- **Law-enforcement access (Part 14.5).** Consider a warrant canary and a
  published transparency report. Check gag-order rules.
- **Indigenous data (Part 4, item 6).** Identify the consultation process in
  advance; do not improvise it per participant.
- **AI disclosure rules.** See "EU AI rules" below. US state
  digital-replica and synthetic-media statutes also apply to any output shown
  beyond the participant. Shared sessions (item F) are the exposure.

## EU AI rules (checked November 30, 2026)

Checked against law-firm and Commission summaries, not the Official Journal
text. Verify every date and article before relying on it. The AI Act reaches
operators outside the EU when the system's output is used in the EU.

| Rule | Status | What it means for this form |
|---|---|---|
| AI Act art. 50: tell people they are dealing with AI; label deepfakes; machine-readable marking of generated media | Applies since 2 August 2026. Systems already on the market have until 2 December 2026 for the marking duty | Ancestor Figures and Digital Selves resemble real people who exist or existed, so they are deepfakes in the Act's sense. Part 3.1 item 7 and Part 4 item 4 now promise both the visible label and the machine-readable mark |
| Commission guidelines on art. 50 (C/2026/6005) and Code of Practice on AI-generated content (final 10 June 2026) | In effect. The Code is voluntary but is the recognised way to show compliance | "Existing person" is read broadly and includes people who plausibly existed. One notice at the start may not be enough. For artistic or fictional works the label may be unobtrusive but is still required. Follow the Code's marking layers and icons |
| AI Act art. 5: banned practices, including manipulation and exploiting vulnerability from age, disability, or social or economic situation | Applies since 2 February 2025 | Part 7 item 8 now names those vulnerabilities. Part 5.2 item 6 bars engagement-driven design |
| New art. 5 ban on AI that produces realistic intimate imagery of an identifiable person without explicit consent (added by the Digital Omnibus, Regulation (EU) 2026/1744) | Applies from 2 December 2026, with no grace period | Part 7 item 6 now covers intimate imagery as well as explicit content. Keep it a hard limit, not an opt-in |
| Emotion recognition from biometric data: notice duty (art. 50(3)) and high-risk classification (Annex III) | Notice duty applies now. High-risk duties for Annex III systems were postponed to 2 December 2027 | Item C (body signals to detect distress) is emotion recognition. Part 3.2 gives the notice. From December 2027 it would need risk management, logging, human oversight, and conformity assessment. The alternative is to detect only physical states, such as a heart-rate threshold, without inferring emotion, which sits outside the definition. Decide which before building |
| AI literacy (art. 4) | Applies since 2 February 2025 | Staff who run sessions and take consent need documented training |
| Revised Product Liability Directive (2024/2853) | Applies to products placed on the market after 9 December 2026; national laws are still being passed | Software and AI are products under strict liability, which cannot be excluded by contract. Consistent with Parts 8.3 and 15.6; insure for it |
| Digital Fairness Act (proposed 11 November 2026) | Proposal only | Would let adults switch off chatbot features that simulate a relationship to prolong engagement, and blacklist manipulative design. Part 5.2 item 6 already gives that switch |
| EU KIDS Act (proposed 17 September 2026) | Proposal only; unlikely to apply before 2028 | Would bar relationship-simulating features likely to create dependency in minors and reject self-declared age. This form is adults-only; age must be checked, not declared |
| GDPR changes in the Digital Omnibus | Not law. Council position agreed 21 October 2026; Parliament still working | Do not rely on any loosening. The current GDPR governs, and explicit consent remains the basis for genetic data |
| National likeness laws, led by Denmark's bill L 49 (introduced 8 October 2026) | Bill; intended to take effect in early 2027 | Would make sharing a realistic deepfake of a person without consent unlawful. Supports the rule that living people appear only with their own consent |

**Roles.** The Operator is likely both provider and deployer under the AI
Act. Anyone else who runs the Simulation for participants is a deployer with
its own art. 50 duties.

Sources checked: [Commission, Code of Practice](https://digital-strategy.ec.europa.eu/en/news/commission-publishes-code-practice-marking-and-labelling-ai-generated-content);
[Commission guidelines C/2026/6005](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=OJ%3AC_202606005);
[Bird & Bird on the art. 50 guidelines](https://www.twobirds.com/en/insights/2026/european-commission-adopts-final-guidelines-on-ai-act-article-50-transparency-obligations-first-impr);
[Orrick on the Digital Omnibus](https://www.orrick.com/en/Insights/2026/07/EU-AI-Act-Update-Digital-Omnibus-Finalizes-8-Compliance-Changes);
[Jones Walker on what was delayed](https://www.joneswalker.com/en/insights/blogs/ai-law-blog/yes-august-2-still-matters-the-eu-approved-a-high-risk-ai-delay-but-most-trans.html);
[Paul Weiss on the Digital Fairness Act](https://www.paulweiss.com/insights/client-memos/european-commission-proposes-the-digital-fairness-act);
[Latham on the EU KIDS Act](https://www.lw.com/en/insights/eu-kids-act-eu-commission-publishes-proposal-on-child-protection-online);
[Euronews on the Danish bill](https://www.euronews.com/2026/10/08/denmark-introduces-a-bill-protecting-peoples-faces-and-voices-from-deepfakes).

## Fit with the rest of this repository

- **Not a likeness license.** Part 1.4 says so. Commercial use of a persona is
  the [Persona and Likeness License](../market/legal/likeness-license.md), and
  a Digital Self made under this form must not be listed on Testament Cast
  without that separate, paid agreement.
- **Withdrawal is stronger here.** The Likeness License ends every Note
  within 30 days of withdrawal and refunds the unused days (it originally let
  Notes run to expiry; that was changed to match the Commercial consent).
  This form does not allow anything to keep running at all. That is
  deliberate: a sold license has a counterparty with reliance; a consent to
  be simulated does not. Do not merge the two regimes.
- **Personhood.** The will clause has an express no-personhood section (§9).
  Part 6 of this form is consistent with it: the welfare rules are operator
  conduct rules adopted under uncertainty, and the closing paragraph of
  Part 6 disclaims any personhood claim while not foreclosing future law.
- **Kill switch.** Will clause §8(b) and Part 11 should use the same
  mechanism. Note the difference in the default: §8(b) silences and keeps the
  sealed file with the estate; Part 11 deletes unless the participant ticks
  the sealed-archive option (item I).
- **On-chain records.** Part 3.1, item 5 forbids personal or genetic data
  on-chain. Under GDPR a hash of personal data can still be personal data if
  it can be linked back. `NPCLicense.sol` therefore stores only a salted
  commitment to the signed record, and the salt is destroyed with the record
  after withdrawal, so the anchor becomes unlinkable. The form already tells
  the participant this is how it works.
- **After death, from anyone.** Part 7 item 1 (no Digital Self without the
  person's own consent) is what the
  [Open Declaration](open-simulation-declaration.md) exists to satisfy for
  people who have died. See the [Open Declaration Notes](open-declaration-notes.md).

## Readability

The form is written at roughly a secondary-school reading level, in second
person, with defined terms kept to five (Simulation, Digital Self, Ancestor
Figures, Violation, Trusted Representative). Run a readability check and a
small comprehension test with real readers before launch, and translate
professionally rather than by machine.
