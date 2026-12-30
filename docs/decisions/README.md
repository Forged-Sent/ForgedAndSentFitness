# Decision records

A decision record is one product or process decision of the maintainer, in one file. Each file says what was asked, what he answered, what follows from it, and where the answer came from. The answers Q1 to A3 stay on the [Decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) of the prototype-to-Flutter review. Every decision after those is a record in this folder.

The generated register on the [documentation site](../development/DOCS-SITE.md#decision-register) lists the records on `main` by status, and the records proposed in open pull requests apart from them.

## Which choices need records

Use the Decide page for consequential product choices. A reversible implementation detail inside approved behavior belongs in the PR under “Choices and follow-ups”. Leave existing open records open for the maintainer. Each affects only its dependent case. Colleagues may suggest options on the existing record PR or through Decide. Search by question and affected feature before creating a file. Keep separate questions in separate files even when answering several in one sitting.

## The rule

The maintainer's decision of 2026-11-28 (record `2026-11-28-decision-capture-by-pull-request`):

- **When the maintainer answers in conversation, an agent records it.** The agent opens a small pull request that adds one record per answer, quoting his answer as he gave it.
- **His merge is the approval.** A record means what it says only once the pull request that adds or changes it is merged into `main`. A record in an open pull request is a draft, whatever its `status` says.
- **An agent never marks anything decided outside a pull request the maintainer merged.** Not in a contract, a board row, an ADR or a description. A contract may cite a record that is on `main`, or name one by its id while the pull request that adds it is still open; until then the answer is not decided.
- **An agent never improves an answer.** It quotes it. Where an answer leaves something open, the record says so, and the open part is a record of its own with `status: open`.
- **A question only the maintainer can answer is an open record, in the pull request that finds it.** The maintainer's decision D1 of 2026-12-05 (record `2026-12-05-d1-every-question-is-an-open-record`). Whoever finds it, while drafting a contract, building a slice, reviewing or verifying, adds a record with `status: open` and its choices, as [Writing an open question](#writing-an-open-question) says. The pull request description links the record instead of asking in prose, and a contract or prompt that says BLOCKED or "Your call" names the record's id beside it. The question is then on the Decide page and the team is told it waits. Only the maintainer answers it.
- **A changed answer supersedes, it does not edit.** A new record names the old one in `supersedes`, and the old one's `status` becomes `superseded`, in the same pull request.

This replaces the earlier rule that only the maintainer edits the Decisions page.

## Writing an open question

An open record asks one question, in the maintainer's terms: what a man would see or what would be stored, not how it is built. Its Question section has, in this order:

1. The question in one or two sentences, what is already decided around it (with the record for each), and where it came from.
2. Two to four lettered choices, one line each: `- **A.** what a man sees.` Exactly one ends with `Claude's pick.`, which marks it as recommended and decides nothing. A choice that is only what the HTML prototype does says so.
3. One line, `**Why A:** ...`, with the reason for the pick in one sentence.
4. One paragraph per choice, `**A in full.** ...`, that says what a man sees, what it costs to build, what it makes harder later, and any privacy, safety, scoring or licence consequence.
5. Under each choice's paragraph, two lines: `**Pros of A:** ...` and `**Cons of A:** ...`, each a short list in plain words with its items separated by ` · `. The Decide page shows them as lists under the choice. They sum up the paragraph above in plain words, for a reader who will not read all of it.

`affects` names the contracts the answer changes. Consequences names what waits on it: the screens, tasks or board rows, and what the record does not decide. Source says which pull request, contract or review found it. When the question was written for an item in the Atlas, `atlas_item` names that item, so the card and the Atlas agree.

Leave wording and colour to the build. Ask what changes what gets built.

**Who is asked.** The workflow that tells the team a question waits mentions the people in `.github/decision-people.yml`, which only the maintainer changes. A record may name its own people in the optional `ask` field; the file's `always` names are asked as well. Agents never add a name to either, and never mention anyone themselves. How the notice works is in [Decide from the site](../development/DECIDE-FROM-THE-SITE.md#who-is-told-that-a-question-waits).

## The format

One file per decision. The file name is the id: `docs/decisions/<decision_id>.md`. Copy [the template](TEMPLATE.md).

The front matter has these nine required fields, each a one-line scalar:

| Field | What it holds |
|---|---|
| `kind` | Always `decision` |
| `decision_id` | The date the question was settled or raised, then a short lowercase slug: `2026-11-28-s4a-o2-workout-logs-sync`. The same as the file name |
| `title` | One line: the answer, or the question while it is open |
| `status` | `open`, `decided` or `superseded` |
| `decided_on` | The date he gave the answer, as `YYYY-MM-DD`. Empty while `open` |
| `decided_by` | `maintainer` |
| `recorded_from` | Where the answer was given, for example `conversation of 2026-11-28` |
| `affects` | A comma-separated list of feature ids (`FNS-005`), ADR numbers (`ADR-0011`) or `process` |
| `supersedes` | The `decision_id` this record replaces, or `none` |

A record may also carry any of these eight optional fields. A record without them is valid, and so is every record written before they existed:

| Field | What it holds |
|---|---|
| `option` | The option the answer chose: its capital letter in the Question section (`A`), or `note` when the answer was given in words |
| `proposed_by` | The GitHub name of the person whose answer the maintainer accepted |
| `answer_number` | The number of that answer on GitHub |
| `updated` | A comma-separated list of what has been brought into line with this decision: feature ids (`FNS-005`), ADR numbers (`ADR-0011`), prompt ids (`P08`) or paths in this repository (`docs/knowledge/WORK.md`). A name that does not exist fails the build |
| `practice` | `yes` on the practice question, which is counted nowhere. No other record carries it |
| `atlas_item` | The id of the decision item in the Atlas inventory that this record was written for |
| `code` | The short code the question is known by on the Decide page, in the Atlas and in the notices: `S4a-W2` for a question whose id already carries a build and a lettered number, otherwise `<contract short name>-Q<n>`, such as `Profile-Q1`. Leave it out when you write a record. After the record is on `main`, `python tooling/decide/codes.py --write` fills it in a small pull request, and it never changes after. Until then the site shows the code the record would be given, marked "(provisional)" because a record that lands later with an earlier date can still take its number, and lists the record under Needs your attention; that never fails a check |
| `ask` | GitHub names, separated by commas, of the people asked about this question, in place of the routing in `.github/decision-people.yml`; a team is written `Forged-Sent/<team>`, and no name has an `@`. The file's `always` names are asked as well. Every name is mentioned in public, so only the maintainer adds one |

Quote a value that holds YAML punctuation, such as a colon followed by a space or a ` #`: `title: "Use X: the plan"`. The site's generator refuses a record that breaks these rules, and names the file and the field.

The body has four sections, each a heading of its own: **Question**, **Answer**, **Consequences**, **Source**. Keep each short. The Answer quotes the maintainer. Consequences says what changes and where, and what the record does not decide. Source says where the answer was given and which pull request, contract or board row it belongs to.

## A record changed by the workflow

By the maintainer's decision D3 of 2026-12-02, one workflow may open the pull request that records an answer he accepted on the [Decide page](../development/DOCS-SITE.md#accepting-an-answer). It fills in `status`, `decided_on`, `option`, `proposed_by` and `answer_number`, writes the Answer section in the record's own words for the choice, and adds one line under Source. A note that came with the answer is copied as quoted text in a fenced block. It is the person's words with five things done to them: line endings made one kind, control characters removed, blank space at each end trimmed, blank space at the end of each line trimmed, and anything past 2,000 characters cut. "None of these" and "I need more information" decide nothing: they add a dated open note to the Question section. The rule above is unchanged: the record means what it says only once he merges that pull request.

`README.md` and `TEMPLATE.md` in this folder are not records; the generator skips those two names. `index.md` is reserved for the generated register.
