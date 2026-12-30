"""The inventory must count only what the repository can show, and must not fail on drift."""
import copy
import json
import tempfile
import unittest
from pathlib import Path

from page_flow import build_page_flow

WORK = "docs/knowledge/WORK.md"
BOARD = "# Work\n## Now\n| Step | State | Next action |\n|---|---|---|\n{rows}"
ROWS = "| Core slice | **Done** | Device acceptance |\n| Recovery | **Decision needed** | Maintainer: decide what to keep |\n"
CONTRACT = "---\nfeature_id: FNS-001\nstatus: {status}\nverified_tests: mobile/page_test.dart\n---\n# Today, saved\n"
PROPOSED = "---\nfeature_id: FNS-002\nstatus: proposed\nverified_tests: none\n---\n# Sign-in\n"
RECORD = "---\nkind: decision\ndecision_id: 2026-12-01-what-recovery-keeps\ntitle: What does recovery keep?\nstatus: {status}\n---\n## Question\n"
RECORD_PATH = "docs/decisions/2026-12-01-what-recovery-keeps.md"
PARITY = "# Parity\n| Prototype view | Flutter status | Planned in | Biggest gap |\n|---|---|---|---|\n| Today | Implemented | S1 | Boxes |\n| Sign-in | Not started | S4 | Plan |\n"


