# Cowork review · Fuel and AI guide research

> Copied into the repository on 2026-12-08, when the branch was first published. The text is the review as written on 2026-12-07; one table row that named a folder on the maintainer's computer now names the branch. The review was made before publication, so its statements that nothing was pushed describe that day.

**Label:** Cowork review (independent, fresh context). Reviewer: Claude (Fable 5.2) in Cowork. Date: 2026-12-07, America/Phoenix.

**Scope:** review only. Nothing in the repository was edited, staged, pushed, approved or opened as a PR. No API keys, paid tools, trials or sign-ups. No project file or personal data was uploaded; only public vendor and platform pages were fetched.

**Not a CI result and not a review-helper result.** I did not run the repository's Claude patch helper. No hosted `ci-gate` exists for this head (the branch is not on the remote).

## Verdict: Ready with specific caveats

You can make first-release decisions from this package. The prices, the arithmetic and the status of every record hold up. Four conclusions need evidence before you lean on them:

1. **Anything that involves Passio or another specialist food service.** No accuracy evidence, unanswered plan terms, and a 110x to 420x cost step over the general-model option.
2. **The local-only shape (A) as a way to deliver "say it and it logs".** It depends on which phones your men own. Nobody has that list.
3. **The diary-backup record.** It treats one reading of an Apple rule as settled and leaves out the most obvious recovery option.
4. **Photo estimates from the model that was priced.** The $1.58 figure uses the cheapest Gemini model. The accuracy studies cited are for larger 2024 models.

## What I reviewed

| Item | Observed |
|---|---|
| Worktree | The worktree of branch `codex/research-ai-guide-fuel` on the maintainer's Windows PC (a linked worktree; Git read through the Windows host with `--no-optional-locks`) |
| Branch | `codex/research-ai-guide-fuel` (matches expected) |
| Head | `a05bee10ee94139bdddc519a8cdb9cfae34e297d` (matches expected `a05bee1`) |
| Working tree | Clean. Only ignored paths present (`.review/`, `build/`, `__pycache__`) |
| Against `origin/main` | Ahead 55, behind 6. Merge base `8bc025f`. Remote `main` is `c851126` (confirmed with `git ls-remote`) |
| Remote branch / PR / CI | The branch is **not on the remote**. No PR, no hosted check. Nothing to observe |
| Change set | 51 files, 2,409 insertions, 5 deletions against `origin/main` |
| Files read in full | README, fuel.md, ai-guide.md, method.md, cost-model.md, cost-model.csv, prices.csv, all six trade studies and their score and usage CSVs, both proposed ADRs, the 17 new records (seven with their full option text; ten by question, choices, pick, answer and consequences), the diffs to the six existing Fuel records, FNS-011 requirements and `page-flow.json` |
| Read after forming my own findings | The handoff (`research-ai-guide-fuel-report.md`), the first patch review (`.review/summary.md`), the first source audit and its three price follow-ups |

