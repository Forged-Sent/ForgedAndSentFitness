# Decide from the site

How a colleague says what he thinks about an open question, and how the maintainer turns an answer into a recorded decision. The Decide page is here: https://forged-sent.github.io/ForgedAndSentFitness/decide/

An answer is an opinion. Nothing is decided until Chad accepts an answer **and** merges the pull request that records it. How the page, the workflows and their permissions are built is in [Documentation site](DOCS-SITE.md#decide-page).

## For a colleague

You need a GitHub account, and Chad has to add you to the project once. You do not need git.

1. Open the [Decide page](https://forged-sent.github.io/ForgedAndSentFitness/decide/). Each card is one open question, with its tier (**Needed now**, **Next** or **Later**), its short code (such as Today-Q4 or S4a-W2) and its short name (such as *Today mission complete*), the words people use for it. To go straight to a card, type its code in **Jump to a question by its code** at the top and press **Go**, or add the code to the page's address (`…/decide/#Today-Q4`). **Start here** at the top lists at most ten to answer first. A card that says it is an area note is not a question yet and takes no answer.
2. Read the card. **What an answer changes** on the card says what is waiting on it.
3. Pick a choice. Add a note if you want to say why. Where a card has no written choices yet, the note is your answer.
4. Press **Post my answer**. GitHub opens in a new tab with a form already filled in. Sign in if it asks.
5. Press the green button at the bottom of that form. You are done. Come back to the page's tab: you are still on the same card, it says you opened its form from this device, and a link takes you to the next question nobody has answered. If your phone reloaded the page meanwhile, the page goes back to the card you answered last (for two hours). Which cards you opened the form for is kept only in your own browser, for 30 days; the page cannot tell whether you then pressed the green button. Whether posting should skip GitHub's tab altogether is an open question (record `2026-12-16-answer-from-the-site-without-opening-github`).

Within a few minutes a reply appears under your answer on GitHub, and your answer shows on the card under **What people think**.

- **Changed your mind?** Post again from the same card. Your newest answer is the one that counts.
- **None of the choices fit?** Pick **None of these** or **I need more information** and say what is missing in the note.
- **Your note is public.** This project is public, so anyone can read your answer and your note once you post. The note also travels to GitHub as soon as the form opens.
- **Questions whose wording is not approved yet.** A card under **Wording not approved yet** is a question whose record is still in a pull request Chad has not merged. You can answer it now and your answer counts the same way. Its wording may still change; an answer counts for the words its author read. Chad can record a decision once that pull request is merged.
- **Leave the first two boxes of the form as they are.** They say which question and which choice. To pick something else, go back to the card.

If the reply says your answer was not counted, it also says why and what to do. The usual reason is that Chad has not added you to the project yet.

## Who is told that a question waits

Nobody has to tell the team by hand. By the maintainer's decisions D2, D3 and D5 of 2026-12-05, one workflow, **Tell the team a decision waits** ([decision-notify.yml](../../.github/workflows/decision-notify.yml)), does it on GitHub, in one issue: **Decisions waiting for the team**.

- **When a question opens.** A pull request that adds an open record, or sets a record back to open, is merged into `main`. A few minutes later one comment on that issue names each question that opened, by its short code and title, links its card on the Decide page, says what waits on it and mentions the people asked for it. GitHub tells them as it tells anyone who is mentioned: on github.com and, if they have it turned on, by email.
- **Every Monday at 07:00 Arizona time.** One comment lists every question still open but the practice question and the area notes (which have no Post button), by its short code and title, oldest first, with how many days it has been open and who is asked. The age counts from the date in the question's record; a record that was decided and set back to open keeps its first date. A question with no record yet has no date and comes last. Nothing is posted when nothing is open. GitHub can start a scheduled run late when it is busy.
- **The issue.** If it does not exist, the workflow opens it first. Its text says what it is for and that answers go on the Decide page, not there. Nothing written on the issue is read as an answer.
- **Who is asked.** The file [`.github/decision-people.yml`](../../.github/decision-people.yml). Today: everyone on the team `Forged-Sent/app-reviewers` for every question, and Chad always. A record may name its own people in its `ask` field; then the file's default is not used for that question, and Chad is still asked. Each card on the Decide page says **Asked:** with the names, and the date the question was opened.
- **Each person is mentioned once in a comment**, in the last line, however many questions he is asked about. A comment that would be too long for GitHub is split, and each part mentions its own people.
- **A record's words cannot mention anyone.** A question's title is escaped before it goes into a comment: an `@` or a `#` in it gets an invisible character after it, so GitHub reads no mention and no link to an issue, and a link to anywhere but this site or this repository is removed.
- **A name that cannot be mentioned is not mentioned.** A person who is not a collaborator on this repository, a team of another organisation, or a name GitHub could not be asked about, is left out, and the site lists it under **Needs your attention**, "Names that are not mentioned".

**What the workflow's token may do.** GitHub's narrowest grant for writing a comment is write access to every issue of this repository; there is no grant for one issue. The script finds its one issue by its title, its author (github-actions) and a hidden mark in its text, and comments there and nowhere else. A record names a team only if this file names that team too: a team that only a record's `ask` names is never mentioned.

**One run at a time.** Two runs of the workflow never overlap, so the issue is opened once. GitHub keeps one waiting run and cancels an older waiting one; a notice lost that way is in the next Monday list.

**A team mention.** GitHub's documentation says that when a member of the organisation mentions a team, every member of the team is told. It does not say what happens when a workflow mentions one, and the workflow is not a member of the organisation. So the file can list a team's members under `team_members`; then they are mentioned by name in place of the team. While a team has no members listed, the team itself is mentioned. The test after merging, below, shows which works.

### Change who is asked

Edit `.github/decision-people.yml` in a pull request and merge it. Every name in it is mentioned in public, so add only someone who agreed to be asked, and who is a collaborator on this repository (Settings, then Collaborators and teams). A name with a slash is a team of this organisation. To ask particular people about one question, put their names in that record's `ask` field, separated by commas, without `@`. Agents never add a name to either.

### Turn the notices off

**Actions**, then **Tell the team a decision waits**, then the **...** menu, then **Disable workflow**. Nothing more is posted; the issue and its comments stay. To stop mentioning one person, take the name out of the file. Closing the issue does not stop the workflow: the next notice opens a new one.

### The test after merging

The workflow runs only from `main`, so it cannot be tried before. Do these in order once this is merged. If a step does not do what is written here, disable the workflow and say what you saw.

1. **Post the first list by hand.** **Actions**, then **Tell the team a decision waits**, then **Run workflow** on `main`. *Expect,* within a minute or two: a new issue **Decisions waiting for the team**, opened by github-actions, and one comment on it that lists every open question, oldest first, each with its age in days, a link to its card and **Asked:** `Forged-Sent/app-reviewers`, `Chadillac12`; its last line mentions `@Forged-Sent/app-reviewers @Chadillac12`. The practice question is not in it.
2. **See who was told.** Chad: your notifications on github.com show the mention. Ask one member of `app-reviewers` whether GitHub told them. If they were not told, the team mention by a workflow does not reach its members: list the team's members under `team_members` in the people file, in a pull request, and run step 1 again.
3. **Run it by hand again.** *Expect:* a second list comment. A list started by hand always posts; a scheduled list posts once a day at most.
4. **Set the practice question back to open.** It has to be decided first. If it is still open, accept a practice answer as in "The first test" below and this time merge the pull request it opens: the practice question then reads as decided. Then press **Revert** on that merged pull request and merge the pull request GitHub opens, which sets the record back to `status: open`. *Expect,* a few minutes after that second merge: one comment that names "Practice: which of these would you rather have for lunch on Friday?", says it is a practice question, links its card, says "No screen waits on this yet." and mentions the same people once. The merge that decided it posts nothing, and neither does a merge that changes nothing under `docs/decisions/`.
5. **Wait for Monday.** *Expect,* on Monday soon after 07:00 Arizona time: one list comment, as in step 1.

**NOT VERIFIED.** The script was run against a made-up GitHub and real git repositories on a workstation. No comment has been posted, nobody has been notified, and the schedule has not run.

## For the maintainer

### Once

1. **Let the workflow open pull requests.** In the repository: **Settings**, then **Actions**, then **General**. Under "Workflow permissions", tick **Allow GitHub Actions to create and approve pull requests** and press **Save**. On 2026-12-04 this was off.
2. **Add each colleague with the Triage role** (Settings, then Collaborators and teams). Only an answer from someone with Triage or higher is shown or counted.

The labels `decision-answer` and `decision-accepted` already exist.

### Accept an answer

Answers waiting for you are listed on the site's home page under **Needs your attention**, and each answer on a card has a link, **Chad: accept this**, that opens it on GitHub.

1. Open the answer. In the right-hand column, under **Labels**, add `decision-accepted`.
2. Or answer the question yourself from its card. Your own answer needs no label.

About a minute later a reply under the answer links a pull request named "Decision: ..." with the question's title. If something is wrong, the reply says what instead: the label was added by someone else, the answer was edited after you accepted it, the question is already decided, the choice's wording changed since the answer was written, the author has a newer answer, a pull request for that record is already open, or `main` or the question itself changed in the seconds it took (then read it and add the label again).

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

### After the merge: bring the files into line

A decision usually leaves files that still say what they said before: a contract, a row on the work board, a task prompt. The site lists them under **Decided, still to apply**, on the Decide page and on the home page, and the Atlas marks each one "Needs update".

1. On the Decide page, under **Decided, still to apply**, press **Chad: copy the prompt that applies this** beside the decision. In the Atlas, **Copy apply brief** gives the same text.
2. Paste it into a fresh agent session in this repository.
3. The agent changes those files, names them in the record's `updated` field, and opens one pull request. It may not change the decision and may not approve a contract. If the answer does not settle what a file should say, it stops and asks you.
4. Read that pull request and merge it. At the next build the decision leaves the list.

The prompt is [P18](../reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md). Nothing forces this step: "Needs update" is a reminder and never fails a check.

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
| The filled-in form | Delete `.github/ISSUE_TEMPLATE/decision-answer.yml` in a pull request. **Post my answer** then opens GitHub's blank new-issue page. Anyone can still open an issue by hand, as on any public repository; one without the form's three fields is not read as an answer, and with the workflows above disabled nothing reads it at all |
| Any workflow opening a pull request | Untick **Allow GitHub Actions to create and approve pull requests** |
| Notices that a question waits, and the weekly list | Disable **Tell the team a decision waits** the same way |

Answers already posted stay on GitHub. Closing one takes it off the page.

## The practice question

At the bottom of the Decide page, under **Try it: a practice question**, is a question about Friday's lunch. It is marked as practice, nothing depends on it, and it is left out of every count on the site and in the Atlas. It goes the same way as a real question, so it is how to try all of this.

**To reset it,** close the pull request it produced without merging: **Close pull request**, then **Delete branch**. The record on `main` never changed, so the question is open again at once. Close the practice answers on GitHub when you are done, so they leave the card. To try again, post a new answer, or take the label `decision-accepted` off an old one and add it again.

If the practice pull request is merged by mistake, the practice question reads as decided and leaves the page. To bring it back, press **Revert** on that merged pull request and merge the pull request GitHub then opens.

## The first test, once this is on `main`

None of the workflows can run before then. Do these in order, on the practice question only. If a step does not do what is written here, stop, turn that workflow off (the table above) and say what you saw. Nothing else depends on it.

1. Do the two steps under "Once": tick the setting, and give one colleague the Triage role. A second account of your own with Triage does as well.
2. **As the colleague:** open the Decide page, go to the practice question at the bottom, pick **B**, type a note, press **Post my answer**, and press the green button on GitHub. *Expect:* within a few minutes a reply under the answer saying it counts, and Chad is assigned to it.
3. *Expect, a few minutes later:* under **Actions**, a run of **Answer shows on the site** and then one of **Documentation site**. On the Decide page the practice card shows the answer under **What people think**. The home page does not list it: practice answers are not counted there.
4. **As someone without the role** (signed in with an account that is not on the project): post an answer to the practice question. *Expect:* a reply saying it is not counted and why, nothing on the site, and no run of **Documentation site** for it.
5. **As the colleague:** add the label `decision-accepted` to your own answer. *Expect:* a reply saying the label was added by someone other than Chad, and no pull request. Take the label off again.
6. **As Chad:** open the colleague's answer and add the label `decision-accepted`. *Expect, in about a minute:* under **Actions**, a run of **Record an accepted answer** with both jobs green, and a reply under the answer linking a pull request named "Decision: Practice: ...".
7. Open that pull request. *Expect:* **Files changed** shows one file, `docs/decisions/2026-12-02-practice-question.md`, with `status: decided`, `option: B`, the colleague's name in `proposed_by`, and the note as quoted text. The description says it is the practice question.
8. Press **Approve workflows to run** and wait. *Expect:* `ci-gate` turns green.
9. **Do not merge.** Press **Close pull request**, then **Delete branch**. *Expect:* the practice question is still on the Decide page, open.
10. **As the colleague:** edit the answer on GitHub and change the note. **As Chad:** take the label off and add it again. *Expect:* a new pull request whose file shows the note as it reads now. Close it and delete its branch.
11. **As Chad:** post your own answer to the practice question from its card. *Expect:* a pull request in about a minute, with no label. If the reply says instead that the answer was changed after you accepted it, GitHub reports a new answer as edited and the rule for your own answers is too strict: add the label to the answer, and report it. Close the pull request and delete its branch.
12. Close the practice answers.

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
| `ask` | The maintainer; agents never add a name | GitHub names of the people asked about this question, in place of the people file's routing. Chad is asked as well |

**NOT VERIFIED.** The pages, the scripts and the record change were run on a workstation against made-up answers. The form, the replies, the rebuild and the pull request cannot run until these workflows are on `main`: "The first test" above is how to find out. Prompt P18 has not been run by an agent on a real decision either, because no decision recorded since 2026-12-02 has left a file behind.
