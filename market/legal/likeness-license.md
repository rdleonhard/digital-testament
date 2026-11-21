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
| Character File hash (SHA-256) | `{{soul_hash}}` |
| License Fee | {{price_per_day}} ETH per Note per day |
| Maximum Note term | {{max_term_days}} days |
| Payee | {{payee_label}} |
| Payee wallet | `{{payee_address}}` |
| Controller wallet | `{{controller_address}}` |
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

**"Note"** means a transferable token issued by the Steward's licensing
contract that records the Persona, an issue date, and an expiration date, and
that entitles its holder to the Customer License until it expires or is
revoked.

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

**(a) License Fee.** For each Note issued or renewed, the Customer pays the
License Fee stated in the Schedule multiplied by the number of days purchased.
The licensing contract credits that amount, less the Platform Fee, to the Payee
wallet at the moment of sale. The Payee collects by withdrawing from the
contract. The Steward never has custody of the Principal's share.

**(b) Person or agent.** The Controller chooses the Payee and may change it at
any time by a transaction from the Controller wallet:

- **Principal** — fees are credited to a wallet the Principal controls.
- **Agent** — fees are credited to a wallet whose key is held by the Persona's
  own runtime, to be spent by the Persona on its inference, hosting, and
  in-world activity under Section 8.

**(c) Who owns an agent wallet.** The Persona is software and owns nothing.
Assets in an agent wallet are the property of the Principal (or, after death,
of the Principal's estate or the trust named in the Principal's will), held
for the purposes in Section 5(b). The Controller may sweep an agent wallet at
any time.

**(d) Pricing.** The Controller may change the License Fee and the maximum Note
term for future sales at any time. Notes already issued are unaffected.

**(e) Taxes.** Each party is responsible for its own taxes. Amounts credited to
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
Customer to deliver the Experience Log when a Note expires. The Controller may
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
none, to the Payee, and Section 5(c) applies to them.

**(c) Limits.** An in-world act of the Persona is an event in a simulation. It
does not bind the Principal, the Principal's estate, or the Steward to any
obligation outside the World. The Controller may set spending limits on an
agent wallet and may halt it.

## 9. Term; withdrawal of consent

**(a) Term.** This Agreement continues until the Controller ends it.

**(b) Withdrawal.** The Controller may withdraw consent at any time, without
giving a reason, by a transaction from the Controller wallet or by written
notice to the Steward. From that moment no Note may be issued or renewed.

**(c) Outstanding Notes.** A Note issued before withdrawal remains in force
until the expiration date it carries, and no longer. The Principal accepts
this as the price of selling a fixed term, and controls the exposure by setting
the maximum Note term in the Schedule.

**(d) Recall.** If continued operation of an Instance would cause the
Principal or the Principal's family serious harm that the Conduct Floor did not
prevent, the Controller may ask the Steward to recall outstanding Notes. The
Steward will recall them and the unearned portion of the License Fee,
calculated by days remaining, will be refunded to the affected Customers from
[the Principal's share / a reserve funded by the Platform Fee].

**(e) After the end.** When the last Note expires or is recalled, the Steward
will delete its copies of the Character File and require Customers to do the
same, except for one archival copy kept to resolve disputes.

## 10. Death, incapacity, and successors

**(a) Survival.** This Agreement does not end on the Principal's death or
incapacity. It binds and benefits the Principal's estate, heirs, and
successors, and the Principal intends it to operate as a license of any
post-mortem right of publicity.

**(b) Successor Controller.** On the Principal's death or incapacity, the
Controller is, in order: (i) the Digital Executor appointed under the
Principal's will; (ii) the person the Principal names in a signed notice to the
Steward; (iii) the Principal's personal representative.

**(c) The will governs.** If the Principal's will contains a Digital Persona
Legacy article, that article prevails over this Agreement in any conflict. A
termination of the Persona under the will ends this Agreement and is a
withdrawal under Section 9(b), and a recall under Section 9(d) if the Digital
Executor so directs.

**(d) Long horizon.** The Principal understands that Notes may be issued, and
Instances may run, many decades after the Effective Date, including after the
Principal's death, in Worlds that do not yet exist, and intends that result.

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
