# Decide from the site

How a colleague says what he thinks about an open question, and how the maintainer turns an answer into a recorded decision. The Decide page is here: https://forged-sent.github.io/ForgedAndSentFitness/decide/

An answer is an opinion. Nothing is decided until Chad accepts an answer **and** merges the pull request that records it. How the page, the workflows and their permissions are built is in [Documentation site](DOCS-SITE.md#decide-page).

## For a colleague

You need a GitHub account, and Chad has to add you to the project once. You do not need git.

1. Open the [Decide page](https://forged-sent.github.io/ForgedAndSentFitness/decide/). Each card is one open question. The ones that hold up the most work come first.
2. Read the card. **What an answer changes** on the card says what is waiting on it.
3. Pick a choice. Add a note if you want to say why. Where a card has no written choices yet, the note is your answer.
4. Press **Post my answer**. GitHub opens in a new tab with a form already filled in. Sign in if it asks.
5. Press the green button at the bottom of that form. You are done.

Within a few minutes a reply appears under your answer on GitHub, and your answer shows on the card under **What people think**.

- **Changed your mind?** Post again from the same card. Your newest answer is the one that counts.
- **None of the choices fit?** Pick **None of these** or **I need more information** and say what is missing in the note.
- **Your note is public.** This project is public, so anyone can read your answer and your note once you post. The note also travels to GitHub as soon as the form opens.
- **Leave the first two boxes of the form as they are.** They say which question and which choice. To pick something else, go back to the card.

If the reply says your answer was not counted, it also says why and what to do. The usual reason is that Chad has not added you to the project yet.

## For the maintainer

### Once

1. **Let the workflow open pull requests.** In the repository: **Settings**, then **Actions**, then **General**. Under "Workflow permissions", tick **Allow GitHub Actions to create and approve pull requests** and press **Save**. On 2026-12-04 this was off.
2. **Add each colleague with the Triage role** (Settings, then Collaborators and teams). Only an answer from someone with Triage or higher is shown or counted.

The labels `decision-answer` and `decision-accepted` already exist.

### Accept an answer

Answers waiting for you are listed on the site's home page under **Needs your attention**, and each answer on a card has a link, **Chad: accept this**, that opens it on GitHub.

1. Open the answer. In the right-hand column, under **Labels**, add `decision-accepted`.
2. Or answer the question yourself from its card. Your own answer needs no label.

About a minute later a reply under the answer links a pull request named "Decision: ..." with the question's title. If something is wrong, the reply says what instead: the label was added by someone else, the answer was edited after you accepted it, the question is already decided, the choice's wording changed since the answer was written, the author has a newer answer, a pull request for that record is already open, or `main` changed in the seconds it took (then add the label again).

Only your own label counts, and it covers the answer as it read when you added it. If the answer is edited afterwards, nothing is recorded: read it again, take the label off and add it again. Your own answer needs no label only while it is unedited; if you edit it, add the label to it.

"None of these" and "I need more information" can be accepted too. They decide nothing: the pull request adds a dated open note under the question, and the card stays open.

### Approve the checks, then merge

A workflow opened the pull request, so GitHub holds its checks until you allow them.

1. Open **Files changed** and read the one file. If the answer came with a note, the note is in it as quoted text: read it, because after the merge it is part of the record.
2. In the merge box at the bottom of the **Conversation** tab, press **Approve workflows to run**. From **Files changed**, the button **Awaiting approval** in the upper right opens the same panel. Checks left waiting for 30 days expire as failed.
3. Wait for `ci-gate` to turn green.
4. Press **Squash and merge**, then **Confirm squash and merge**. Then **Delete branch**.

The merge is the decision. The site rebuilds, the card leaves the Decide page, the record shows in the decision register as decided, and every open team answer to that question closes.

**To change the wording first**, edit the file in the pull request before you merge.

**To say no**, press **Close pull request**, then **Delete branch**, and take the label `decision-accepted` off the answer. The question is open exactly as before. The branch has to go: while `decision/<record id>` exists, accepting another answer to the same question opens nothing and tells you to delete it.

### Remove an answer

- **Close it** on GitHub. It leaves the page within a few minutes.
- **Delete it** (the issue's right-hand column, **Delete issue**) if it should not stay on GitHub at all. It leaves the page at the next scheduled build, within fifteen minutes.
- **Take the label `decision-answer` off it** and it stops counting. That alone does not rebuild the site: it leaves the page at the next scheduled build, within fifteen minutes.
- An answer from someone who is not on the team is never shown, so there is nothing to remove from the site. Close or delete it on GitHub as you see fit.

### Turn it all off

Each of these is separate, and none deletes anything:

| To stop | Do this |
|---|---|
| Pull requests opening when you accept | **Actions**, then **Record an accepted answer**, then the **...** menu, then **Disable workflow**. A decision is then recorded with prompt P17, as before |
| Replies under answers | Disable **Answer to a decision** the same way |
| The site rebuilding for each answer | Disable **Answer shows on the site**. Answers then show at the next scheduled build |
| Colleagues posting at all | Delete `.github/ISSUE_TEMPLATE/decision-answer.yml` in a pull request. **Post my answer** then opens a blank page on GitHub |
| Any workflow opening a pull request | Untick **Allow GitHub Actions to create and approve pull requests** |

Answers already posted stay on GitHub. Closing one takes it off the page.

## The record fields this adds

All are optional. A record without them is valid. The full format is in [Decision records](../decisions/README.md#the-format).

| Field | Who writes it | What it holds |
|---|---|---|
| `option` | The workflow, when you accept | The choice: its capital letter, or `note` when the answer was given in words |
| `proposed_by` | The workflow | The GitHub name of the person whose answer you accepted |
| `answer_number` | The workflow | The number of that answer on GitHub |
| `atlas_item` | The workflow, for a question that had no record | The Atlas item the record was written for |
| `updated` | An agent, after the decision | What has been brought into line with the decision: feature ids, ADR numbers, prompt ids or paths |
| `practice` | Nobody; only the practice question has it | `yes`, which keeps that record out of every count |

**NOT VERIFIED.** The pages, the scripts and the record change were run on a workstation against made-up answers. The form, the replies, the rebuild and the pull request cannot run until these workflows are on `main`.