**Main has moved.** The 6 commits on `origin/main` touch 83 files. One overlaps this branch (`page-flow.json`). They also change the workout contract, the S4a W1 and W3 records, `WORK.md` and the board tooling (#158, #161). The research cites those files at older commits, so the workout-command table in ai-guide.md section B should be re-read against current `main` before anyone builds from it.

## The three findings most likely to change what we build or pay

### 1. A specialist food service is a $175 to $670 a month decision at 15 men, on no accuracy evidence

- General model plus a local catalogue (shape B): **$1.58** a month at 15 men. Passio (shape C): **$174.91 to $374.91** on Starter or **$599.91 to $669.91** on Growth. All figures reproduce.
- The research found no independent accuracy measurement for Passio. Its own photo trade (T2) ranks the general model above Passio, 2.81 to 2.32.
- **Starter cannot pick its model.** Passio's pricing page says Starter always bills the default model, and gives typical default usage of 4,462 tokens for a text or voice log and 5,857 for a meal photo. So the research's "low" Starter case (2,000 and 5,000 tokens, $174.91) is not something you can select. At the vendor's own typical default figures the 15-man workload is 6,495,210 tokens: **Starter $249.91, Growth $619.91** combined. At 150 men it is 64,945,125 tokens: Starter $1,708.06, Growth $1,208.06. Both sit inside the published ranges, so the ranges stand, but the low end of Starter does not.
- **The $370 a month gap between Starter and Growth rests on one unanswered vendor question.** The trust page offers no-training, no-retention routing only on Growth and Pro, as an opt-in. That supports the research's reason for pricing Growth. The same page excludes some routes from that mode, so whether the default photo route (an OpenAI model) qualifies, and what a qualifying photo call costs in tokens, is not established.
- Passio's licence terms say nothing about keeping returned nutrient values after you cancel.

**What this means:** do not commit to Passio from this package. If photos ship in the first release, start with the general model and the local catalogue, and measure it.

### 2. The $0 local shape depends on phones nobody has listed

- Shape A promises dictation "where local speech works" and flexible wording "on eligible phones". The research correctly marks coverage NOT VERIFIED and says a device inventory is needed. I agree, and it is the cheapest missing evidence in the package: 15 rows of phone model and OS version.
- Apple publishes no device list for its new on-device transcriber and tells developers to check at runtime. On-device generation needs iPhone 15 Pro, iPhone 16 or later. On Android it needs Gemini Nano phones such as Pixel 9 or 10 or Galaxy S25.
- **New, not in the research:** the Android `SpeechRecognizer` reference page, as my fetch tool rendered it, marks both `createOnDeviceSpeechRecognizer` and `isOnDeviceRecognitionAvailable` as "Deprecated in API level 10000" (a placeholder level) with no replacement named. T3's leader and the dictation pick rest on those two calls. Treat Android local dictation as needing confirmation.
- On every other phone, shape A means rules-only parsing: "bench 225 for 8, 8 and 6" works if the grammar covers it, and anything else opens the form. That may not be the "very intuitive" entry you asked for.

**What this means:** collect the phone list before choosing between local-only and hosted interpretation. If most of the 15 are on older phones, shape A does not deliver dictated or free-form entry for them.

### 3. The diary-backup record would have a man lose his food history, based on an unconfirmed reading

- The record's pick (A) keeps Fuel out of phone backups on both platforms and offers a manual export. The record itself says a readable export needs a separate import design. Result as written: replace or lose a phone and the diary is gone unless he exported, and even then it does not restore.
- The basis is Apple guideline 5.1.3(ii). The quoted rule is real: apps "may not store personal health information in iCloud". Whether that covers a user's own iCloud **device backup** of an app's database is an interpretation. The research did not confirm it with Apple, and the record's question states it as fact.
- If the reading is right, it also applies to body data when that ships under Q8, and the 2026-11-17 decision to leave phone backups on would need the same look. If it is wrong, Fuel does not need a separate store at all.
- The record offers no option where the diary is recovered from his own account. It treats FNS-005's *proposed* "nutrition does not sync" as a boundary. FNS-005 is `status: proposed`, `approved_by: none`.

**What this means:** get one answer from Apple (Developer Support or an App Review enquiry) or counsel before answering this record. It decides whether you build a second database, an export and an import.

## Which conclusions you can use now

| Conclusion | Use it? | Basis |
|---|---|---|
| The first-release record is open and nothing about Fuel or the guide is approved | **Yes** | Read on this branch and on `origin/main`: `status: open`, Answer "Not answered yet", note text "Nothing is decided" |
| USDA FoodData Central is the base catalogue: CC0, bulk download, $0, works offline, clear right to keep history | **Yes** | S005 and S007 read. T1 lead (4.40) survives any 10-point weight shift and any single rating change |
| Commercial food APIs do not let you keep nutrient history by default | **Yes** | fatsecret: IDs indefinitely, other data 24 hours. Edamam: six fields, active subscription, password. Nutritionix agreement: caching prohibited without written consent, destroy on termination. Passio terms: silent |
| Hosted interpretation by a general model is cheap enough that cost should not drive the choice | **Yes** | $1.58 reproduces. Doubling any one assumption keeps it under $3.20. A model 10x dearer is about $16 |
| Photo portion estimates carry large errors, so a confirm-and-correct card is required | **Yes** | S133 read: 35.8% to 64.2% energy error across three models on 52 weighed photos |
| Apple requires disclosure and explicit permission before personal data goes to third-party AI | **Yes** | S103 guideline 5.1.2(i) read verbatim; S214 dates the clarification to 13 November 2025 |
| Publish-only is the simplest health-sync direction | **Yes, as a design judgment** | T5 lead (4.23) is stable. Platform facts in S102, S118 check out |
| Topic-based devotional selection needs no AI and sends nothing anywhere, but needs editorial tagging first | **Yes** | Seed parsed locally: 366 readings, no per-reading topic field (series on 29, Sent on 48, Spirit-led on 55, 12 month themes) |
| No nonprofit programme lowers API prices | **Yes** | OpenAI, Anthropic and Google programmes read: seats, Workspace, ads and maps credits, not API usage |
| A specialist food service is worth its subscription | **No. Needs evidence** | No accuracy data. Plan terms unresolved. See finding 1 |
| Shape A delivers dictation and free-form entry to your men | **No. Needs evidence** | No device inventory. See finding 2 |
| Fuel must stay out of phone backups | **No. Needs evidence** | Interpretation of 5.1.3(ii). See finding 3 |
| A photo estimate from Gemini 3.5 Flash-Lite is "decent" | **No. Needs evidence** | The priced model was never tested on food. Needs 30 or so weighed meals |
| A Fuel meal shows up correctly in Samsung Health | **No. Needs evidence** | Samsung's table lists nutrition and says sync is two-way; its walkthrough only shows Samsung to Health Connect. No device test |
| The Flutter `health` plugin can update or delete a meal Fuel wrote on iPhone | **No. Needs evidence** | CARP's guide says the record ID and version are Android-only and ignored on iOS |
| US health-data law (FTC rule, Washington act) does or does not apply | **No. Counsel** | The research frames questions for counsel and does not answer them. Correct |

## Material issues

Severity: **HIGH** could change a first-release decision. **MEDIUM** needs a correction or an answer before you rely on the passage. **LOW** is cleanup.

| # | Severity | File / section | Source | Evidence | Smallest correction |
|---|---|---|---|---|---|
| M1 | **HIGH** | `decisions/2026-12-07-fuel-device-backup.md`, Question and choices | S103, S228, S229, S198, S227 | Rule text and the backup-flag caveat are verified. The step from "apps may not store health information in iCloud" to "a device backup is barred" is not sourced. No choice recovers the diary through his account; FNS-005 is proposed, not approved | Reword the question to "may apply; not confirmed with Apple". Add a choice for account-backed recovery. Add "ask Apple or counsel" to Consequences |
| M2 | **HIGH** (evidence gap) | `ai-guide.md` section A; `T3-dictation.md`; `T4-model-location.md`; records `guide-dictation`, `guide-entry-processing` | S033, S036, S059, S061, S063 | No inventory of pilot phones. Android on-device recognizer calls show a deprecation marker on the reference page as fetched 2026-12-07; the research does not mention it | Add a device-inventory prerequisite to both records' Consequences. Re-read S036 in a browser and record the deprecation status and any replacement |
| M3 | MEDIUM | `cost-model.md` "Why the specialist scenario uses Growth"; README cost paragraph; `T2-photo.md` cost row | S019, S136, S021 | Starter is locked to the default model (stated on S019; present only as "Default models" in `prices.csv`, absent from the prose). Vendor-typical defaults give Starter $249.91 and Growth $619.91 at 15 men. No-retention mode excludes some routes | Add one row "vendor-typical default tokens" to the Starter table. Say Starter cannot choose a cheaper model. List the four questions for Passio (see "Your call") |
| M4 | MEDIUM | Picks across `fuel-food-source` (A), `fuel-barcode` (B), `fuel-photo-entry` (B), `guide-entry-processing` (A), `guide-usage-limits` (B) | S001 | Accepting every pick gives: he types nutrient numbers himself, plus a bundled-catalogue barcode, plus hosted photos, plus rules-only text, plus a hosted allowance. That is none of shapes A, B or C. Its modeled cost would be $0.31 a month (photos only), a figure that appears nowhere. The food-source pick (A) predates your note and contradicts it | Change the food-source pick to the new D with a one-line reason, or add a README sentence naming the shape the picks add up to and its cost |
| M5 | MEDIUM | `decisions/2026-12-05-fuel-first-release.md` | S001, S002 | You answered "None of these". The record still offers only A to D, and its body still says photos and voice entry "are left for later" in every choice, while FNS-011 item 5 now lists them as requested. You cannot answer this record by letter | Add lettered choices that match the three shapes (local only; general hosted model; specialist), or note that the answer will again be given in words |
| M6 | MEDIUM | `cost-model.md` "What would change the budget"; `guide-usage-limits.md` choice B | S221, S068 | Firebase AI Logic's default limit is 100 requests a minute per user, the same for every user, with no dollar cap (verified). Shape B therefore has no enforceable ceiling. The usage-limits pick (B) needs server-side counters, which means the backend gateway that T4 ranks last and shape B does not price | Say in both places that a hard ceiling requires the gateway, or that shape B relies on a lowered per-user rate limit and a billing alert |
| M7 | MEDIUM | README and `cost-model.md` headline | S071, S133 | $1.58 prices Gemini 3.5 Flash-Lite. The accuracy evidence is for GPT-4o, Claude 3.5 Sonnet and Gemini 1.5 Pro. Token budgets (800/120 text, 1,200/220 photo) are assumptions; output is billed with thinking tokens at 8.3x the input rate | Add one sentence: the model is the cheapest listed and untested on food photos; give the 10x figure (about $16 at 15 men) as the practical upper bound |
| M8 | MEDIUM | README status table, "Work-board row · NOT DONE" | (first review, slice 1) | Still open. I could not verify the stated ownership exception. On current `main`, #158 is titled "The board views are made where they are read, not committed", so the reason given (adding a row changes two committed views) appears to have expired. `WORK.md` still says the Fuel contract has six open questions | After merging `main`, add the row. Update the Fuel row's count |
| M9 | LOW | README status table, two "independent review" rows; "586 tests" sentence | (first review, slice 1) | In-flight review state is still recorded in the repository and will be untrue at merge. README says the 586 tests ran at `ceaae5d`; the handoff says `a05bee1` | Remove both rows. Keep test counts in the PR description |
| M10 | LOW | Nonprofit pricing, README and `T1-food-data.md` | S011, S078, S079 | The only nonprofit offer that changes an option is fatsecret Premier Free: free on verification, US data, barcode included, add-ons half price, and the editions table lists custom caching and storage permissions as included. It is in the ledger but not in the README, and T1 scores fatsecret 2 on cost and 2 on terms. Separately, the copy of OpenAI's nonprofit page I retrieved (undated cache) lists religious institutions as not eligible; no document addresses whether a church ministry qualifies anywhere | Add a short nonprofit paragraph to the README: who qualifies where, and that one enquiry to fatsecret settles its terms |
| M11 | LOW | `decisions/2026-12-07-guide-first-release.md` choices B to D | S206, S207, S208 | B and C restate `2026-12-05-help-search-button` choice A (local help search with "take me there"). D restates `2026-12-05-help-tour` choice B | Reduce this record to one question: does the guide answer natural-language help at all in the first release |
| M12 | LOW | `fuel.md` Flutter integration table; `fuel-health-sync.md` Consequences | S122, S125 | The changelog supports compile SDK 37 and AGP 9.1.0 for `health` 14.0.0. "Gradle 9.3.1+" and "minSdk 26" come from the source archive, which I could not open. The project is already on AGP 9.1.0 and Gradle 9.3.1 (read from `mobile/android`). The plugin now depends on an alpha Health Connect client (1.2.0-alpha06) | Cite S125 specifically for Gradle and minSdk. Note the alpha dependency |
| M13 | LOW | `sources.csv` rows S071, S072, S144 | S072, S144 | The cited `aistudio.google.com/docs/terms` and `/docs/usage-policies` pages returned only a script shell to a text fetch. The 55-day abuse-log retention is confirmed on `ai.google.dev`. The pricing page at the same host read normally | Add the `ai.google.dev` equivalents as alternate URLs |
| M14 | LOW | `prices.csv` P007, P020 | S013, S029, S030 | P007: the page calls the plan "Enterprise Basic"; its Vision limit of 50 a day is not in the ledger. P020: the landing page states OGL v3.0; the text layer of the guide's page 37 shows only "© Crown copyright 2021", so the licence panel is still not independently readable | Fix the plan name. Cite S029 as the licence source for P020 |
| M15 | LOW | "Claude's pick." on the 17 new records | AGENTS.md line 18 | The label is the house format, but these picks were written by Codex. One (`fuel-device-backup`) was added after the first Claude review. A reader will take them as Claude's recommendations | Say in the PR description that the picks on this branch are Codex's |
| M16 | LOW | `features/fuel/requirements.md` line 32 heading | S003 | The section is headed "Approved user outcome and scope" inside a contract that is proposed and unapproved. Item 5 under it now lists your requested additions, each marked BLOCKED. The heading is the template's, and it predates this branch | No change needed on this branch. Worth fixing in the template |
| M17 | LOW | `T3-dictation.md`, `T6-devotional-selection.md` | S061 | The ML Kit GenAI overview the research cites now lists on-device speech recognition and embeddings APIs. Neither trade considers them. They could give Android local dictation and local meaning-matching without bundling a model, on Nano-capable phones only | Add one line to each trade naming the option as not evaluated |

**Things I looked for and did not find.** No record is marked decided that you did not decide. No vendor claim is presented as tested app behavior; vendor statements are attributed ("its SDK FAQ says"). Both ADRs say "Status: Proposed". Every new BLOCKED line in FNS-011 names a record. All 230 source IDs are cited, none is unknown, and every citation is indexed in `used_in` (my script: 0 missing pairs across 38 Markdown files). All relative links and anchors resolve, and all six `contains` strings in `page-flow.json` match.

## Check 1 · Source audit

How I read: one or two `WebFetch` calls per page. That tool returns a small model's reading of the page, often from a stored copy; the copy date is noted where it was not 6 or 7 December. Apple `.md` documentation came back as raw text and was read directly. A "supported" below means the page content I saw supports the claim. It is not a legal reading.

| ID | Page and section read | What the reports use it for | Result |
|---|---|---|---|
| S005 | USDA API guide: licensing, access, rate limits | CC0, credit requested, 1,000 requests an hour per IP on the hosted API | Supported. No overstatement |
| S007 | USDA downloads: latest-release table | October 2026 release; full CSV 3.1 GB unzipped | Supported (zip 463 MB; FNDDS still 10/2024; SR Legacy 04/2018) |
| S008 | Open Food Facts API intro: licence, rate limits | ODbL; 15 product reads and 10 searches a minute per IP; bulk export for volume | Supported. Share-alike consequences rest on S009, which I did not open |
| S011 | fatsecret editions table | Basic free with 5,000 calls a day, US only; Premier Free on verification; add-ons quoted in 25,000-input tiers with a 50% discount | Supported. **Understated:** Premier Free is listed with barcode and with custom caching and storage permissions included |
| S012 | fatsecret storable-data guide | IDs may be kept indefinitely; other data 24 hours | Supported. The page never defines "user data"; the research's caution is fair |
| S013 | Edamam plan table and caching rules | $14, $69, $299 plans; $0.015 a vision call; Core caches protein, net carbs, fat, kcal with an active subscription behind a password | Supported, including restaurant coverage (130,000 branded restaurant items), which the first review could not find |
| S015, S016 | Nutritionix agreement sections 9, 14, 15; Syndigo FAQ | The agreement bans caching without written consent; the FAQ allows it for a user's own food log | Supported. The conflict is real. Section 9 also requires destroying Nutritionix data on termination |
| S019 | Passio pricing: plans, token table | Plan prices, 75-token lookups, 2,000 to 5,000 and 5,000 to 20,000 typical ranges, auto-refill on by default | Supported. **Gap:** Starter is fixed to the default model; whole 1M refill steps confirmed; 10% over-cap grace confirmed |
| S136 | Passio trust page | No-retention routing only on Growth and Pro, opt-in; US hosting; adjustable request logs | Supported. Request-log control is not tied to a plan on the page |
| S021 | Passio tools licence terms | No grant established for keeping outputs; licensee responsible for excluding personal data | Supported. The terms are silent on output retention |
| S133 | PMC article (abstract, methods, results) | 52 photos; weight error 36.3%, 37.3%, 65.0%; energy error 35.8%, 35.8%, 64.2%; larger portions underestimated | Supported exactly |
| S134 | Nutrients article: Table 2, section 2.5 | Energy MAE 22.4, 38.5, 42.1, 48.9 kcal; Foodita 46.7% within 10% against a stated 50% threshold | Supported, including the inconsistency the research flags (stored copy 2026-10-27) |
| S031 | Apple SpeechAnalyzer reference (raw) | iOS 26; model assets must be installed | Supported |
| S033 | Apple developer forum thread 802863, accepted answer | Apple publishes no device list; check at runtime | Supported (stored copy 2026-10-24) |
| S036 | Android SpeechRecognizer reference, second half | May stream to remote servers; not for continuous use; needs microphone permission | Supported. **Not in the research:** both on-device methods carry a deprecation marker. The "added in API 31" line was not on the page as read |
| S059 | Apple Intelligence requirements | iPhone 15 Pro, 15 Pro Max, 16 or later | Supported. The page now also lists iPhone Air and iPhone Duo under iOS 27 |
| S061, S063 | ML Kit GenAI overview; Prompt API get-started | No server cost per call; Pixel 9, Pixel 10, Galaxy S25; per-app quota; API 26 minimum | Supported. The overview now also lists Pixel 11 and S26, and speech and embeddings APIs |
| S102 | HealthKit "Authorizing access" (raw) | Read denial is indistinguishable from no data; write status can be checked; limited date window | Supported exactly |
| S126, S127 | Apple Health iCloud support page; Health Connect backup help | Health data can sync to iCloud, encrypted; Health Connect scheduled export on Android 14 and later; turning it off leaves old exports | Supported |
| S105, S106 | Samsung Health blog and FAQ | Sync since Samsung Health 6.22.5; nutrition in the table; hydration absent; food walkthrough is Samsung to Health Connect | Supported. The research's NOT VERIFIED on the reverse direction is the right call |
| S118 | Health Connect get-started | Framework module on Android 14 and later; SDK from API 26; app needs API 28 | Supported |
| S122, S124 | `health` changelog; CARP nutrition guide | 14.0.0 exists; Dart 3.12, Flutter 3.44, compile SDK 37, AGP 9.1.0; thiamin and empty-meal fixes; record ID and version Android-only; Android meal ignores water; standalone water in litres | Supported, except Gradle and minSdk (archive not opened). The package page's stored copy (26 October) still showed 13.3.2 |
| S103, S214 | App Review Guidelines 5.1.2(i), 5.1.3(i) and (ii); Apple news post | Explicit permission before sharing with third-party AI; no false health writes; no personal health information in iCloud | Supported verbatim. The device-backup application is the research's inference (M1) |
| S215, S216 | Google Play AI-generated content policy and its explainer | In-app flagging required; limited-scope exceptions | Supported |
| S042, S082 | OpenAI data controls table; Anthropic retention article | Transcription endpoint: no abuse-log content, no state; embeddings 30 days; flagged images retained even under zero retention; Anthropic 30 days with listed exceptions | Supported |
| S228, S229 | Apple iCloud backup guidance (raw); Android Auto Backup | The exclusion flag is guidance, not a guarantee; Android separates cloud backup from device transfer | Supported verbatim for Apple |
| S218 | FTC compliance guidance | Diet app with weight entry and restaurant calorie lookup is the FTC's own example; unauthorized disclosure is a breach | Supported. S217 (the rule text) not opened |
| S221 | Firebase AI Logic quotas | 100 requests a minute per user by default; no monthly dollar cap | Supported |

**Not readable or blocked:** S072 and S144 (script shell at the cited host; the 55-day figure corroborated at `ai.google.dev`), S018 (client error; the register itself records a redirect to the homepage), S002 (the PR page: the fetch service's shared rate limit on github.com, twice; the GitHub connector also returned a header error). S030 opened but its licence panel is not in the text layer.

## Check 2 · Price rows (37 of 37 examined)

**Result: 35 confirmed against the official page, 2 partial. No figure contradicts its source.** Five rows have no public figure to check (P005, P006, P011, P012 contact sales; P036 unknown); for those I confirmed that the page shows no price and checked the stated conditions.

| Rows | Ledger | Page read | Result |
|---|---|---|---|
| P001 | USDA data licence $0 | S005, S007 | Confirmed |
| P002 | Open Food Facts $0 | S008 | Confirmed (rate limits as stated) |
| P003 to P006 | fatsecret Basic $0; Premier Free $0 if accepted; Premier and add-ons by quote | S011 | Confirmed. Nonprofit "yes" correctly sits only on P004 and P006 |
| P007 | Edamam Basic $14 | S013 | Confirmed. Plan name and Vision daily limit: see M14 |
| P008 to P011 | Edamam Core $69, vision $0.015, Plus $299, Unlimited by contract | S013 | Confirmed, including quotas and caching limits |
| P012 | Nutritionix by quote | S015, S016, S230 (S018 failed) | **Partial.** Sales-only, no figure exists. Conditions confirmed |
| P013 to P018 | Passio Starter $99 / 1M / $25 refill; Growth $599 / 5M / $10; Pro $2,999 / 100M / $2.50 | S019 | Confirmed. See M3 for the Starter model lock |
| P019 | ML Kit barcode $0 | S023, S024, S025, S026 | Confirmed (on device, API 23, usage metrics sent) |
| P020 | CoFID $0 under OGL v3 | S029, S030 | **Partial.** Landing page confirms OGL v3.0; page-37 panel unreadable as text |
| P021 | GPT-Transcribe $0.0045 a minute; nonprofit "no" | S041, S078 | Confirmed |
| P022, P023 | Google Speech-to-Text V1 no-logging $0.024 after 60 free minutes; V2 $0.016, no free minutes | S043 | Confirmed, including per-second rounding and per-channel billing (stored copy 2026-10-27) |
| P024, P025 | Apple and Android on-device models $0 per request | S059, S060, S061 | Confirmed (S084 not opened) |
| P026 | Firebase AI Logic proxy $0 | S068 | Confirmed. Prepayment and separately billed services confirmed |
| P027, P028 | Gemini 3.5 Flash-Lite $0.30 in, $2.50 out including thinking tokens | S071 | Confirmed. The free tier exists and its data is used to improve products, so excluding it was right |
| P029, P030 | GPT-6 Luna $0.10 in, $0.50 out, up to 272K input | S074 | Confirmed |
| P031, P032 | Claude Haiku 5.5 $0.10 in, $0.50 out, prompts up to 100k; US-only 1.1x | S075 | Confirmed. The identical Luna and Haiku rates are real, not a copy error |
| P033 | Cloud Functions $0.40 per million after 2M a month | S077 | Confirmed, including the daily calculation note |
| P034, P035 | `health` and `health_connector` MIT, $0 | S098, S131 | Confirmed |
| P036 | LogMeal price unknown | S139 | Confirmed that no price is public; trial and per-user limits as stated |
| P037 | text-embedding-3-small $0.02 per million | S153 | Confirmed |

**Caching and retention rights.** No row claims a caching discount; the model assumes no cache hits, which is conservative. Retention rights are stated as limits, not grants, in every commercial food row. That matches the pages.

**Passio Starter against Growth.** Prices, included tokens and refill prices are exact. Starter is cheaper up to 31M tokens a month; from 32M Growth is cheaper ($869 against $874). At 15 men you are at 3.7M to 11.8M, so Starter is cheaper by $295 to $425 a month *if* its processing terms are acceptable. At 150 men low usage (37.1M) Growth is already cheaper. Pro ($2,999) never wins in these scenarios.

## Check 3 · Numbers

I recomputed everything from the CSV inputs with exact fractions in my own script, not the author's checker.

| What | Count | Result |
|---|---|---|
| Weighted means, T1 to T6 | 27 alternatives | All 27 match to two decimals |
| T1, every option | 8 | 3.92, 4.40, 3.35, 2.75, 2.85, 2.65, 2.71, 2.09 |
| T4, every option | 4 | 3.93, 3.72, 2.68, 2.64 |
| Published sensitivity crossings | 17 | All reproduce (for example T1 ease 58.537%, T4 accuracy 30.58%, T6 ease 21.30%; T2 photo-only 37.58% and 56.70%) |
| Monthly scenarios, 15 and 150 men | 8 rows | All match to five decimals |
| Starter alternates | 4 | All match ($174.91, $374.91, $1,033.06, $3,058.06) |
| T2, T3, T4, T6 usage rows | 34 | All match |

### Where $1.58 comes from

- **Volume:** 15 men x 30 days x 6 hosted requests a day = **2,700 requests**: 1,012 typed or dictated meals, 338 meal photos (a quarter of 1,350 meals, rounded up), 900 workout commands, 450 help questions.
- **Unit prices:** a text request is 800 input and 120 output tokens = $0.00054. A photo is 1,200 input and 220 output tokens = $0.00091. Both at Gemini 3.5 Flash-Lite paid rates, $0.30 and $2.50 per million.
- **Sum:** 2,362 x $0.00054 = $1.27548, plus 338 x $0.00091 = $0.30758. Total **$1.58306**. About 11 cents a man.

**What it buys:** Google's inference charge for those 2,700 requests. Nothing else.

**What it excludes:** retries; a second model call; thinking tokens beyond the 120 or 220 output budget; the Gemini prepayment; any backend gateway or spend cap; logging and monitoring; building and updating the food catalogue; Apple and Google developer memberships; engineering, editorial and legal time; taxes. Dictation costs nothing only because it is local, and the devotional lookup only because it is a local table.

**Which assumption moves it most:**

| Change | Monthly at 15 men | Effect |
|---|---|---|
| Choose a specialist instead (Passio) | $174.91 to $669.91 | 110x to 420x. This is the one that matters |
| Requests per man per day doubled (6 to 12) | $3.17 | +100%, linear |
| Output tokens doubled | $2.48 | +57%. Output costs 8.3x input and includes thinking |
| 1,000 thinking tokens added to every call | $8.33 | 5.3x. The largest unit-price risk |
| Input tokens doubled | $2.27 | +43% |
| Half of meals photographed instead of a quarter | $1.71 | +8% |
| A $0.10 / $0.50 model (Luna or Haiku 5.5) | $0.41 | -74% |

Within shape B nothing realistic takes 15 men past about $20 a month.

### 150 men

- **$15.83** is 27,000 requests. It is 10x the 15-man figure less a fifth of a cent, because 338 photos was a round-up of 337.5 and 3,375 is exact.
- **Free-tier effects:** none in shape B (the Gemini free tier is excluded on purpose). In shape C the 29,363 backend calls use 1.5% of the Cloud Functions allowance, so invocations stay at $0; that allowance is calculated daily, so a burst could bill. Passio's included tokens stop mattering: Growth's 5M covers 4% to 13% of usage and refills dominate, so cost per man falls from about $40 to $45 at 15 men to about $6 to $12.
- Starter and Growth swap order between the two cohorts (see check 2).

### Rankings under a modest weight change

I tested every transfer of up to 10 points between two criteria, and every single rating moved by one.

| Trade | Leader | Stable? |
|---|---|---|
| T1 food data | USDA subset 4.40 | **Stable.** No transfer or single rating change moves it. Below third place the order is soft: Passio and fatsecret swap on a 2-point transfer; four commercial options sit within 0.20 |
| T2 photo | Search 4.00; among photo routes, general vision 2.81 | **Stable** |
| T3 dictation | Local only 3.85 | **Stable** |
| T4 model location | Local rules 3.93 over native models 3.72 | **Soft.** Moving 7 points from Terms to Accuracy ties them; 8 flips it. Firebase and callable (2.68, 2.64) swap on a 1-point transfer |
| T5 health sync | Publish 4.23 | **Stable** |
| T6 devotional | Topic picker 4.63 over word matching 4.55 | **A tie in practice.** Moving 4 points from Accuracy to Ease ties them; 5 flips it. Lowering any one of five topic-picker ratings by one also flips it. Since word matching includes the topic list, this changes little |

## Check 4 · Read as the person deciding what to build

| | A · local only | B · general hosted model | C · specialist |
|---|---|---|---|
| Food log, macro bars, copy day, 7-day chart | Yes | Yes | Yes |
| Saved meals and recipes | Yes | Yes | Yes |
| Photo estimate he can correct | **No. Deferred** | Yes | Yes |
| "Two eggs and toast", typed | Rules grammar only; wider wording only on newer phones | Yes | Yes |
| Dictated entry | Only where the phone has local speech | Same local speech; typed otherwise | Local, or an uploaded clip if he allows it |
| Barcode | Yes, against the bundled catalogue | Yes | Yes |
| Apple Health and Health Connect | Export modeled; direction open | Same | Same |
| Devotional by reviewed topic | Yes, local | Yes, local | Yes, local |
| Modeled monthly cost, 15 / 150 men | $0 / $0 | $1.58 / $15.83 | $599.91 to $669.91 / $938.06 to $1,748.06 (Starter $174.91 to $374.91 at 15) |
| **Delivers what you asked for** | **No** (no photos; free-form entry depends on the phone) | **Yes, on paper** | **Yes, on paper** |

**Where he must confirm by hand.** Every AI proposal ends in an editable card and a Save tap in all three shapes. Health writes carry only confirmed entries. A first-send permission screen is needed per recipient before any upload. A no-match or timeout always falls back to the ordinary form.

**What works offline.** A: everything. B and C: saved meals, search, barcode against the bundled catalogue, manual entry, local dictation where present, topic and series reading. Not offline: photo estimates and free-form interpretation.

**What leaves the phone.**

| Shape | Leaves | To whom |
|---|---|---|
| A | Nothing from entry. Confirmed nutrients and water if he turns on health export | The phone's health store, and from there wherever his own iCloud or Health Connect export settings send it |
| B | Meal words, a cropped re-encoded photo, workout and help text, the candidate list for the task | Google (paid Gemini through Firebase AI Logic). Abuse logs kept 55 days (confirmed). The research adds that processing may occur in any country where Google has facilities; that is from the terms page I could not read |
| C | The same, plus optional short audio clips | The ministry backend, Passio and its subprocessors (Google Cloud, OpenAI, possibly xAI), OpenAI for transcription, Google for workout and help text |
| All | His journal file is already in his phone backup today (decision of 2026-11-17). Fuel tables in the same file would travel with it | Apple or Google backup |

**Untested.** Everything. No device run, no model call, no build, no vendor account, no pilot measurement. The research says so consistently.

### The four boundaries you asked me to check

| Boundary | Holds in the documents? | Residual risk |
|---|---|---|
| Another man's data stays inaccessible | Yes. Owner and group checks stay in app code; the model gets no read tool; FNS-011 keeps a second-profile negative test | Two admin-side paths. If Firebase AI monitoring is switched on, sampled prompts and responses land in Cloud Logging where project admins can read them (the research flags this and the usage-limits record excludes raw content from diagnostics). Per-account usage counters on a gateway are a new per-man record the ministry would hold; no document says who may see them |
| Nutrition never contributes to group scoring | Yes, in every record's Consequences and in FNS-011. No option feeds a score | Health export makes nutrition readable by other apps he has authorized. That is outside your app and by his choice |
| Private journal and prayer text is protected | Yes. The pick keeps the journal closed. Journal-assisted options are marked as needing a changed FNS-003 and a revisit of Q8 | In B and C a man can type a prayer or a crisis into any free-text box and it goes to the processor. The research admits client filtering cannot prevent that and proposes showing the destination before entry and keeping the devotional path local. That is a design proposal, not a requirement in any record |
| The guide selects reviewed devotionals, writes none, quotes no Scripture | Yes. Every T6 option returns an existing reading ID and human-written introduction text. ADR-0014 and four records restate it | The only generated prose contemplated anywhere is an optional paraphrase of *help* text in ai-guide.md section C. Keep it out of the devotional path if you allow it at all |

## Check 5 · Decision integrity

**PR #155 and the record's status.**
- Commit `8bc025f`, "Open note on 2026-12-05-fuel-first-release from answer 154 (#155)", is on `origin/main`. Author `github-actions[bot]`, 2026-12-06 23:30:45 -0700. One file, 34 lines added. I verified this from Git; the PR web page itself could not be fetched.
- The record, on this branch and on `origin/main`: `status: open`, `decided_on` empty, Answer "Not answered yet". The note is headed "Open note" and says "Nothing is decided."
- The research describes this accurately everywhere I checked (README, fuel.md, the record's Research section, the Atlas text, FNS-011 item 5).

**Your "build B now" instruction is not actionable as recorded.** Your note asks for water and the fast switch as an interim slice. It sits inside an open note on an open record, and FNS-011 is unapproved. Under your own rules nothing can be built from it. If you still want that slice, it needs a decided record or an approved contract section.

**Requested scope, proposed design or vendor claim presented as approved or verified:**

| Where | What | Severity |
|---|---|---|
| `fuel-device-backup.md` | An interpretation of an Apple rule stated as a rule; a proposed FNS-005 table treated as a boundary (M1) | HIGH |
| `fuel-food-source.md`, `fuel-food-mode.md` | A fourth choice (D) was added to each of two existing open records. Reasonable and within the four-choice limit, but the choice set you saw on 5 December has changed; the old picks were not revisited (M4) | MEDIUM |
| `fuel-health-sync.md` Consequences | "The released CARP plugin requires API 26" stated as fact from an archive I could not open | LOW |
| FNS-011 line 32 | Template heading says "Approved" over blocked items (M16) | LOW |
| Everything else | Proposed designs are labeled as proposals; vendor statements are attributed; ADRs are Proposed | none found |

**The revised diary-backup record.** Its cited facts check out (S103, S228, S229, and `SYSTEM.md` on current backups). Its framing does not: see M1.

**The price qualifications.** Every correction the first review asked for in the price ledger is present at this head. Two wording nits remain (M14).

**The Starter comparison.** Arithmetic correct. Rationale for modeling Growth is supported by the trust page. One omission (M3).

**Duplicates and what you can safely defer.**

| Record | Disposition |
|---|---|
| `guide-first-release` | Mostly duplicates `help-search-button` and `help-tour`. Answer those two; this one shrinks to a yes or no |
| `fuel-barcode` | Follows from the food source. If you choose a bundled catalogue, the pick (B) is close to automatic |
| `guide-task-context` | Only matters if interpretation is hosted. Falls away under local-only |
| `guide-usage-limits` | Only matters if anything is hosted. Defer until then |
| `guide-system-shortcuts` | Nothing depends on it. Defer |
| `guide-devotional-placement`, `-private-writing`, `-human-help` | Defer as a group until you decide that topical devotional selection is in the first release. `-tagging` is the one to answer early because the editorial work has the longest lead time |
| ADR-0013, ADR-0014 | Defer until the processing decision |
| `fuel-calorie-targets` | Cannot be deferred if macro bars ship: bars need targets |

## First-review findings: fixed, open, or not verifiable

| # | First-review finding (807d8b1) | Status at a05bee1 | How I checked |
|---|---|---|---|
| 1 | MEDIUM · Work-board row missing | **Open** | README still says NOT DONE; `WORK.md` has no row. Stated exception not verifiable (M8) |
| 2 | MEDIUM · FNS-011 item 5 dropped the "never in scope" line and the S4b and Rally dependency | **Fixed** | Both restored in the diff, with transfers to a processor or health store made subject to an approved scope and his permission |
| 3 | MEDIUM · Food-source pick (A) conflicts with catalogue-based picks | **Partly fixed** | Barcode and photo picks now say "if the food-source record permits a catalogue"; entry-processing A covers the manual case. The food-source pick is unchanged and the pick set still matches no costed shape (M4) |
| 4 | LOW · ADR-0013 omitted the barcode and saved-meals records | **Fixed** | Both listed |
| 5 | LOW · README records in-flight review state | **Open** | Two such rows remain (M9) |
| 6 | MEDIUM · fuel.md described planned sync as current | **Fixed** | Now "S4a is planned ... unimplemented at the inspected baseline" |
| 7 | MEDIUM · iCloud rule against backups had no open record | **Fixed, with a new concern** | Record added and linked from fuel.md and FNS-011. Its framing is M1 |
| 8 | LOW · No reason given for Growth over Starter | **Fixed** | Section and table added; arithmetic verified; see M3 |
| 9 | LOW · CARP minSdk consequence missing | **Fixed** | In fuel.md and the health-sync record. The minSdk value itself: not verified by me |
| 10 | LOW · Draft behavior on process death undefined | **Fixed** | ai-guide.md section B, the fixture table and the confirm-entry record all state it |
| 11 | LOW · Price IDs implicit by row position | **Fixed** | `price id` column present; 37 unique IDs |
| 12 | LOW · `used_in` index incomplete | **Fixed** | My script: 0 missing pairs |
| 13 | LOW · Sources summarized without saying how they were read | **Fixed** | S133 and the former 403 rows now record the alternate read |
| 14 | LOW · T6 referred to unnamed records | **Fixed** | Placement, tagging and private-writing records linked |
| 15 | LOW · T5 referred to an unlinked record | **Fixed** | Linked, with choices A to D named |
| 16 | LOW · T5 heading levels and criterion labels | **Fixed** | Headings are `##`; labels match the CSV |
| 17 | LOW · T6 did not name the model | **Fixed** | `sentence-transformers/all-MiniLM-L6-v2` named |
| S1 | Source audit · "no grace" on Passio; whole-block refills unsourced | **Fixed** | cost-model.md now says not to spend the grace; S019 confirms 1M steps |
| S2 | Source audit · nonprofit "yes" on the wrong fatsecret rows | **Fixed** | Only P004 and P006 |
| S3 | Source audit · P001 and P002 cited the wrong pages | **Fixed** | S007 and S008 added |
| S4 | Source audit · Edamam restaurant search not found | **Resolved by my read** | The page lists 130,000 branded restaurant items |
| S5 | Source audit · T3 upload share unstated; rounding rule inconsistent | **Fixed** | Both stated |
| P | Price follow-ups 1 to 3 · the row-level corrections (sources added, units, "US" claims removed, 272K threshold, 1.1x multiplier, V2 free-minute wording, LogMeal billing) | **Fixed** | Each checked against `prices.csv` |
| P020 | CoFID licence panel unreadable | **Still not independently verified** | Landing page confirms the licence (M14) |
| U1 | Unverified · identical Luna and Haiku rates | **Verified** | S074, S075 |
| U2 | Unverified · Google bills in 15-second steps? | **Verified: no** | One-second rounding, S043 |
| U3 | Unverified · 218 movements; 366 readings with 29 / 48 / 55 | **Verified** | Parsed `seed/movements.json` and `seed/devotionals.json` |
| U4 | Unverified · link targets, anchors, `contains` strings | **Verified** | Script: 0 problems |
| U5 | Unverified · FNS-008 "decided"; v254 readings confirmed | **Verified** | `2026-11-28-fns-008-item-7-one-emergency-line.md` is `status: decided`; its wording record is open |
| U6 | Unverified · 12 added set rows, 15-second rest steps in code | **Not verified** | I did not read the workout code |

## Actual coverage

| Measure | Count |
|---|---|
| Distinct source IDs opened with readable content | **64** of 230 (72 fetch calls and 1 search). Two were thin: S080 returned question headings without answers; S030 returned only its text layer |
| Source IDs attempted and unreadable or blocked | 4 (S072, S144, S018, S002) |
| Repository-internal sources read locally | S001, S003, S004 (diff), S087, S146, S227, and the S159 / S160 record headers |
| Price rows examined | **37 of 37**: 35 confirmed, 2 partial |
| Calculations run | 27 weighted means, 17 sensitivity crossings, 8 monthly scenarios, 4 Starter alternates, 34 usage rows, 6 x 72 pairwise weight transfers, all single-rating changes, 7 sensitivity cases on $1.58, 2 vendor-default Passio cases, the Starter and Growth crossover |
| Repository tests I ran | On a **copy outside the repository**, Python 3.10, no Git: `knowledge` 101 passed; `architecture` 105 passed; `decide` 217 ran with 3 errors caused by the missing Git metadata. `site` and `policy` could not run in that environment (they need a newer Python). This is not a reproduction of the claimed 586 |

**NOT VERIFIED by me**

- The claimed 586 passing tests, the 627-page site build, the browser check and the 57-to-73 question count.
- Any CI or review-helper result. None exists for this head.
- The maintainer exception said to withhold the work-board row.
- **158 of the 230 sources were not opened at all.** The ones that carry the most weight: S009 (ODbL text), S020 (Passio developer page), S034 to S039 (Apple and Android speech flags), S046 to S049 (the speech_to_text plugin), S058, S062 and S064 to S067 (on-device model and Firebase docs), S069, S070 (callable functions), S099 to S101 (Health Connect sync and the HealthKit sync identifier), S104, S108 to S117 and S119 (health data types and Play health policy), S125 (the plugin source archive), S137 to S143 (LogMeal and Nutrition5k), S150 to S152 (retrieval papers and the model card), S217 and S219 (legal texts).
- The competitor table in fuel.md section 4 (S161 to S196). I opened none of it. It does not drive any cost or ranking.
- The legal summaries beyond the one FTC guidance page.
- Gemini's additional terms (S072) at the cited URL.
- Whether the six commits now on `main` change anything the research relies on.
- Any device, model, vendor-account or build behavior.

**Tool limits to keep in mind.** `WebFetch` gives a model's reading of a page, not the page. Several reads came from stored copies up to eight weeks old (S081 12 October; S033 24 October; S043, S134 27 October; S079 15 November; S078 undated). The deprecation marker in S036 and the religious-institution line in S078 each rest on a single such read and should be confirmed in a browser.

## Your call

Three product decisions, in this order.

**1. Where a food's numbers come from** (`2026-12-05-fuel-food-source`). The evidence supports choice D with a bundled USDA catalogue as the base: free, offline, and the only source read here that clearly lets you keep and export a man's history.
*Unlocks:* the diary schema with per-entry nutrient snapshots, saved meals and recipes, copy day, charts, the barcode record (its pick becomes nearly mechanical) and the first food slice with no vendor, no cost and nothing leaving the phone. It also makes the other picks consistent.
*Optional follow-up, not a blocker:* one enquiry to fatsecret about Premier Free for a church nonprofit, as a possible second source for barcodes and restaurants.

**2. May a man's meal words and meal photos go to a hosted AI service in the first release, and if so to which kind?** This is the first-release record, the photo record and the entry-processing record answered together.
- *No:* shape A. Photos are deferred, cost is $0, and you need the phone list to know how many men get dictation.
- *Yes, a general model:* shape B. A few dollars a month. It triggers the permission screen, the store disclosures, a decision on a spend ceiling (M6) and a 30-meal weighed test before you call the estimate "decent".
- *Yes, a specialist:* not supportable yet. Ask Passio in writing first: (a) is the default photo route covered by no-retention on Starter or only with the Growth setting; (b) what a photo costs in tokens on a no-retention route; (c) whether request logs can be turned off on Starter; (d) whether saved nutrient values may be kept and exported after cancellation.
*Unlocks:* photo entry, dictation fallback, task context, usage limits, both ADRs, and the real monthly budget.
*Evidence to gather first:* the 15 phones (model and OS).

**3. Where copies of the diary may live** (`2026-12-07-fuel-device-backup` with `2026-12-07-fuel-health-sync`). Decide recovery after a lost phone and the sync direction together, because both set what FNS-011 and FNS-005 say about storage.
*Unlocks:* one database or two, export and import, the health permission strings and Play health declaration, and whether the Android minimum moves from API 24 to 26.
*Evidence to gather first:* Apple's answer on guideline 5.1.3(ii) and device backups. Publish-only (choice B) is a safe starting direction for sync.

**One housekeeping item before all three:** if you still want water and the fast switch built now, record that as a decision. As it stands your instruction is inside an open note and authorizes nothing.
