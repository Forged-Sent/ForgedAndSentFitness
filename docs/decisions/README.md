# Decision records

A decision record is one product or process decision of the maintainer, in one file. Each file says what was asked, what he answered, what follows from it, and where the answer came from. The answers Q1 to A3 stay on the [Decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) of the prototype-to-Flutter review. Every decision after those is a record in this folder.

The generated register on the [documentation site](../development/DOCS-SITE.md#decision-register) lists the records on `main` by status, and the records proposed in open pull requests apart from them.

## The rule

The maintainer's decision of 2026-11-28 (record `2026-11-28-decision-capture-by-pull-request`):

- **When the maintainer answers in conversation, an agent records it.** The agent opens a small pull request that adds one record per answer, quoting his answer as he gave it.
- **His merge is the approval.** A record means what it says only once the pull request that adds or changes it is merged into `main`. A record in an open pull request is a draft, whatever its `status` says.
- **An agent never marks anything decided outside a pull request the maintainer merged.** Not in a contract, a board row, an ADR or a description. A contract may cite a record that is on `main`, or name one by its id while the pull request that adds it is still open; until then the answer is not decided.
- **An agent never improves an answer.** It quotes it. Where an answer leaves something open, the record says so, and the open part is a record of its own with `status: open`.
- **An open question an agent finds** while drafting a contract may be added as a record with `status: open`, so it is listed under **Needs your answer**. Only the maintainer answers it.
- **A changed answer supersedes, it does not edit.** A new record names the old one in `supersedes`, and the old one's `status` becomes `superseded`, in the same pull request.

This replaces the earlier rule that only the maintainer edits the Decisions page.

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

A record may also carry any of these six optional fields. A record without them is valid, and so is every record written before they existed:

| Field | What it holds |
|---|---|
| `option` | The option the answer chose: its capital letter in the Question section (`A`), or `note` when the answer was given in words |
| `proposed_by` | The GitHub name of the person whose answer the maintainer accepted |
| `answer_number` | The number of that answer on GitHub |
| `updated` | A comma-separated list of what has been brought into line with this decision: feature ids (`FNS-005`), ADR numbers (`ADR-0011`), prompt ids (`P08`) or paths in this repository (`docs/knowledge/WORK.md`). A name that does not exist fails the build |
| `practice` | `yes` on the practice question, which is counted nowhere. No other record carries it |
| `atlas_item` | The id of the decision item in the Atlas inventory that this record was written for |

Quote a value that holds YAML punctuation, such as a colon followed by a space or a ` #`: `title: "Use X: the plan"`. The site's generator refuses a record that breaks these rules, and names the file and the field.

The body has four sections, each a heading of its own: **Question**, **Answer**, **Consequences**, **Source**. Keep each short. The Answer quotes the maintainer. Consequences says what changes and where, and what the record does not decide. Source says where the answer was given and which pull request, contract or board row it belongs to.

## A record changed by the workflow

By the maintainer's decision D3 of 2026-12-02, one workflow may open the pull request that records an answer he accepted on the [Decide page](../development/DOCS-SITE.md#accepting-an-answer). It fills in `status`, `decided_on`, `option`, `proposed_by` and `answer_number`, writes the Answer section in the record's own words for the choice, and adds one line under Source. A note that came with the answer is copied as quoted text in a fenced block. It is the person's words with five things done to them: line endings made one kind, control characters removed, blank space at each end trimmed, blank space at the end of each line trimmed, and anything past 2,000 characters cut. "None of these" and "I need more information" decide nothing: they add a dated open note to the Question section. The rule above is unchanged: the record means what it says only once he merges that pull request.

`README.md` and `TEMPLATE.md` in this folder are not records; the generator skips those two names. `index.md` is reserved for the generated register.
