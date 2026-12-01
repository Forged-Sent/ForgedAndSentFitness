"""Progress must be evidence-backed and missing scope must stay in the denominator."""
import copy
import tempfile
import unittest
from pathlib import Path

from page_flow import CHECK_IDS, build_page_flow


class PageFlowTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.contents = {
            "docs/knowledge/WORK.md": "# Work\n## Now\n| Step | State | Next action |\n|---|---|---|\n| Core slice | **Done** | Device acceptance |\n",
            "docs/scope.md": "# Scope\nCore slice verified. Full scope remains.\n",
            "docs/prompt.md": "# Original prompt\n",
            "mobile/page.dart": "class Page {}\npath: '/today'\n",
            "mobile/page_test.dart": "// Screen regression test\n",
            "docs/verification.md": "---\nverified_tests: mobile/page_test.dart\n---\n# Verification\n",
        }
        for path, body in self.contents.items():
            dest = self.root / path
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_text(body, encoding="utf-8")
        self.known = set(self.contents)
        self.ref = [{"path": "docs/scope.md", "contains": "Core slice verified."}]
        self.test_ref = [{"path": "mobile/page_test.dart"},
                         {"path": "docs/verification.md", "contains": "mobile/page_test.dart"}]
        self.model = {"systems": [{"id": "ui"}]}
        self.raw = {
            "schema": 1,
            "methodology": "Six evidence-backed delivery checks.",
            "groups": [{"id": "today", "label": "Today"}],
            "criteria": [{"id": key, "label": key, "status": "unverified", "note": "Unverified", "evidence": self.ref} for key in CHECK_IDS],
            "prompts": [{"id": "p05", "label": "Original task", "note": "Slice only", "kind": "original", "path": "docs/prompt.md", "workItem": "Core slice"}],
            "releaseGates": [{"id": "release", "label": "Release", "owner": "Maintainer", "nextAction": "Verify release", "status": "blocked", "evidence": self.ref}],
            "screens": [{"id": "today", "label": "Today", "group": "today", "availability": "implemented", "outcome": "See daily progress", "nextAction": "Verify devices", "remaining": ["Full feature"], "owner": "Engineering",
                         "components": ["ui"], "sources": ["mobile/page.dart"], "evidence": self.ref,
                         "routes": [{"path": "/today", "evidence": [{"path": "mobile/page.dart", "contains": "path: '/today'"}]}],
                         "checks": [{"id": key, "status": "complete", "evidence": self.test_ref if key == "tests" else self.ref} for key in ("screen", "behavior", "tests")],
                         "prompts": ["p05"], "workItems": ["Core slice"]}],
            "connections": [],
        }

    def build(self, strict=True):
        return build_page_flow(self.root, self.known, self.model, self.raw, strict=strict)

    def test_original_task_done_is_not_finished_feature(self):
        result = self.build()
        self.assertEqual(result["prompts"][0]["completion"]["percent"], 100)
        self.assertEqual(result["screens"][0]["completion"], {"done": 3, "total": 6, "percent": 50})
        self.assertEqual(result["summary"]["releaseClosed"], 0)

    def test_omitting_evidence_does_not_shrink_the_denominator(self):
        self.raw["screens"][0]["checks"] = []
        self.assertEqual(self.build()["screens"][0]["completion"], {"done": 0, "total": 6, "percent": 0})

    def test_finished_scope_can_have_no_remaining_items(self):
        self.raw["screens"][0]["remaining"] = []
        self.raw["screens"][0]["checks"] = [{"id": key, "status": "complete", "evidence": self.test_ref if key == "tests" else self.ref} for key in CHECK_IDS]
        self.raw["releaseGates"][0]["status"] = "complete"
        self.assertEqual(self.build()["screens"][0]["completion"], {"done": 6, "total": 6, "percent": 100})

    def test_ambiguous_evidence_requires_an_anchor(self):
        (self.root / "mobile/page.dart").write_text("First()\npath: '/today'\nSecond()\npath: '/today'\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "ambiguous evidence"):
            self.build()
        ref = self.raw["screens"][0]["routes"][0]["evidence"][0]
        ref["after"] = "Second()"
        self.assertEqual(self.build()["screens"][0]["routes"][0]["evidence"][0]["line"], 4)
        ref["after"] = "Third()"
        with self.assertRaisesRegex(ValueError, "evidence changed: mobile/page.dart: anchor Third"):
            self.build()

    def test_anchored_evidence_does_not_move_when_a_match_is_added_above(self):
        ref = self.raw["screens"][0]["routes"][0]["evidence"][0]
        ref["after"] = "Second()"
        (self.root / "mobile/page.dart").write_text("path: '/today'\nFirst()\npath: '/today'\nSecond()\npath: '/today'\n", encoding="utf-8")
        self.assertEqual(self.build()["screens"][0]["routes"][0]["evidence"][0]["line"], 5)

    def test_counting_matches_is_rejected(self):
        for value in (1, 0, -1, True, "2"):
            with self.subTest(value=value):
                self.raw["screens"][0]["routes"][0]["evidence"][0]["occurrence"] = value
                with self.assertRaisesRegex(ValueError, "occurrence is not supported"):
                    self.build()
                with self.assertRaisesRegex(ValueError, "occurrence is not supported"):
                    self.build(strict=False)

    def test_anchor_needs_a_quote(self):
        self.raw["screens"][0]["evidence"] = [{"path": "docs/scope.md", "after": "# Scope"}]
        with self.assertRaisesRegex(ValueError, "after requires a contains quote"):
            self.build(strict=False)

    def test_duplicate_navigation_pair_cannot_hide_behind_another_label(self):
        other = copy.deepcopy(self.raw["screens"][0])
        other["id"] = "other"
        self.raw["screens"].append(other)
        self.raw["connections"] = [{"from": "today", "to": "other", "label": label, "state": "implemented", "evidence": self.ref} for label in ("Open", "Go")]
        with self.assertRaisesRegex(ValueError, "duplicate or dangling"):
            self.build()

    def test_test_files_alone_do_not_prove_a_verified_run(self):
        check = next(c for c in self.raw["screens"][0]["checks"] if c["id"] == "tests")
        check["evidence"] = [{"path": "mobile/page.dart"}, {"path": "docs/scope.md"}]
        with self.assertRaisesRegex(ValueError, "quoted verification record"):
            self.build()
        check["status"] = "unverified"
        self.assertEqual(self.build()["screens"][0]["completion"]["done"], 2)

    def test_test_mentions_and_plans_do_not_count_as_verification(self):
        path = self.root / "docs/verification.md"
        for body in ("# Scope\nPlan to run mobile/page_test.dart\n",
                     "---\ntest_plan: mobile/page_test.dart\n---\n",
                     "# Scope\nverified_tests: mobile/page_test.dart\n",
                     "---\nverified_tests: mobile/page_test.dart.old\n---\n"):
            with self.subTest(body=body):
                path.write_text(body, encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "quoted verification record"):
                    self.build()

    def test_completed_scope_cannot_hide_remaining_work(self):
        self.raw["screens"][0]["checks"].append({"id": "scope", "status": "complete", "evidence": self.ref})
        with self.assertRaisesRegex(ValueError, "completed scope cannot have remaining work"):
            self.build()

    def test_duplicate_and_unknown_checks_cannot_inflate_progress(self):
        original = copy.deepcopy(self.raw)
        for key, message in (("screen", "duplicate today check id"), ("bogus", "unknown delivery check")):
            with self.subTest(key=key):
                self.raw = copy.deepcopy(original)
                self.raw["screens"][0]["checks"].append({"id": key, "status": "complete", "evidence": self.ref})
                with self.assertRaisesRegex(ValueError, message):
                    self.build()

    def test_partial_or_unverified_results_earn_no_credit(self):
        self.raw["screens"][0]["checks"][0]["status"] = "unverified"
        self.assertEqual(self.build()["screens"][0]["completion"]["done"], 2)
        self.raw["screens"][0]["checks"][0]["status"] = "partial"
        with self.assertRaisesRegex(ValueError, "invalid check state"):
            self.build()

    def test_manual_percent_and_missing_criterion_are_rejected(self):
        self.raw["screens"][0]["percent"] = 100
        with self.assertRaisesRegex(ValueError, "computed"):
            self.build()
        del self.raw["screens"][0]["percent"]
        self.raw["criteria"].pop()
        with self.assertRaisesRegex(ValueError, "six delivery criteria"):
            self.build()

    def test_release_credit_requires_shared_gates(self):
        self.raw["screens"][0]["checks"].append({"id": "release", "status": "complete", "evidence": self.ref})
        with self.assertRaisesRegex(ValueError, "shared release gates"):
            self.build()

    def test_release_credit_requires_every_shared_gate(self):
        self.raw["releaseGates"][0]["status"] = "complete"
        other = copy.deepcopy(self.raw["releaseGates"][0])
        other.update(id="other", status="blocked")
        self.raw["releaseGates"].append(other)
        self.raw["screens"][0]["checks"].append({"id": "release", "status": "complete", "evidence": self.ref})
        with self.assertRaisesRegex(ValueError, "shared release gates"):
            self.build()

    def test_placeholder_is_not_working_feature(self):
        self.raw["screens"][0]["availability"] = "placeholder"
        with self.assertRaisesRegex(ValueError, "cannot receive delivery credit"):
            self.build()

    def test_missing_and_stale_route_evidence_fail_closed(self):
        (self.root / "mobile/page.dart").write_text("class Page {}", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "evidence changed"):
            self.build()
        self.known.remove("mobile/page.dart")
        with self.assertRaisesRegex(ValueError, "untracked source"):
            self.build()

    def test_route_needs_quoted_path_literals(self):
        route = self.raw["screens"][0]["routes"][0]
        route["evidence"] = [{"path": "mobile/page.dart"}]
        with self.assertRaisesRegex(ValueError, "missing contains"):
            self.build()
        route["evidence"][0]["contains"] = "class Page {}"
        with self.assertRaisesRegex(ValueError, "route path is not covered"):
            self.build()
        route["evidence"][0]["contains"] = "path: '/today'"
        route["path"] = "/unrelated"
        with self.assertRaisesRegex(ValueError, "route path is not covered"):
            self.build()

    def test_nested_route_needs_parent_and_child_literals(self):
        (self.root / "mobile/page.dart").write_text("path: '/today'\npath: 'entry/:id'\n", encoding="utf-8")
        route = self.raw["screens"][0]["routes"][0]
        route["path"] = "/today/entry/:id"
        route["evidence"] = [{"path": "mobile/page.dart", "contains": "path: 'entry/:id'"}]
        with self.assertRaisesRegex(ValueError, "route path is not covered"):
            self.build()
        route["evidence"].append({"path": "mobile/page.dart", "contains": "path: '/today'"})
        self.assertEqual(self.build()["screens"][0]["routes"][0]["path"], "/today/entry/:id")

    def test_planned_screen_cannot_claim_existing_route(self):
        self.raw["screens"][0].update(availability="planned", checks=[])
        with self.assertRaisesRegex(ValueError, "planned screens cannot"):
            self.build()

    def test_dangling_component_screen_and_prompt_rejected(self):
        original = copy.deepcopy(self.raw)
        self.raw["screens"][0]["components"] = ["absent"]
        with self.assertRaisesRegex(ValueError, "unknown component"):
            self.build()
        self.raw = copy.deepcopy(original)
        self.raw["screens"][0]["prompts"] = ["absent"]
        with self.assertRaisesRegex(ValueError, "prompt reference"):
            self.build()
        self.raw = original
        self.raw["connections"] = [{"from": "today", "to": "absent", "label": "Open", "state": "implemented", "evidence": self.ref}]
        with self.assertRaisesRegex(ValueError, "dangling"):
            self.build()

    def test_work_state_is_read_from_the_board(self):
        path = self.root / "docs/knowledge/WORK.md"
        path.write_text(self.contents["docs/knowledge/WORK.md"].replace("**Done**", "**Waiting**"), encoding="utf-8")
        self.assertEqual(self.build()["prompts"][0]["completion"]["percent"], 0)
        self.raw["screens"][0]["workItems"] = ["Unknown task"]
        with self.assertRaisesRegex(ValueError, "work-board item missing"):
            self.build()

    def test_duplicate_work_titles_fail_before_lookup(self):
        path = self.root / "docs/knowledge/WORK.md"
        path.write_text(self.contents["docs/knowledge/WORK.md"] + "| Core slice | **Waiting** | Maintainer: approve |\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Page flow: work board:.*each work item needs one row"):
            self.build()

    def test_missing_keys_have_contextual_errors(self):
        original = copy.deepcopy(self.raw)
        cases = (([], "screens", "inventory"), (["prompts", 0], "kind", "p05"),
                 (["releaseGates", 0], "status", "release"), (["screens", 0], "checks", "today"),
                 (["screens", 0], "routes", "today"), (["criteria", 0], "status", "screen"))
        for path, key, label in cases:
            with self.subTest(key=key, path=path):
                self.raw = copy.deepcopy(original)
                target = self.raw
                for part in path:
                    target = target[part]
                del target[key]
                with self.assertRaisesRegex(ValueError, f"Page flow: {label}: missing {key}"):
                    self.build()
        self.raw = original
        self.raw["connections"] = [{"to": "today", "state": "planned", "label": "Open", "evidence": self.ref}]
        with self.assertRaisesRegex(ValueError, "Page flow: connection: missing from"):
            self.build()

    def test_malformed_types_and_empty_quotes_have_contextual_errors(self):
        original = copy.deepcopy(self.raw)
        for key, value in (("routes", None), ("checks", {}), ("components", [{}]), ("outcome", "")):
            with self.subTest(key=key):
                self.raw = copy.deepcopy(original)
                self.raw["screens"][0][key] = value
                with self.assertRaisesRegex(ValueError, f"Page flow: today: {key}"):
                    self.build()
        self.raw = original
        self.raw["screens"][0]["routes"][0]["evidence"][0]["contains"] = ""
        with self.assertRaisesRegex(ValueError, "contains must be a nonempty string"):
            self.build()

    def test_inputs_unchanged_and_evidence_has_source_line(self):
        original = copy.deepcopy(self.raw)
        result = self.build()
        self.assertEqual(self.raw, original)
        self.assertEqual(result["screens"][0]["evidence"][0]["line"], 2)


class PageFlowDriftTests(unittest.TestCase):
    """Outside strict mode the repository moving under the model costs credit, not the build."""

    setUp = PageFlowTests.setUp
    build = PageFlowTests.build

    def drift(self):
        result = self.build(strict=False)
        return result, result["screens"][0], [item["message"] for item in result["attention"]]

    def write(self, path, body):
        (self.root / path).write_text(body, encoding="utf-8")

    def test_current_evidence_needs_no_attention(self):
        result, screen, messages = self.drift()
        self.assertEqual((messages, result["summary"]["attention"], screen["attention"]), ([], 0, 0))
        self.assertEqual(screen["completion"], self.build()["screens"][0]["completion"])

    def test_reworded_evidence_withdraws_credit_and_is_listed(self):
        self.write("docs/scope.md", "# Scope\nCore slice checked. Full scope remains.\n")
        result, screen, messages = self.drift()
        self.assertEqual(messages, ["evidence changed: docs/scope.md: Core slice verified."])
        self.assertEqual(screen["completion"], {"done": 1, "total": 6, "percent": 17})
        check = next(c for c in screen["checks"] if c["id"] == "screen")
        self.assertEqual((check["status"], check["claimed"], check["stale"]), ("unverified", "complete", True))
        self.assertTrue(check["note"].startswith("Its evidence went stale"))
        self.assertIn("stale", check["evidence"][0])
        self.assertGreater(screen["attention"], 0)
        self.assertIn("Today: screen", result["attention"][0]["where"])
        self.assertEqual(result["summary"]["attention"], 1)

    def test_one_problem_is_listed_once_with_every_place_it_shows(self):
        self.write("docs/scope.md", "# Scope\n")
        result = self.build(strict=False)
        self.assertEqual(len(result["attention"]), 1)
        self.assertGreater(len(result["attention"][0]["where"]), 3)

    def test_a_quote_that_became_ambiguous_withdraws_credit(self):
        self.write("docs/scope.md", "# Scope\nCore slice verified.\nCore slice verified.\n")
        _, screen, messages = self.drift()
        self.assertEqual(messages, ["ambiguous evidence: docs/scope.md: Core slice verified."])
        self.assertEqual(screen["completion"]["done"], 1)

    def test_a_renamed_file_is_listed_and_dropped_from_sources(self):
        self.known.discard("mobile/page.dart")
        result, screen, messages = self.drift()
        self.assertEqual(messages, ["untracked source 'mobile/page.dart'"])
        self.assertEqual(screen["sources"], [])
        route = screen["routes"][0]
        self.assertTrue(route["stale"] and route["evidence"][0]["missing"])
        self.assertFalse(result["attention"][0]["tracked"])
        self.assertEqual(screen["completion"]["done"], 3)

    def test_a_closed_work_row_is_listed_and_earns_no_prompt_percentage(self):
        self.write("docs/knowledge/WORK.md", "# Work\n## Now\n| Step | State | Next action |\n|---|---|---|\n| Another slice | **Done** | None |\n")
        result, screen, messages = self.drift()
        self.assertEqual(messages, ["work-board item missing: Core slice"])
        self.assertTrue(screen["work"][0]["missing"])
        self.assertIsNone(result["prompts"][0]["completion"])
        self.assertEqual(screen["completion"]["done"], 3)

    def test_a_removed_verification_record_withdraws_test_credit_only(self):
        self.write("docs/verification.md", "---\nverified_tests: none\n---\nSee mobile/page_test.dart\n")
        _, screen, messages = self.drift()
        self.assertEqual(len(messages), 1)
        self.assertIn("quoted verification record", messages[0])
        states = {c["id"]: c["status"] for c in screen["checks"]}
        self.assertEqual((states["tests"], states["screen"], states["behavior"]), ("unverified", "complete", "complete"))

    def test_a_stale_gate_cannot_stay_closed(self):
        self.raw["releaseGates"][0]["status"] = "complete"
        self.raw["releaseGates"][0]["evidence"] = [{"path": "docs/prompt.md", "contains": "# Original prompt"}]
        self.assertEqual(self.build(strict=False)["summary"]["releaseClosed"], 1)
        self.write("docs/prompt.md", "# Renamed prompt\n")
        result = self.build(strict=False)
        self.assertEqual(result["summary"]["releaseClosed"], 0)
        self.assertEqual(result["releaseGates"][0]["status"], "unverified")

    def test_a_stale_gate_withdraws_release_credit_from_a_finished_screen(self):
        self.raw["screens"][0]["remaining"] = []
        self.raw["screens"][0]["checks"] = [{"id": key, "status": "complete", "evidence": self.test_ref if key == "tests" else self.ref} for key in CHECK_IDS]
        self.raw["releaseGates"][0]["status"] = "complete"
        self.raw["releaseGates"][0]["evidence"] = [{"path": "docs/prompt.md", "contains": "# Original prompt"}]
        self.assertEqual(self.build(strict=False)["screens"][0]["completion"]["done"], 6)
        self.write("docs/prompt.md", "# Renamed prompt\n")
        result, screen, messages = self.drift()
        self.assertEqual(screen["completion"], {"done": 5, "total": 6, "percent": 83})
        release = next(c for c in screen["checks"] if c["id"] == "release")
        self.assertEqual((release["status"], release["claimed"], release["stale"]), ("unverified", "complete", True))
        self.assertEqual(result["summary"]["releaseClosed"], 0)
        self.assertEqual(len(messages), 2)
        with self.assertRaisesRegex(ValueError, "evidence changed: docs/prompt.md"):
            self.build()

    def test_a_gate_the_inventory_leaves_open_is_still_a_fault_beside_a_stale_one(self):
        self.raw["screens"][0]["remaining"] = []
        self.raw["screens"][0]["checks"] = [{"id": key, "status": "complete", "evidence": self.test_ref if key == "tests" else self.ref} for key in CHECK_IDS]
        self.raw["releaseGates"][0]["status"] = "complete"
        self.raw["releaseGates"][0]["evidence"] = [{"path": "docs/prompt.md", "contains": "# Original prompt"}]
        self.raw["releaseGates"].append({**copy.deepcopy(self.raw["releaseGates"][0]), "id": "devices", "status": "blocked"})
        self.write("docs/prompt.md", "# Renamed prompt\n")
        with self.assertRaisesRegex(ValueError, "shared release gates are still open"):
            self.build(strict=False)

    def test_a_stale_connection_is_marked(self):
        self.raw["screens"].append({**copy.deepcopy(self.raw["screens"][0]), "id": "other", "label": "Other"})
        self.raw["connections"] = [{"from": "today", "to": "other", "label": "Open", "state": "implemented",
                                    "evidence": [{"path": "mobile/page.dart", "contains": "class Gone"}]}]
        result = self.build(strict=False)
        self.assertTrue(result["connections"][0]["stale"])
        self.assertEqual(result["attention"][0]["where"], ["Today → Other"])

    def test_faults_in_the_model_still_fail(self):
        cases = {
            "unknown component": lambda raw: raw["screens"][0].update(components=["missing"]),
            "completed scope cannot have remaining work": lambda raw: raw["screens"][0]["checks"].append(
                {"id": "scope", "status": "complete", "evidence": self.ref}),
            "shared release gates": lambda raw: raw["screens"][0]["checks"].append(
                {"id": "release", "status": "complete", "evidence": self.ref}),
            "invalid check state": lambda raw: raw["screens"][0]["checks"][0].update(status="partial"),
            "computed": lambda raw: raw["screens"][0].update(percent=90),
            "evidence must contain": lambda raw: raw["screens"][0].update(evidence=[]),
        }
        for message, change in cases.items():
            with self.subTest(message=message):
                saved = copy.deepcopy(self.raw)
                change(self.raw)
                with self.assertRaisesRegex(ValueError, message):
                    self.build(strict=False)
                self.raw = saved

    def test_a_path_that_leaves_the_repository_is_a_fault_not_drift(self):
        for path in ("../outside.md", "/etc/hostname", "docs/../../outside.md", "docs\\scope.md"):
            with self.subTest(path=path):
                self.raw["screens"][0]["evidence"] = [{"path": path}]
                for strict in (True, False):
                    with self.assertRaisesRegex(ValueError, "source outside repository"):
                        self.build(strict=strict)

    def test_a_directory_is_not_evidence(self):
        self.known.add("docs")
        self.raw["screens"][0]["evidence"] = [{"path": "docs"}]
        with self.assertRaisesRegex(ValueError, "untracked source 'docs'"):
            self.build()
        self.assertEqual(self.build(strict=False)["attention"][0]["message"], "untracked source 'docs'")


if __name__ == "__main__":
    unittest.main()