class Fixture(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.known = set()
        for path, body in {
            WORK: BOARD.format(rows=ROWS),
            "docs/knowledge/PROTOTYPE-PARITY.md": PARITY,
            "docs/features/today/feature.md": CONTRACT.format(status="approved"),
            "docs/features/sign-in/requirements.md": PROPOSED,
            "docs/prompt.md": "# Prompt\n",
            "docs/runs.md": "Ran on a Pixel 9 on 2026-12-01.\nRan on an iPhone 17 on 2026-12-02.\nRan on an emulator.\n",
            "docs/design.md": "Sign-in is reached from Settings.\n",
            "index.html": "function drawToday(){}\nfunction openSignIn(){}\nfunction drawAll(){}\nfunction openExtra(){}\n",
            "mobile/app.dart": "start()\nopen: '/today'\ngoToday: () => go()\n",
            "mobile/page.dart": "class Page {}\n",
            "mobile/page_test.dart": "test('shows the date', () {});\ntest('draws the ring', () {});\n",
            "mobile/other_test.dart": "// not recorded\n",
        }.items():
            self.write(path, body)
        self.model = {"systems": [{"id": "ui"}]}
        scope = [{"path": "docs/knowledge/PROTOTYPE-PARITY.md", "contains": "| Today |"}]
        self.raw = {
            "schema": 2, "methodology": "Counted items.",
            "groups": [{"id": "start", "label": "Start"}, {"id": "today", "label": "Today"}],
            "prompts": [{"id": "p1", "label": "Original", "note": "Slice", "kind": "original", "path": "docs/prompt.md", "workItem": "Core slice"},
                        {"id": "p2", "label": "Decide", "note": "Ask", "kind": "decide", "path": "docs/prompt.md"}],
            "blockers": [
                {"id": "sign-in-contract", "type": "contract", "contract": "FNS-002", "label": "Sign-in contract is proposed",
                 "waitingOn": "maintainer-approval", "detail": "Approve it.", "prompts": ["p2"]},
                {"id": "recovery", "type": "decision", "label": "What recovery keeps", "waitingOn": "maintainer-decision",
                 "detail": "Decide.", "work": "Recovery"}],
            "screens": [
                {"id": "launch", "kind": "entry", "label": "App start", "group": "start", "availability": "implemented",
                 "outcome": "Opens.", "gap": "No recovery.", "nextAction": "Decide recovery.", "waitingOn": "maintainer-decision",
                 "components": ["ui"], "evidence": [{"path": "mobile/app.dart", "contains": "start()"}],
                 "parts": [{"kind": "page", "label": "App", "path": "mobile/app.dart"}],
                 "items": [{"label": "Opens on Today", "state": "built", "source": "mobile/app.dart"},
                           {"label": "Recover", "state": "remaining", "blockedBy": ["recovery"]}]},
                {"id": "today", "label": "Today", "group": "today", "availability": "implemented",
                 "outcome": "See today.", "gap": "Boxes.", "nextAction": "Build the box.", "waitingOn": "agent-build",
                 "components": ["ui"], "evidence": scope, "requirements": ["FNS-001"], "tests": ["mobile/page_test.dart"],
                 "routes": [{"path": "/today", "evidence": [{"path": "mobile/app.dart", "contains": "open: '/today'"}]}],
                 "parts": [{"kind": "page", "label": "Page", "path": "mobile/page.dart"}],
                 "parity": ["Today"], "prototype": ["drawToday"], "work": ["Core slice"], "prompts": ["p1"],
                 "items": [{"label": "The date", "state": "built",
                            "tests": [{"path": "mobile/page_test.dart", "contains": "shows the date"}]},
                           {"label": "The ring", "state": "built",
                            "tests": [{"path": "mobile/page_test.dart", "contains": "draws the ring"}]},
                           {"label": "A box", "state": "remaining"}]},
                {"id": "sign-in", "label": "Sign-in", "group": "today", "availability": "planned",
                 "outcome": "Sign in.", "gap": "Not started.", "nextAction": "Approve the contract.", "waitingOn": "maintainer-approval",
                 "components": ["ui"], "evidence": [{"path": "docs/features/sign-in/requirements.md"}], "requirements": ["FNS-002"],
                 "blockedBy": ["sign-in-contract"], "dependsOn": ["today"], "parity": ["Sign-in"], "prototype": ["openSignIn"],
                 "items": [{"label": "Continue with email", "state": "remaining"}]}],
            "connections": [
                {"from": "launch", "to": "today", "label": "Opens on Today", "state": "implemented",
                 "evidence": [{"path": "mobile/app.dart", "contains": "goToday:"}]},
                {"from": "today", "to": "sign-in", "label": "From Settings", "state": "planned",
                 "evidence": [{"path": "docs/design.md", "contains": "reached from Settings"}]}],
            "deviceRuns": [], "release": [{"id": "quality", "label": "Quality", "items": [
                {"id": "ci", "label": "Restart test in CI", "state": "open", "scope": "pilot", "basis": "proposed",
                 "waitingOn": "agent-build", "nextAction": "Add the lane."}]}],
            "tooling": ["Recovery"], "prototypeHelpers": ["drawAll"],
        }

    def write(self, path, body):
        dest = self.root / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(body, encoding="utf-8")
        self.known.add(path)

    def build(self, strict=True):
        return build_page_flow(self.root, self.known, self.model, self.raw, strict=strict)

    def screen(self, result, ident):
        return next(s for s in result["screens"] if s["id"] == ident)

    def run_on(self, platform, kind, quote, covers=("today",), revision="a"*40, keys=("date", "ring")):
        extra = {}
        if kind == "phone":
            for item, key in zip(self.raw["screens"][1]["items"], ("date", "ring")):
                item["caseId"] = key
            extra = dict(revision=revision, cases=list(keys), osVersion="17")
            quote = f"2026-12-01 | phone | {platform} | A device | 17 | {revision} | pass | {','.join(keys)}"
            self.write(f"docs/{platform}.md", quote + "\n")
        self.raw["deviceRuns"].append({
            "id": f"{platform}-{kind}", "date": "2026-12-01", "platform": platform, "kind": kind, "device": "A device",
            **extra, "result": "pass", "covers": list(covers), "evidence": [
                {"path": f"docs/{platform}.md" if kind == "phone" else "docs/runs.md", "contains": quote}]})

    def close_item(self, **fields):
        proof = "PASS | quality/ci | " + "a"*40
        self.write("docs/runs.md", proof)
        self.raw["release"][0]["items"][0].update(
            state="closed", basis="recorded", revision="a"*40,
            evidence=[{"path": "docs/runs.md", "contains": proof}], **fields)


class CountingTests(Fixture):
    def test_built_and_tested_are_counted_and_unbuilt_work_stays_in_the_total(self):
        result = self.build()
        self.assertEqual(self.screen(result, "today")["progress"]["built"], {"done": 2, "total": 3, "percent": 67})
        self.assertEqual(result["totals"]["built"], {"done": 3, "total": 6, "percent": 50})
        self.assertEqual(result["totals"]["tested"]["done"], 2)
        self.assertEqual(result["totals"]["verified"]["done"], 0)
        self.assertEqual(result["summary"]["items"], 6)
        self.assertEqual([g["progress"]["built"]["done"] for g in result["groups"]], [1, 2])

    def test_an_original_prompt_being_done_is_not_the_feature(self):
        result = self.build()
        self.assertEqual(result["prompts"][0]["completion"]["percent"], 100)
        self.assertIsNone(result["prompts"][1]["completion"])
        self.assertLess(self.screen(result, "today")["progress"]["built"]["percent"], 100)

    def test_relabelled_virtual_run_does_not_earn_credit(self):
        self.run_on("android", "emulator", "Ran on an emulator.")
        self.raw["deviceRuns"][0]["kind"] = "phone"
        with self.assertRaisesRegex(ValueError, "revision"):
            self.build()

    def test_unrelated_cases_and_revisions_get_no_credit(self):
        self.run_on("android", "phone", "", keys=("date",))
        self.run_on("ios", "phone", "")
        self.assertEqual(self.build()["totals"]["verified"]["done"], 1)
        self.raw["deviceRuns"].pop()
        self.run_on("ios", "phone", "", revision="b"*40)
        self.assertEqual(self.build()["totals"]["verified"]["done"], 0)

    def test_release_fails_closed_on_blocker_or_incomplete_work(self):
        for props in ({"blockedBy": ["sign-in-contract"]}, {"work": ["Recovery"]}):
            with self.subTest(props=props):
                self.raw["release"][0]["items"][0].pop("blockedBy", None)
                self.close_item(**props)
                with self.assertRaisesRegex(ValueError, "cannot close"):
                    self.build(strict=False)

    def test_a_requirement_or_board_row_alone_cannot_prove_completion(self):
        self.raw["release"][0]["items"][0].update(state="closed", basis="recorded",
            revision="a"*40, work=["Core slice"], evidence=[{"path": "docs/design.md"}])
        with self.assertRaisesRegex(ValueError, "quoted result"):
            self.build()

    def test_verified_needs_a_real_android_phone_and_a_real_iphone(self):
        self.run_on("android", "emulator", "Ran on an emulator.")
        self.run_on("android", "phone", "Ran on a Pixel 9")
        self.assertEqual(self.build()["totals"]["verified"]["done"], 0)
        self.run_on("ios", "phone", "Ran on an iPhone 17")
        result = self.build()
        self.assertEqual(result["totals"]["verified"]["done"], 2)
        devices = self.screen(result, "today")["devices"]
        self.assertEqual((devices["android"]["virtual"], devices["ios"]["phone"]), (["android-emulator"], ["ios-phone"]))

    def test_a_screen_with_no_recorded_test_is_built_and_not_tested(self):
        self.assertEqual(self.screen(self.build(), "launch")["progress"]["tested"]["done"], 0)

    def test_a_built_item_that_names_no_test_is_not_tested_whatever_the_screen_lists(self):
        del self.raw["screens"][1]["items"][0]["tests"]
        today = self.screen(self.build(), "today")
        self.assertEqual(today["progress"]["tested"]["done"], 1)
        self.assertEqual([i["tested"] for i in today["items"]], [False, True, False])
        self.assertEqual(today["tests"], ["mobile/page_test.dart"])

    def test_an_item_is_tested_by_a_test_in_its_own_contracts_record(self):
        # The screen links no contract; the item names the one whose record holds its test.
        self.raw["screens"][0]["items"][0].update(requirements=["FNS-001"],
                                                  tests=[{"path": "mobile/page_test.dart", "contains": "shows the date"}])
        launch = self.screen(self.build(), "launch")
        self.assertEqual((launch["progress"]["tested"]["done"], launch["tests"]), (1, ["mobile/page_test.dart"]))

    def test_pilot_includes_planned_features_and_requires_matching_proof(self):
        from build_explorer import release_gaps
        self.close_item()
        flow = self.build()
        gaps = release_gaps(flow, "pilot", "a"*40)
        self.assertTrue(any(g.startswith("sign-in:") for g in gaps))
        self.assertFalse(any(g.startswith("quality/ci:") for g in gaps))
        self.assertTrue(any(g.startswith("quality/ci:") for g in release_gaps(flow, "pilot", "b"*40)))

    def test_release_counts_pilot_and_public_items_apart(self):
        self.raw["release"][0]["items"].append({"id": "store", "label": "Store listing", "state": "open", "scope": "public",
                                                "basis": "proposed", "waitingOn": "maintainer-decision", "nextAction": "Later."})
        totals = self.build()["totals"]
        self.assertEqual((totals["releasePilot"]["total"], totals["releasePublic"]["total"]), (1, 2))


class FaultTests(Fixture):
    """Mistakes in the inventory itself fail in both modes."""

    def assert_fault(self, message, change):
        change(self.raw)
        for strict in (True, False):
            with self.subTest(strict=strict), self.assertRaisesRegex(ValueError, message):
                self.build(strict=strict)

    def test_an_unbuilt_screen_cannot_hold_a_built_item(self):
        self.assert_fault("unbuilt screen cannot have a built item", lambda raw: raw["screens"][2]["items"][0].update(state="built"))

    def test_progress_cannot_be_written_by_hand(self):
        self.assert_fault("computed from items", lambda raw: raw["screens"][1].update(percent=90))

    def test_a_screen_needs_scope_items(self):
        self.assert_fault("at least one scope item", lambda raw: raw["screens"][2].update(items=[]))

    def test_an_implemented_screen_needs_a_built_item_route_and_parts(self):
        self.assert_fault("needs at least one built item", lambda raw: [(i.update(state="remaining"), i.pop("tests", None)) for i in raw["screens"][1]["items"]])

    def test_an_existing_screen_needs_a_route(self):
        self.assert_fault("needs route and part evidence", lambda raw: raw["screens"][1].update(routes=[]))

    def test_a_planned_screen_cannot_claim_a_route(self):
        self.assert_fault("planned screens cannot", lambda raw: raw["screens"][2].update(routes=copy.deepcopy(raw["screens"][1]["routes"])))

    def test_a_route_needs_quoted_literals_that_cover_it(self):
        self.assert_fault("not covered by quoted literals", lambda raw: raw["screens"][1]["routes"][0].update(path="/today/extra"))

    def test_every_screen_must_be_reachable_from_the_one_entry(self):
        self.assert_fault("no path from the entry reaches: sign-in", lambda raw: raw["connections"].pop())

    def test_there_is_exactly_one_entry(self):
        self.assert_fault("exactly one screen must be the entry", lambda raw: raw["screens"][1].update(kind="entry"))

    def test_built_path_cannot_reach_an_unbuilt_screen(self):
        self.assert_fault("implemented connection points to a planned screen", lambda raw: raw["connections"][1].update(state="implemented"))

    def test_a_built_path_needs_a_quote_from_the_code(self):
        self.assert_fault("missing contains", lambda raw: raw["connections"][0].update(evidence=[{"path": "mobile/app.dart"}]))

    def test_a_planned_path_needs_a_record(self):
        self.assert_fault("connection: missing evidence", lambda raw: raw["connections"][1].pop("evidence"))

    def test_an_undecided_path_says_so_and_cites_nothing(self):
        self.assert_fault("connection: missing note", lambda raw: raw["connections"][1].update(state="undecided", evidence=[]))

    def test_duplicate_and_dangling_paths_are_rejected(self):
        self.assert_fault("duplicate or dangling", lambda raw: raw["connections"].append(copy.deepcopy(raw["connections"][0])))

    def test_unknown_references_are_rejected(self):
        cases = {"unknown component": lambda raw: raw["screens"][1].update(components=["missing"]),
                 "unknown blocker": lambda raw: raw["screens"][1].update(blockedBy=["missing"]),
                 "unknown dependency": lambda raw: raw["screens"][1].update(dependsOn=["missing"]),
                 "missing prompt reference": lambda raw: raw["screens"][1].update(prompts=["missing"]),
                 "unknown group": lambda raw: raw["screens"][1].update(group="missing"),
                 "is not one of": lambda raw: raw["screens"][1].update(waitingOn="someone")}
        for message, change in cases.items():
            with self.subTest(message=message):
                saved = copy.deepcopy(self.raw)
                self.assert_fault(message, change)
                self.raw = saved

    def test_counting_matches_is_rejected(self):
        for value in (1, 0, -1, True, "2"):
            with self.subTest(value=value):
                self.raw["connections"][0]["evidence"][0]["occurrence"] = value
                with self.assertRaisesRegex(ValueError, "occurrence is not supported"):
                    self.build(strict=False)

    def test_a_path_that_leaves_the_repository_is_a_fault(self):
        for path in ("../outside.md", "/etc/hostname", "docs/../../outside.md", "docs\\design.md"):
            with self.subTest(path=path):
                self.raw["screens"][1]["evidence"] = [{"path": path}]
                with self.assertRaisesRegex(ValueError, "source outside repository"):
                    self.build(strict=False)

    def test_a_device_run_cannot_cover_an_unbuilt_screen(self):
        self.run_on("android", "phone", "Ran on a Pixel 9", covers=("sign-in",))
        with self.assertRaisesRegex(ValueError, "cannot cover an unbuilt screen"):
            self.build(strict=False)

    def test_a_recorded_release_item_names_its_record(self):
        self.assert_fault("needs evidence or a work-board row", lambda raw: raw["release"][0]["items"][0].update(basis="recorded"))

    def test_a_built_item_with_a_blocker_says_what_is_owed(self):
        self.assert_fault("needs a note", lambda raw: raw["screens"][1]["items"][0].update(blockedBy=["recovery"]))

    def test_an_archived_item_is_not_also_a_screen(self):
        self.assert_fault("archived and listed as a screen", lambda raw: raw.update(archived=[{"id": "today", "label": "Today", "reason": "Later"}]))

    def test_the_old_untested_switch_is_refused(self):
        self.assert_fault("untested is no longer read", lambda raw: raw["screens"][1]["items"][0].update(untested=True))

    def test_only_a_built_item_names_a_test(self):
        self.assert_fault("only a built item names a test", lambda raw: raw["screens"][1]["items"][2].update(
            tests=[{"path": "mobile/page_test.dart", "contains": "shows the date"}]))

    def test_an_item_test_quotes_the_test(self):
        self.assert_fault("missing contains", lambda raw: raw["screens"][1]["items"][0].update(tests=[{"path": "mobile/page_test.dart"}]))

    def test_only_a_decision_blocker_names_a_decision_record(self):
        self.assert_fault("only a decision blocker names a decision record", lambda raw: raw["blockers"][0].update(record=RECORD_PATH))

    def test_missing_fields_are_named(self):
        self.assert_fault("Page flow: today: missing gap", lambda raw: raw["screens"][1].pop("gap"))


class DriftTests(Fixture):
    """Outside strict mode the repository moving under the inventory costs credit, not the build."""

    def drift(self):
        result = self.build(strict=False)
        return result, [item["message"] for item in result["attention"]]

    def test_current_evidence_needs_no_attention(self):
        result, messages = self.drift()
        self.assertEqual((messages, result["summary"]["attention"]), ([], 0))

    def test_a_reworded_quote_is_listed_once_with_where_it_shows(self):
        self.write("mobile/app.dart", "start()\nopen: '/today'\ngoHome: () => go()\n")
        result, messages = self.drift()
        self.assertEqual(messages, ["evidence changed: mobile/app.dart: goToday:"])
        self.assertEqual(result["attention"][0]["where"], ["App start → Today"])
        self.assertTrue(result["connections"][0]["stale"])
        with self.assertRaisesRegex(ValueError, "evidence changed"):
            self.build()

    def test_a_quote_that_became_ambiguous_is_listed_and_an_anchor_fixes_it(self):
        self.write("mobile/app.dart", "start()\nopen: '/today'\nFirst()\ngoToday: a\nSecond()\ngoToday: b\n")
        self.assertEqual(self.drift()[1], ["ambiguous evidence: mobile/app.dart: goToday:"])
        self.raw["connections"][0]["evidence"][0]["after"] = "Second()"
        result, messages = self.drift()
        self.assertEqual((messages, result["connections"][0]["evidence"][0]["line"]), ([], 6))
        self.write("mobile/app.dart", "goToday: z\nstart()\nopen: '/today'\nFirst()\ngoToday: a\nSecond()\ngoToday: b\n")
        self.assertEqual(self.build()["connections"][0]["evidence"][0]["line"], 7)

    def test_a_renamed_file_withdraws_the_built_item_it_showed(self):
        self.known.discard("mobile/app.dart")
        result, messages = self.drift()
        self.assertIn("untracked source 'mobile/app.dart'", messages)
        launch = self.screen(result, "launch")
        self.assertEqual((launch["parts"], launch["progress"]["built"]["done"]), ([], 0))
        self.assertEqual(launch["items"][0]["claimed"], "built")
        self.assertFalse(result["attention"][0]["tracked"])

    def test_a_missing_page_withdraws_every_built_item_that_names_no_file_of_its_own(self):
        self.known.discard("mobile/page.dart")
        result, messages = self.drift()
        today = self.screen(result, "today")
        self.assertEqual(messages, ["untracked source 'mobile/page.dart'"])
        self.assertEqual((today["progress"]["built"]["done"], today["progress"]["tested"]["done"]), (0, 0))
        self.assertTrue(all(i["stale"] and i["claimed"] == "built" for i in today["items"][:2]))
        self.assertEqual(result["totals"]["built"]["done"], 1)

    def test_a_built_item_takes_the_screens_first_part_as_its_file(self):
        today = self.screen(self.build(), "today")
        self.assertEqual((today["items"][0]["source"], today["items"][0]["sourceFromScreen"]), ("mobile/page.dart", True))
        self.raw["screens"][1]["items"][2]["source"] = "mobile/page.dart"
        with self.assertRaisesRegex(ValueError, "only a built item names a source"):
            self.build(strict=False)

    def test_a_test_missing_from_the_contract_record_earns_nothing(self):
        self.raw["screens"][1]["tests"] = ["mobile/other_test.dart"]
        self.raw["screens"][1]["items"][0]["tests"] = [{"path": "mobile/other_test.dart", "contains": "not recorded"}]
        result, messages = self.drift()
        today = self.screen(result, "today")
        self.assertEqual((today["progress"]["tested"]["done"], today["tests"]), (1, ["mobile/page_test.dart"]))
        self.assertEqual(messages, ["today: mobile/other_test.dart is not in a linked contract's verified_tests record"])
        self.assertTrue(today["items"][0]["tests"][0]["stale"])

    def test_a_renamed_test_costs_only_the_item_that_named_it(self):
        self.write("mobile/page_test.dart", "test('shows the day', () {});\ntest('draws the ring', () {});\n")
        result, messages = self.drift()
        today = self.screen(result, "today")
        self.assertEqual(messages, ["evidence changed: mobile/page_test.dart: shows the date"])
        self.assertEqual(([i["tested"] for i in today["items"]], today["progress"]["built"]["done"]), ([False, True, False], 2))
        with self.assertRaisesRegex(ValueError, "evidence changed"):
            self.build()

    def test_a_state_whose_quote_moved_is_marked_and_costs_nothing(self):
        self.raw["screens"][1]["states"] = [{"label": "Loading", "availability": "implemented",
                                             "evidence": [{"path": "mobile/page.dart", "contains": "class Page"}]}]
        self.assertNotIn("stale", self.screen(self.build(), "today")["states"][0])
        self.write("mobile/page.dart", "class TodayPage {}\n")
        result, messages = self.drift()
        today = self.screen(result, "today")
        self.assertEqual((today["states"][0]["stale"], today["progress"]["built"]["done"]), (True, 2))
        self.assertEqual(messages, ["evidence changed: mobile/page.dart: class Page"])

    def test_a_decision_record_that_is_gone_is_listed_and_its_blocker_stays_open(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        result, messages = self.drift()
        self.assertEqual(messages, [f"blocker names a decision record that is not there: {RECORD_PATH}"])
        self.assertTrue(next(b for b in result["blockers"] if b["id"] == "recovery")["open"])

    def test_a_removed_verification_record_withdraws_tested(self):
        self.write("docs/features/today/feature.md", "---\nfeature_id: FNS-001\nstatus: approved\nverified_tests: none\n---\n# Today\n")
        result, _ = self.drift()
        self.assertEqual((result["totals"]["tested"]["done"], result["totals"]["built"]["done"]), (0, 3))

    def test_a_closed_work_row_is_listed_and_costs_no_item(self):
        self.write(WORK, BOARD.format(rows="| Recovery | **Decision needed** | Decide |\n"))
        result, messages = self.drift()
        self.assertEqual(messages, ["work-board item missing: Core slice"])
        self.assertIsNone(result["prompts"][0]["completion"])
        self.assertEqual(result["totals"]["built"]["done"], 3)

    def test_a_stale_device_run_earns_nothing(self):
        self.run_on("android", "phone", "Ran on a Pixel 9")
        self.run_on("ios", "phone", "Ran on an iPhone 17")
        self.write("docs/ios.md", "unavailable")
        result, messages = self.drift()
        self.assertEqual((result["totals"]["verified"]["done"], len(messages)), (0, 1))

    def test_a_closed_release_item_reopens_when_its_proof_goes_stale(self):
        item = self.raw["release"][0]["items"][0]
        self.close_item()
        self.assertEqual(self.build()["totals"]["releasePilot"]["done"], 1)
        self.write("docs/runs.md", "Nothing.\n")
        result, _ = self.drift()
        self.assertEqual((result["totals"]["releasePilot"]["done"], result["release"][0]["items"][0]["claimed"]), (0, "closed"))

    def test_a_closed_release_item_reopens_when_its_work_board_row_is_gone(self):
        self.close_item(work=["Core slice"])
        self.assertEqual(self.build()["totals"]["releasePilot"]["done"], 1)
        self.write(WORK, BOARD.format(rows="| Recovery | **Decision needed** | Decide |\n"))
        result, messages = self.drift()
        item = result["release"][0]["items"][0]
        self.assertEqual((result["totals"]["releasePilot"]["done"], item["state"], item["claimed"]), (0, "open", "closed"))
        self.assertIn("work-board item missing: Core slice", messages)

    def test_an_unknown_contract_is_listed(self):
        self.raw["screens"][1]["requirements"] = ["FNS-099"]
        result, messages = self.drift()
        self.assertEqual(messages[0], "unknown contract: FNS-099")
        self.assertEqual(self.screen(result, "today")["progress"]["tested"]["done"], 0)

    def test_a_proposal_that_landed_is_listed(self):
        self.raw["proposals"] = [{"id": "pr-9", "label": "Sign-in contract", "pr": 9, "contracts": ["FNS-002"]}]
        self.assertIn("proposal has landed: FNS-002", self.drift()[1][0])


class DerivedTests(Fixture):
    """What another record already says is read from that record."""

    def test_approving_a_contract_closes_its_blocker_with_no_edit_here(self):
        result = self.build()
        self.assertEqual(self.screen(result, "sign-in")["openBlockers"], ["sign-in-contract"])
        self.assertEqual(self.screen(result, "sign-in")["contracts"][0]["status"], "proposed")
        self.write("docs/features/sign-in/requirements.md", PROPOSED.replace("status: proposed", "status: approved"))
        result = self.build()
        signin = self.screen(result, "sign-in")
        self.assertEqual(signin["openBlockers"], [])
        # The request to approve is spent: the screen moves to Next up and asks nothing more of him.
        self.assertEqual([w["id"] for w in result["queue"]["waiting"] if "sign-in" in w["id"]], [])
        self.assertEqual((signin["waitingOn"], signin["advanced"], signin["declaredNextAction"]), ("agent-build", True, "Approve the contract."))
        self.assertIn("Sign-in", [e["label"] for e in result["queue"]["next"]])
        self.assertNotIn("Approve", signin["nextAction"])
        self.raw["screens"][2]["then"] = "Ask for the build prompt."
        self.assertEqual(self.screen(self.build(), "sign-in")["nextAction"], "Ask for the build prompt.")

    def test_a_screen_moves_on_while_one_of_its_items_still_waits(self):
        self.raw["screens"][2]["items"].append({"label": "Final terms text", "state": "remaining", "blockedBy": ["recovery"]})
        self.write("docs/features/sign-in/requirements.md", PROPOSED.replace("status: proposed", "status: approved"))
        result = self.build()
        self.assertEqual((self.screen(result, "sign-in")["waitingOn"], self.screen(result, "sign-in")["buildable"]), ("agent-build", 1))
        self.assertIn("Sign-in: Final terms text", {w["id"]: w for w in result["queue"]["waiting"]}["recovery"]["items"])

    def test_a_release_item_moves_on_when_its_blocker_closes(self):
        self.raw["release"][0]["items"].append({"id": "sync", "label": "Sync is built", "state": "blocked", "scope": "pilot", "basis": "proposed",
                                                "waitingOn": "maintainer-approval", "nextAction": "Approve the contract.", "blockedBy": ["sign-in-contract"]})
        self.assertIn("sign-in-contract", [w["id"] for w in self.build()["queue"]["waiting"]])
        self.write("docs/features/sign-in/requirements.md", PROPOSED.replace("status: proposed", "status: approved"))
        result = self.build()
        item = result["release"][0]["items"][1]
        self.assertEqual((item["state"], item["waitingOn"]), ("open", "agent-build"))
        self.assertIn("Sync is built", [e["label"] for e in result["queue"]["next"]])

    def test_a_done_work_row_closes_a_decision_blocker(self):
        self.assertTrue(next(b for b in self.build()["blockers"] if b["id"] == "recovery")["open"])
        self.write(WORK, BOARD.format(rows=ROWS.replace("**Decision needed** | Maintainer: decide what to keep", "**Done** | None")))
        self.assertFalse(next(b for b in self.build()["blockers"] if b["id"] == "recovery")["open"])

    def test_answering_a_decision_record_closes_its_blocker_with_no_edit_here(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        self.write(RECORD_PATH, RECORD.format(status="open"))
        result = self.build()
        blocker = next(b for b in result["blockers"] if b["id"] == "recovery")
        self.assertEqual((blocker["open"], blocker["status"], blocker["recordLine"]), (True, "open", 5))
        self.assertEqual({c["label"]: c for c in result["coverage"]}["Open decision records"]["unmapped"], [])
        # The work-board row no longer decides it: the record does.
        self.write(WORK, BOARD.format(rows=ROWS.replace("**Decision needed** | Maintainer: decide what to keep", "**Done** | None")))
        self.assertTrue(next(b for b in self.build()["blockers"] if b["id"] == "recovery")["open"])
        self.write(RECORD_PATH, RECORD.format(status="decided"))
        result = self.build()
        self.assertFalse(next(b for b in result["blockers"] if b["id"] == "recovery")["open"])
        self.assertNotIn("recovery", [w["id"] for w in result["queue"]["waiting"]])

    def test_an_open_decision_record_nothing_here_waits_on_is_reported(self):
        self.write(RECORD_PATH, RECORD.format(status="open"))
        self.write("docs/decisions/2026-12-01-settled.md", RECORD.format(status="decided"))
        self.write("docs/decisions/README.md", "# Decision records\n")
        report = {c["label"]: c for c in self.build()["coverage"]}["Open decision records"]
        self.assertEqual((report["total"], report["unmapped"]), (1, ["2026-12-01-what-recovery-keeps"]))

    def test_a_contract_in_an_open_pull_request_is_shown_as_proposed(self):
        self.raw["proposals"] = [{"id": "pr-9", "label": "Health contracts", "pr": 9, "contracts": ["FNS-007"]}]
        self.raw["screens"][2]["requirements"] = ["FNS-007"]
        self.raw["connections"][1] = {"from": "today", "to": "sign-in", "label": "Proposed", "state": "planned", "proposal": "pr-9"}
        result = self.build()
        self.assertEqual(self.screen(result, "sign-in")["contracts"][0]["pr"], 9)
        self.assertEqual(result["connections"][1]["pr"], 9)

    def test_next_up_holds_only_work_nothing_blocks(self):
        queue = self.build()["queue"]
        self.assertEqual([(e["kind"], e["label"], e["items"]) for e in queue["next"]],
                         [("screen", "Today", 1), ("release", "Restart test in CI", 1)])
        waiting = {w["id"]: w for w in queue["waiting"]}
        self.assertEqual(waiting["sign-in-contract"]["screens"], ["sign-in"])
        self.assertEqual(waiting["recovery"]["items"], ["App start: Recover"])

    def test_a_free_item_whose_next_step_is_the_maintainers_is_listed_as_waiting(self):
        self.raw["screens"][1]["waitingOn"] = "maintainer-device"
        queue = self.build()["queue"]
        self.assertNotIn("Today", [e["label"] for e in queue["next"]])
        self.assertIn("screen-today", [w["id"] for w in queue["waiting"]])

    def test_coverage_is_reported_and_never_fails(self):
        report = {c["label"]: c for c in self.build()["coverage"]}
        self.assertEqual(report["Prototype views and dialogs"]["unmapped"], ["openExtra"])
        self.assertEqual((report["Parity page rows"]["mapped"], report["Parity page rows"]["total"]), (2, 2))
        self.assertEqual(report["Feature contracts"]["unmapped"], [])
        self.assertEqual(report["Work-board rows"]["unmapped"], [])
        self.write(WORK, BOARD.format(rows=ROWS + "| A new row | **Next** | Start it |\n"))
        self.assertEqual({c["label"]: c for c in self.build()["coverage"]}["Work-board rows"]["unmapped"], ["A new row"])

    def test_journey_depth_and_unmet_dependencies(self):
        result = self.build()
        self.assertEqual([s["depth"] for s in result["screens"]], [0, 1, 2])
        self.raw["screens"][2]["dependsOn"] = ["sign-in"]
        with self.assertRaisesRegex(ValueError, "unknown dependency"):
            self.build()

    def test_inputs_are_not_changed(self):
        original = copy.deepcopy(self.raw)
        self.build()
        self.assertEqual(self.raw, original)


RECIPES = "docs/architecture/explorer/prototype-recipes.json"
PICTURE = "docs/design/reference/s1-today/v254-today-dark.png"
LIGHT = "docs/design/reference/s1-today/v254-today-light.png"
BOXES = "docs/design/reference/s1-today/v254-boxes-dark.png"
GOLDEN = "mobile/test/features/today/goldens/today_dark.png"


class PrototypeTests(Fixture):
    """A recipe points at a screen, a state, a prototype picture and a golden image. Each can go wrong."""

    def setUp(self):
        super().setUp()
        self.raw["prototypeRecipes"] = RECIPES
        self.raw["screens"][1]["states"] = [{"id": "the-day", "label": "The day", "availability": "implemented"},
                                            {"label": "Loading", "availability": "implemented"}]
        for path in (PICTURE, LIGHT, BOXES, GOLDEN):
            self.write(path, "png")
        self.recipes = {
            "schema": 1, "size": {"width": 390, "height": 844},
            "source": {"version": "v254", "commit": "a" * 40, "blob": "b" * 40, "path": "versions/app-v254.html"},
            "recipes": [
                {"id": "today", "screen": "today", "label": "Today as it opens", "tab": "today", "expect": {"page": "today"},
                 "shown": "2026-11-12", "pictures": {"dark": PICTURE, "light": LIGHT}, "golden": {"dark": GOLDEN}},
                {"id": "today-boxes", "screen": "today", "state": "the-day", "label": "The boxes", "tab": "today",
                 "scroll": "#tasks", "expect": {"see": "#tasks"}, "shown": "2026-11-12", "pictures": {"dark": BOXES}}],
            "without": [{"screen": "sign-in", "why": "from-contract", "reason": "It comes from the sign-in contract."}],
        }
        self.save()

    def save(self):
        self.write(RECIPES, json.dumps(self.recipes))

    def assert_fault(self, message, change):
        change(self.recipes)
        self.save()
        for strict in (True, False):
            with self.subTest(strict=strict), self.assertRaisesRegex(ValueError, message):
                self.build(strict=strict)

    def drift(self):
        result = self.build(strict=False)
        return result, [item["message"] for item in result["attention"]]

    def test_a_recipe_gives_its_screen_a_picture_a_golden_image_and_an_address(self):
        result = self.build()
        today = self.screen(result, "today")
        self.assertEqual([(v["id"], v["address"], v["pictures"], v["golden"]) for v in today["prototypeViews"]], [
            ("today", "#screen=today", {"dark": PICTURE, "light": LIGHT}, {"dark": GOLDEN}),
            ("today-boxes", "#screen=today&state=the-day", {"dark": BOXES}, {})])
        self.assertEqual([s.get("prototypeView") for s in today["states"]], ["today-boxes", None])
        self.assertEqual(result["prototypeSource"]["commit"], "a" * 40)
        self.assertEqual(result["assets"], sorted([PICTURE, LIGHT, BOXES, GOLDEN]))
        self.assertEqual(result["attention"], [])

    def test_coverage_counts_pictures_and_lists_the_screens_without_one_by_reason(self):
        cover = self.build()["prototypeCoverage"]
        self.assertEqual((cover["pictured"], cover["total"]), (1, 3))
        self.assertEqual(cover["without"], [{"id": "sign-in", "label": "Sign-in", "why": "from-contract",
                                             "whyLabel": "Comes from a contract", "reason": "It comes from the sign-in contract."}])
        # No recipe and no reason is reported, never failed.
        self.assertEqual(cover["unexplained"], [{"id": "launch", "label": "App start"}])
        self.assertIsNone(self.screen(self.build(), "launch")["prototypeWithout"])

    def test_an_inventory_that_names_no_recipe_file_has_no_pictures_and_builds(self):
        del self.raw["prototypeRecipes"]
        result = self.build()
        self.assertEqual((result["prototypeSource"], result["assets"], result["prototypeCoverage"]["pictured"]), (None, [], 0))
        self.assertEqual(self.screen(result, "today")["prototypeViews"], [])

    def test_a_recipe_for_an_unknown_screen_is_a_fault(self):
        self.assert_fault("prototype recipe today: unknown screen todya", lambda r: r["recipes"][0].update(screen="todya"))

    def test_a_recipe_for_an_unknown_state_is_a_fault(self):
        self.assert_fault("prototype recipe today-boxes: unknown state the-night on today",
                          lambda r: r["recipes"][1].update(state="the-night"))

    def test_a_reason_for_an_unknown_screen_is_a_fault(self):
        self.assert_fault("a reason is given for an unknown screen: sign-up", lambda r: r["without"][0].update(screen="sign-up"))

    def test_a_malformed_recipe_file_is_a_fault(self):
        self.assert_fault("Prototype recipes: source: commit", lambda r: r["source"].update(commit="origin/app/v241-bold"))

    def test_a_picture_outside_the_picture_folders_is_a_fault(self):
        self.assert_fault("pictures must be a PNG file", lambda r: r["recipes"][0]["pictures"].update(dark="mobile/app.dart"))
        self.assert_fault("golden must be a PNG file", lambda r: r["recipes"][0].update(
            pictures={"dark": PICTURE}, golden={"dark": "../outside/goldens/today_dark.png"}))

    def test_a_recipe_file_that_is_not_tracked_is_a_fault(self):
        self.known.discard(RECIPES)
        for strict in (True, False):
            with self.assertRaisesRegex(ValueError, "untracked source"):
                self.build(strict=strict)

    def test_a_state_id_is_unique_on_its_screen(self):
        self.raw["screens"][1]["states"][1]["id"] = "the-day"
        for strict in (True, False):
            with self.assertRaisesRegex(ValueError, "invalid or duplicate state id: the-day"):
                self.build(strict=strict)

    def test_a_missing_prototype_picture_is_listed_and_fails_nothing(self):
        (self.root / PICTURE).unlink()
        (self.root / LIGHT).unlink()
        result, messages = self.drift()
        self.assertEqual(messages, [f"prototype picture is missing: {PICTURE}", f"prototype picture is missing: {LIGHT}"])
        self.assertEqual(result["attention"][0]["where"], ["Today: prototype picture"])
        view = self.screen(result, "today")["prototypeViews"][0]
        self.assertEqual((view["pictures"], view["golden"], view["stale"]), ({}, {"dark": GOLDEN}, True))
        # The other recipe still shows the screen, so it still counts.
        self.assertEqual(result["prototypeCoverage"]["pictured"], 1)
        self.assertNotIn(PICTURE, result["assets"])
        with self.assertRaisesRegex(ValueError, "prototype picture is missing"):
            self.build()

    def test_a_renamed_picture_that_git_no_longer_tracks_is_listed(self):
        self.known.discard(BOXES)
        result, messages = self.drift()
        self.assertEqual(messages, [f"prototype picture is missing: {BOXES}"])
        self.assertNotIn(BOXES, result["assets"])

    def test_a_missing_golden_image_is_listed_and_the_prototype_picture_stays(self):
        (self.root / GOLDEN).unlink()
        result, messages = self.drift()
        self.assertEqual(messages, [f"golden image is missing: {GOLDEN}"])
        self.assertEqual(result["attention"][0]["where"], ["Today: golden image"])
        view = self.screen(result, "today")["prototypeViews"][0]
        self.assertEqual((view["pictures"]["dark"], view["golden"]), (PICTURE, {}))
        self.assertEqual(self.screen(result, "today")["attention"], 1)

    def test_a_light_picture_that_outlives_its_dark_one_is_still_the_screens_picture(self):
        (self.root / PICTURE).unlink()
        (self.root / BOXES).unlink()
        result, messages = self.drift()
        self.assertEqual(messages, [f"prototype picture is missing: {PICTURE}", f"prototype picture is missing: {BOXES}"])
        view = self.screen(result, "today")["prototypeViews"][0]
        # The page shows the light picture first when there is no dark one (page-flow.js, face()).
        self.assertEqual((view["pictures"], view["stale"]), ({"light": LIGHT}, True))
        self.assertEqual(result["prototypeCoverage"]["pictured"], 1)
        self.assertIn(LIGHT, result["assets"])

    def test_a_picture_that_is_a_symbolic_link_is_listed_and_not_shown(self):
        (self.root / BOXES).unlink()
        try:
            (self.root / BOXES).symlink_to(self.root / PICTURE)
        except OSError:
            self.skipTest("this machine does not let the test make symbolic links")
        result, messages = self.drift()
        self.assertEqual(messages, [f"prototype picture is missing: {BOXES}"])
        self.assertNotIn(BOXES, result["assets"])

    def test_a_picture_under_a_linked_folder_is_listed_and_not_shown(self):
        # The file is real and its own name is no link, but the way to it is. Copying would follow that.
        linked = "docs/design/reference/linked/v254-boxes-dark.png"
        self.write("elsewhere/v254-boxes-dark.png", "png")
        try:
            (self.root / "docs/design/reference/linked").symlink_to(self.root / "elsewhere", target_is_directory=True)
        except OSError:
            self.skipTest("this machine does not let the test make symbolic links")
        self.known.add(linked)
        self.recipes["recipes"][1]["pictures"]["dark"] = linked
        self.save()
        result, messages = self.drift()
        self.assertEqual(messages, [f"prototype picture is missing: {linked}"])
        self.assertNotIn(linked, result["assets"])
        self.assertEqual(self.screen(result, "today")["prototypeViews"][1]["pictures"], {})

    def test_a_picture_path_that_leaves_the_repository_is_a_fault(self):
        self.assert_fault("Prototype recipes|source outside repository",
                          lambda d: d["recipes"][1]["pictures"].update(dark="docs/design/reference/../../../x.png"))

    def test_a_screen_whose_every_picture_is_missing_is_not_counted_as_pictured(self):
        for path in (PICTURE, LIGHT, BOXES):
            (self.root / path).unlink()
        result, _ = self.drift()
        self.assertEqual(result["prototypeCoverage"]["pictured"], 0)
        self.assertEqual([entry["id"] for entry in result["prototypeCoverage"]["unexplained"]], ["launch", "today"])


FULL_RECORD = ("---\nkind: decision\ndecision_id: 2026-12-01-what-recovery-keeps\ntitle: What does recovery keep?\n"
               "status: {status}\ndecided_on:{decided}\n{extra}---\n## Question\n\n- **A.** Everything. Claude's pick.\n"
               "- **B.** Nothing.\n\n## Answer\n\n{answer}\n")


class DecideTests(Fixture):
    """Open questions, decided answers and the files a decision still has to reach."""

    def record(self, status="open", decided="", extra="", answer="Not answered yet."):
        self.write(RECORD_PATH, FULL_RECORD.format(status=status, decided=decided, extra=extra, answer=answer))

    def question(self, result, ident):
        return next(q for q in result["questions"] if q["id"] == ident)

    def test_a_decision_item_without_a_record_is_a_question_in_the_atlas_wording(self):
        result = self.build()
        question = self.question(result, "atlas-recovery")
        self.assertEqual((question["title"], question["detail"], question["options"]), ("What recovery keeps", "Decide.", []))
        self.assertEqual([i["label"] for i in question["holds"]["items"]], ["Recover"])
        self.assertEqual(result["summary"]["questions"], 1)
        # A contract waiting for approval is not a question for the team.
        self.assertEqual([q["id"] for q in result["questions"]], ["atlas-recovery"])

    def test_an_open_record_is_a_question_with_its_options(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        self.record()
        question = self.question(self.build(), "2026-12-01-what-recovery-keeps")
        self.assertEqual([(o["key"], o["recommended"]) for o in question["options"]], [("A", True), ("B", False)])
        self.assertEqual(question["blockers"], ["recovery"])

    def test_a_record_written_for_an_item_ties_itself_to_it(self):
        self.record(extra="atlas_item: recovery\n")
        result = self.build()
        self.assertEqual([q["id"] for q in result["questions"]], ["2026-12-01-what-recovery-keeps"])
        self.assertEqual(result["questions"][0]["aliases"], ["atlas-recovery"])
        self.assertEqual({c["label"]: c for c in result["coverage"]}["Open decision records"]["unmapped"], [])
        self.record("decided", " 2026-12-03", "atlas_item: recovery\noption: A\n", "Everything.")
        result = self.build()
        blocker = next(b for b in result["blockers"] if b["id"] == "recovery")
        self.assertFalse(blocker["open"])
        self.assertEqual((blocker["decision"]["option"], blocker["decision"]["answer"]), ("A", "Everything."))
        self.assertEqual(result["questions"], [])

    def test_a_quoted_item_name_ties_the_record_the_same_way(self):
        for written in ('"recovery"', "'recovery'", "  recovery  "):
            with self.subTest(written=written):
                self.record(extra=f"atlas_item: {written}\n")
                result = self.build()
                self.assertEqual([q["id"] for q in result["questions"]], ["2026-12-01-what-recovery-keeps"])
                self.assertEqual(result["questions"][0]["aliases"], ["atlas-recovery"])

    def test_two_records_may_not_claim_one_item(self):
        self.record(extra="atlas_item: recovery\n")
        second = RECORD_PATH.replace("what-recovery-keeps", "what-recovery-keeps-again")
        text = (self.root / RECORD_PATH).read_text(encoding="utf-8").replace("what-recovery-keeps", "what-recovery-keeps-again")
        (self.root / second).write_text(text, encoding="utf-8")
        self.known.add(second)
        for strict in (True, False):
            with self.assertRaisesRegex(ValueError, "atlas_item: recovery is already claimed by ") as caught:
                self.build(strict=strict)
            # The fault names both records, so either can be corrected.
            self.assertIn(RECORD_PATH, str(caught.exception))
            self.assertIn(second, str(caught.exception))
        # A superseded record keeps its field and holds nothing, once the live record says it supersedes it.
        (self.root / second).write_text(text.replace("status: open", "status: superseded").replace("decided_on:", "decided_on: 2026-12-03"),
                                        encoding="utf-8")
        for strict in (True, False):
            with self.assertRaisesRegex(ValueError, "what-recovery-keeps-again.md, which is superseded; .* must name it in its supersedes field"):
                self.build(strict=strict)
        self.record(extra="atlas_item: recovery\nsupersedes: 2026-12-01-what-recovery-keeps-again\n")
        self.assertEqual([q["id"] for q in self.build()["questions"]], ["2026-12-01-what-recovery-keeps"])

    def test_an_item_the_inventory_ties_to_a_record_cannot_be_claimed_by_another(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        # The record the inventory names may name the item too: that is one claim, not two.
        self.record(extra="atlas_item: recovery\n")
        result = self.build()
        self.assertEqual([q["id"] for q in result["questions"]], ["2026-12-01-what-recovery-keeps"])
        self.assertEqual(result["questions"][0]["aliases"], [])
        second = RECORD_PATH.replace("what-recovery-keeps", "what-recovery-keeps-again")
        text = (self.root / RECORD_PATH).read_text(encoding="utf-8").replace("what-recovery-keeps", "what-recovery-keeps-again")
        (self.root / second).write_text(text, encoding="utf-8")
        self.known.add(second)
        for strict in (True, False):
            with self.assertRaisesRegex(ValueError, "what-recovery-keeps-again.md: atlas_item: recovery is already claimed by "
                                                    + RECORD_PATH.replace(".", "[.]")):
                self.build(strict=strict)

    def test_a_record_that_replaces_the_one_the_inventory_names_takes_the_item(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        self.record("superseded", " 2026-12-02", "", "Everything.")
        second = RECORD_PATH.replace("what-recovery-keeps", "what-recovery-keeps-again")
        text = FULL_RECORD.format(status="decided", decided=" 2026-12-03", extra="atlas_item: recovery\noption: A\n", answer="Only the last week.")
        text = text.replace("decision_id: 2026-12-01-what-recovery-keeps", "decision_id: 2026-12-01-what-recovery-keeps-again")
        # A record that only names the same item is not the one that replaced it: the build says so.
        (self.root / second).write_text(text, encoding="utf-8")
        self.known.add(second)
        with self.assertRaisesRegex(ValueError, "atlas_item: recovery is already claimed by " + RECORD_PATH):
            self.build()
        # The record that says it supersedes the old one takes the item, directly or through another record.
        between = RECORD_PATH.replace("what-recovery-keeps", "what-recovery-keeps-between")
        for supersedes, extra_record in (("2026-12-01-what-recovery-keeps", None), ("2026-12-01-what-recovery-keeps-between", between)):
            (self.root / second).write_text(text.replace("atlas_item: recovery\n", f"atlas_item: recovery\nsupersedes: {supersedes}\n"), encoding="utf-8")
            if extra_record:
                middle = FULL_RECORD.format(status="superseded", decided=" 2026-12-02", extra="supersedes: 2026-12-01-what-recovery-keeps\n", answer="Half.")
                (self.root / extra_record).write_text(middle.replace("decision_id: 2026-12-01-what-recovery-keeps", "decision_id: 2026-12-01-what-recovery-keeps-between"), encoding="utf-8")
                self.known.add(extra_record)
            result = self.build()
            blocker = next(b for b in result["blockers"] if b["id"] == "recovery")
            self.assertEqual((blocker["record"], blocker["open"], blocker["decision"]["answer"]), (second, False, "Only the last week."))

    def test_an_item_name_that_matches_nothing_is_ignored(self):
        self.record(extra="atlas_item: no-such-item\n")
        result = self.build()
        self.assertEqual(sorted(q["id"] for q in result["questions"]), ["2026-12-01-what-recovery-keeps", "atlas-recovery"])

    def test_a_decided_record_that_names_no_file_is_listed_and_never_fails(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        self.record("decided", " 2026-12-03", "", "Everything.")
        for strict in (True, False):
            result = self.build(strict=strict)
            self.assertEqual(list(result["needsUpdate"]), [WORK])
            self.assertEqual(result["needsUpdate"][WORK][0]["id"], "2026-12-01-what-recovery-keeps")
            self.assertEqual(result["summary"]["needsUpdate"], 1)
            self.assertEqual([e["label"] for e in result["decided"][0]["needsUpdate"]], ["Work board: Recovery"])
        self.record("decided", " 2026-12-03", f"updated: {WORK}\n", "Everything.")
        result = self.build()
        self.assertEqual((result["needsUpdate"], result["decided"][0]["needsUpdate"]), ({}, []))

    def test_a_record_that_names_a_file_or_id_that_is_not_there_fails_in_both_modes(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        for name in ("docs/features/gone/requirements.md", "FNS-999", "P99", "../outside.md"):
            self.record("decided", " 2026-12-03", f"updated: {name}\n", "Everything.")
            for strict in (True, False):
                with self.subTest(name=name, strict=strict):
                    with self.assertRaisesRegex(ValueError, "updated"):
                        self.build(strict=strict)

    def test_each_kind_of_reference_is_accepted(self):
        self.raw["blockers"][1]["record"] = RECORD_PATH
        for name in ("FNS-001", "FNS-002", "p1", "P1", WORK, "docs/features/today/feature.md"):
            with self.subTest(name=name):
                self.record("decided", " 2026-12-03", f"updated: {name}\n", "Everything.")
                self.build()

    def test_a_practice_record_is_never_counted(self):
        self.record(extra="practice: yes\n")
        result = self.build()
        self.assertEqual(result["summary"]["questions"], 1)
        self.assertTrue(result["questions"][-1]["practice"])
        report = {c["label"]: c for c in result["coverage"]}["Open decision records"]
        self.assertEqual((report["total"], report["unmapped"]), (0, []))


if __name__ == "__main__":
    unittest.main()
