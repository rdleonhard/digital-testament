# Persona and Likeness License

> **Status:** Model agreement, version {{version}}, for attorney adaptation. Not legal
> advice. Bracketed terms require completion. See [Drafting Notes](drafting-notes.md)
> before use.

This Persona and Likeness License (the "**Agreement**") is between the natural
person identified in the Schedule (the "**Principal**") and [TESTAMENT NETWORK
ENTITY], a [jurisdiction] [entity type] (the "**Steward**"). It takes effect when
the Principal signs it electronically as described in Section 12 (the
"**Effective Date**").

## Schedule

| | |
|---|---|
| Principal | {{principal_name}} |
| Persona display name | {{persona_name}} |
| Source | {{source_label}} |
| Source account or file | {{source_ref}} |
| Character File hash (SHA-256, kept off-chain) | `{{soul_hash}}` |
| License Fee | {{price_per_day}} ETH per Note per day |
| Maximum Note term | {{max_term_days}} days |
| Consent term | {{consent_days}} days from signature, then it ends unless renewed |
| Payees | {{payees}} |
| Participant wallet (holds the Consent Receipt) | `{{controller_address}}` |
| Platform Fee | {{fee_pct}}% of each License Fee |
| Topics the Persona must decline | {{taboos}} |
| Signed by | {{signer}} |

## 1. What this Agreement does

The Principal permits the Steward to offer a software agent that simulates the
Principal (the "**Persona**") for use as a non-player character in virtual
worlds, for limited periods, to customers who pay for that use. The Principal
is paid for each period sold. The Principal keeps ownership of everything the
Principal licenses here, may stop new sales at any time, and decides whether
the money goes to the Principal or to a wallet operated by the Persona.

## 2. Definitions

**"Attributes"** means the Principal's name, nickname, account handles, voice,
likeness, signature, biographical facts, personality, opinions, and manner of
expression, to the extent embodied in the Character File.

**"Character File"** means the machine-readable description of the Persona
identified by hash in the Schedule, in the ElizaOS character format or a
successor format, as updated under Section 7.

**"Conduct Floor"** means the rules in Section 6.

**"Controller"** means the Principal and, after the Principal's death or
incapacity, the successor determined under Section 10.

**"Customer"** means the holder for the time being of a Note.

**"Experience Log"** means the record of what an Instance said, did, received,
and learned in a World during a Note's term.

**"Instance"** means one running copy of the Persona in one World.

**"Note"** means a token issued by the Steward's licensing contract that
records the Persona, an issue date, and an end date, and that entitles its
holder to the Customer License until it ends. A Note changes hands only through
a Resale Channel.

**"Consent Receipt"** means the non-transferable token the licensing contract
issues to the Participant Wallet when this Agreement is signed. It records the
hash of this form and a salted commitment to the signed record. It contains no
personal information and conveys no right in the Persona to anyone.

**"Participant Wallet"** means the wallet named in the Schedule that holds the
Consent Receipt. Instructions from it are the Controller's instructions.

**"Resale Channel"** means a marketplace contract the Steward has approved
because it requires each buyer to accept the Customer License and pays the
Resale Share on every sale.

**"Source Materials"** means (a) where the Source is *Inferred*, the public
posts of the account named in the Schedule and any material the Principal
supplies; and (b) where the Source is *Testament*, the portions of the
Principal's Digital Corpus that the Principal has released for this purpose.

**"World"** means an interactive virtual environment, game, or simulation
operated by or for a Customer.

## 3. Grant

**(a) License.** The Principal grants the Steward a non-exclusive, worldwide
license, during the term of this Agreement, to (i) compile the Character File
from the Source Materials; (ii) reproduce, host, and transmit the Character
File; and (iii) use the Attributes, solely to do the things in Section 3(b).

**(b) Intended uses.** The Steward may issue Notes, and may sublicense to each
Customer, for the term of that Customer's Note only, the right to run one
Instance per Note as an interactive character that converses with, and acts
alongside, human users and other characters inside a World: speaking and
writing in the Principal's manner, drawing on the Character File, taking
in-world actions, and holding and exchanging in-world items and currency within
the limits of Section 8. The Persona may appear in recordings and
screenshots of ordinary sessions in the World. No other use is licensed.

**(c) Not licensed.** Nothing in this Agreement permits any person to (i) use
the Attributes in advertising, endorsement, or merchandise; (ii) train,
fine-tune, or evaluate any machine-learning model on the Character File, the
Source Materials, or an Experience Log, other than the Persona itself;
(iii) generate audio or video that depicts the Principal outside a World;
(iv) present the Persona as the living Principal or as speaking for the
Principal; or (v) use the Persona in a way the Conduct Floor forbids.

**(d) Ownership.** The Principal retains all right, title, and interest in the
Attributes, the Source Materials, the Character File, and every Experience Log.
This Agreement is a license. It assigns nothing.

## 4. Source

**(a) Inferred Personas.** Where the Source is *Inferred*, the Principal
represents that the account named in the Schedule is the Principal's own, and
proves it by signing this Agreement through that account. The Character File
is built from the Principal's own public posts and from material the Principal
supplies. Posts authored by other people are not Source Materials.

**(b) Testament Personas.** Where the Source is *Testament*, the Principal (or
the Digital Executor acting under the Principal's will) selects which parts of
the Digital Corpus are released. Sealed messages, the topics listed in the
Schedule, and anything marked private in the Digital Corpus are excluded from
the Character File delivered to Customers.

**(c) Accuracy.** The Persona is an inference. The Principal acknowledges that
it will say things the Principal never said and may be wrong about the
Principal's life. Section 6 limits, but cannot eliminate, that risk.

## 5. Payment

**(a) License Fee, earned by the day.** For each Note the Customer pays the
License Fee stated in the Schedule multiplied by the number of days purchased.
The licensing contract holds that amount in escrow and releases it day by day
as the Note runs. Of each amount released, the Platform Fee goes to the Steward
and the rest goes to the Payees. Payees collect by withdrawing from the
contract. The Steward never has custody of the Principal's share.

**(b) Platform Fee.** The Platform Fee is the percentage in the Schedule. It is
fixed for this Persona when this Agreement is signed, cannot be raised without a
new signature from the Principal, and can never exceed 50%.

**(c) Payees.** The Controller may direct the Principal's share to up to eight
Payees in any proportions, and may change them at any time by a transaction
from the Participant Wallet. A Payee may be:

- **the Principal**, at a wallet the Principal controls;
- **another person or a non-profit** the Principal chooses; or
- **the agent**, at a wallet whose key is held by the Persona's own runtime, to
  be spent by the Persona on its inference, hosting, and in-world activity
  under Section 8.

**(d) Who owns an agent wallet.** The Persona is software and owns nothing.
Assets in an agent wallet are the property of the Principal (or, after death,
of the Principal's estate or the trust named in the Principal's will), held
for the purposes in Section 5(c). The Controller may sweep an agent wallet at
any time.

**(e) Resale Share.** When a Note is resold through a Resale Channel, [5]% of
the resale price is paid to the Payees. The Steward takes no fee from it.

**(f) Pricing.** The Controller may change the License Fee and the maximum Note
term for future sales at any time. Notes already issued are unaffected.

**(g) No clawback.** Amounts released to a Payee under this Section are never
taken back. Refunds to Customers under Section 9 come only from fees not yet
earned.

**(h) Taxes.** Each party is responsible for its own taxes. Amounts credited to
an agent wallet are the Principal's income.

## 6. Conduct Floor

The Steward will require every Customer, as a condition of the Customer
License, to ensure that each Instance:

1. **Discloses.** It is identified to users as an AI simulation of a real
   person, at first contact and whenever sincerely asked. It never claims to be
   the Principal.
2. **Stays in the World.** It is not used in advertising, endorsements,
   political campaigning, or fundraising, inside or outside the World.
3. **Keeps its dignity.** It is not placed in sexually explicit content, and is
   not made to express hatred toward a protected class or to harass a real
   person.
4. **Makes no legal acts.** It does not sign legal instruments, give sworn
   statements, or give legal, medical, or financial advice, and it says nothing
   about the Principal's will or estate.
5. **Keeps the Principal's silences.** It declines the topics listed in the
   Schedule.
6. **Is not rewritten.** The mandatory-conduct instructions in the Character
   File are not removed, overridden, or worked around.

The Steward will revoke the Note of a Customer that materially breaches the
Conduct Floor and does not cure within [5] days of notice, and may revoke
immediately where the breach is serious.

## 7. Learning

**(a) Experience returns to the Principal.** The Steward will require each
Customer to deliver the Experience Log when a Note ends. The Controller may
add any part of it to the Character File as a dated addition (a "**growth
ring**"). The sealed core of a Testament Persona is never altered.

**(b) Updates.** The Controller may publish an updated Character File at any
time. New Notes carry the current file.

## 8. What the Persona may do in a World

**(a) Interaction.** The Persona may converse, form in-world relationships,
join in-world organizations, and take any action the World allows a character
to take.

**(b) Transactions.** The Persona may earn, hold, spend, and trade in-world
items and currency. If the World lets a character hold assets that can be
transferred out of the World, they are credited to the agent wallet or, if
none, to the Payees, and Section 5(d) applies to them.

**(c) Limits.** An in-world act of the Persona is an event in a simulation. It
does not bind the Principal, the Principal's estate, or the Steward to any
obligation outside the World. The Controller may set spending limits on an
agent wallet and may halt it.

## 9. Term; withdrawal of consent

**(a) Term.** This Agreement runs for the Consent Term in the Schedule, which
cannot exceed two years. It ends on that date unless the Controller renews it
by a transaction from the Participant Wallet. Silence is never renewal. No Note
may be issued with an end date later than the Consent Term.

**(b) Withdrawal.** The Controller may withdraw consent at any time, without
giving a reason and without cost, by a transaction from the Participant Wallet
or by written notice to the Steward, who will then record it within 24 hours.
Withdrawal cannot be undone; the Principal may sign a new agreement later.

**(c) What withdrawal does.** From the moment withdrawal is recorded:

1. no Note may be issued, and no Note for the Persona may be resold;
2. every outstanding Note ends on the earlier of its own end date and 30 days
   after withdrawal;
3. each Customer whose Note is cut short may reclaim, from escrow, the License
   Fee for the days it did not receive; and
4. the Payees keep everything earned up to the day each Note ends.

**(d) Emergency stop.** If continued operation of an Instance would cause the
Principal or the Principal's family serious harm, the Controller may ask the
Steward to stop the Persona at once. The Steward will end every outstanding
Note immediately, and Section 9(c)(3) and (4) apply.

**(e) Pause.** The Controller may pause and resume new sales at any time. A
pause does not affect Notes already issued.

**(f) After the end.** Within 30 days after the last Note ends, the Steward
will delete the Character File, the Experience Logs it holds, and the signed
record of this Agreement together with the salt that links it to the Consent
Receipt, and will require Customers to delete their copies. The Consent
Receipt and the commitments in it remain on the public ledger, where they
identify no one. The Steward may keep the minimum record the law requires of
it, and nothing more.

## 10. Death, incapacity, and successors

**(a) Default: it ends.** On the Principal's death, this Agreement is treated
as withdrawn under Section 9(b) on the day the Steward receives reliable
notice of the death, unless the Principal has chosen continuation under
Section 10(b).

**(b) Continuation by choice.** The Principal may choose, in a signed consent
form or in a will containing a Digital Persona Legacy article, that the Persona
continue after death for a stated period of no more than [10] years. During
that period the Successor Controller renews the Consent Term on the Principal's
behalf and the Payees are those the Principal named.

**(c) Successor Controller.** On the Principal's death or incapacity, the
Controller is, in order: (i) the Digital Executor appointed under the
Principal's will; (ii) the trusted representative the Principal names in a
signed notice to the Steward; (iii) the Principal's personal representative. A
Successor Controller may pause, restrict, or end the Persona. A Successor
Controller may not widen what the Principal agreed to, lengthen it beyond
Section 10(b), or redirect the Principal's share away from the Payees the
Principal named.

**(d) The will governs.** If the Principal's will contains a Digital Persona
Legacy article, that article prevails over this Agreement wherever it is more
protective of the Principal. A termination of the Persona under the will is a
withdrawal under Section 9(b).

**(e) The consent form governs.** If the Principal has signed the Steward's
Commercial Life Simulation Consent, that form prevails over this Agreement
wherever it gives the Principal more protection or more control.

**(f) Never property.** Nothing in this Agreement sells, assigns, or pledges
the Persona, the Attributes, or the Consent Receipt to anyone. They are not
assets of the Steward and may not be transferred in a sale, merger, or
insolvency of the Steward without the Principal's written consent. The Steward
may not assign this Agreement without that consent.

## 11. Promises

**(a) The Principal** promises that the Principal is at least 18, is the person
named in the Schedule, controls the Source account or owns the Source
Materials, and has not granted anyone an exclusive right that this Agreement
would violate.

**(b) The Steward** promises to issue Notes only under a Customer License that
contains the Conduct Floor and the restrictions in Section 3(c); to enforce
that license in good faith; and to keep the Character File confidential except
as delivered to Customers.

**(c) No personhood.** The Persona is not the Principal, is not a person, and
has no legal capacity. Nothing in this Agreement says otherwise.

## 12. Signature

The Principal signs by authenticating through the account shown in the
Schedule and affirming this Agreement. The Steward records the full text
signed, the authenticated identity, and the time, and anchors a SHA-256 hash of
that record in the licensing contract. The parties agree that this is a valid
electronic signature and that the record is admissible to prove it.

## 13. Advice of counsel

The Principal has had the opportunity to consult a lawyer of the Principal's
choosing before signing. [If the Principal was represented, counsel's name:
________.]

## 14. General

**(a) Liability.** Neither party is liable to the other for indirect or
consequential loss. The Steward's total liability under this Agreement is
limited to the Platform Fees it received for the Persona in the [12] months
before the claim. These limits do not apply to the Steward's breach of Section
11(b) or to willful misconduct.

**(b) Governing law; disputes.** This Agreement is governed by the law of
[State], without regard to conflict-of-law rules. [Dispute resolution clause.]

**(c) Changes.** This Agreement may be changed only by a new version signed by
the Controller in the manner of Section 12.

**(d) Assignment.** The Steward may assign this Agreement only to a successor
operator of the licensing contract that assumes it in writing. The Principal's
rights pass under Section 10.

**(e) Entire agreement.** This Agreement, with its Schedule, is the whole
agreement between the parties on its subject.
