"""CI must keep prototype fast while failing safe for mixed/unknown changes."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from path_scope import classify


class ClassificationTests(unittest.TestCase):
    def test_prototype_only_skips_expensive_build_lanes(self):
        self.assertEqual(classify(["index.html", "versions/app-v183.html", "seed/lifts.json", "dev/mock-claude.js"]),
                         {"windows": False, "mobile": False, "mac": False, "prototype": True, "rules": False})

    def test_prototype_docs_do_not_trigger_builds(self):
        self.assertEqual(classify(["README.md", "docs/architecture-notes.md"]),
                         {"windows": False, "mobile": False, "mac": False, "prototype": False, "rules": False})

    def test_design_docs_with_mockups_do_not_trigger_builds(self):
        self.assertEqual(classify(["docs/design/sign-in.md", "docs/design/sign-in-mockup.html",
                                   "docs/design/sign-in-mockup.png", "docs/diagrams/flow.svg"]),
                         {"windows": False, "mobile": False, "mac": False, "prototype": False, "rules": False})

    def test_html_outside_docs_design_still_fails_safe(self):
        for path in ("docs/other/page.html", "docs/design/tool.js", "planning/mock.html"):
            with self.subTest(path=path):
                self.assertTrue(all(classify([path]).values()))

    def test_design_assets_remain_outside_lightweight_exceptions(self):
        from review_scope import requires_human_review
        for path in ("docs/design/sign-in-mockup.html", "docs/design/sign-in-mockup.png"):
            with self.subTest(path=path):
                self.assertTrue(requires_human_review(path))

    def test_flutter_changes_run_app_and_mac(self):
        v = classify(["mobile/lib/main.dart"])
        self.assertTrue(v["mobile"] and v["mac"])
        self.assertFalse(v["windows"] or v["prototype"])

    def test_mixed_pr_runs_both_prototype_and_flutter(self):
        v = classify(["index.html", "mobile/lib/main.dart"])
        self.assertTrue(v["prototype"] and v["mobile"] and v["mac"])

    def test_launchers_route_to_their_platform(self):
        win = classify(["START-WINDOWS.cmd", "launchers/windows/2 - Run the app.cmd",
                        "launchers/windows/more/Android setup.cmd"])
        self.assertTrue(win["windows"])
        self.assertFalse(win["mac"] or win["mobile"] or win["prototype"])
        mac = classify(["START-MAC.command", "launchers/mac/2 - Run the app.command",
                        "launchers/mac/more/Architecture Atlas.command"])
        self.assertTrue(mac["mac"])
        self.assertFalse(mac["windows"] or mac["mobile"] or mac["prototype"])

    NO_PLATFORM_JOB = {"windows": False, "mobile": False, "mac": False, "prototype": False, "rules": False}

    def test_decision_record_and_atlas_page_flow_run_no_platform_job(self):
        # The shape of #135: one record and the Atlas's page-flow.json.
        self.assertEqual(classify([
            "docs/decisions/2026-12-05-brothers-and-the-archived-mentoring.md",
            "docs/architecture/explorer/page-flow.json",
        ]), self.NO_PLATFORM_JOB)

    def test_every_atlas_source_file_is_documentation(self):
        for path in ("docs/architecture/explorer/page-flow.json",
                     "docs/architecture/explorer/model.json",
                     "docs/architecture/explorer/prototype-recipes.json",
                     "docs/architecture/explorer/page-flow.js",
                     "docs/architecture/explorer/site.js",
                     "docs/architecture/explorer/site.css",
                     "docs/architecture/explorer/index.html",
                     "docs/architecture/explorer/README.md"):
            with self.subTest(path=path):
                self.assertEqual(classify([path]), self.NO_PLATFORM_JOB)

    def test_a_new_file_in_the_atlas_folder_is_documentation_too(self):
        # Deliberate: the whole folder is the Atlas's, and the
        # architecture-atlas job, which always runs, builds from it.
        for path in ("docs/architecture/explorer/new-view.js",
                     "docs/architecture/explorer/data/screens.json"):
            with self.subTest(path=path):
                self.assertEqual(classify([path]), self.NO_PLATFORM_JOB)

    def test_atlas_files_with_an_unknown_file_still_run_everything(self):
        self.assertTrue(all(classify([
            "docs/decisions/2026-12-05-brothers-and-the-archived-mentoring.md",
            "docs/architecture/explorer/page-flow.json",
            "backend/new-service.py",
        ]).values()))

    def test_atlas_files_with_mobile_still_run_mobile_and_mac(self):
        v = classify(["docs/architecture/explorer/page-flow.json",
                      "mobile/lib/main.dart"])
        self.assertTrue(v["mobile"] and v["mac"])

    def test_json_elsewhere_under_docs_architecture_still_fails_safe(self):
        # Only the Atlas's own folder is known; a JSON file beside it is not.
        for path in ("docs/architecture/model.json",
                     "docs/architecture/explorer-new/page-flow.json",
                     "docs/architecture/explorerx.json"):
            with self.subTest(path=path):
                self.assertTrue(all(classify([path]).values()))

    def test_files_a_contract_or_record_pull_request_touches_are_documentation(self):
        for path in ("docs/knowledge/WORK.md",
                     "docs/knowledge/WORK-BOARD-VIEW.md",
                     "docs/knowledge/PROTOTYPE-PARITY.md",
                     "docs/decisions/2026-11-30-s4a-w1-two-phones-change-one-workout.md",
                     "docs/decisions/README.md",
                     "docs/features/profile/requirements.md",
                     "docs/features/sign-in-own-data-sync/design/sections/terms.md",
                     "docs/HOME.md",
                     "docs/design/reference/atlas-screens/v254-board-dark.png",
                     "docs/design/reference/s1-today/today.jpg"):
            with self.subTest(path=path):
                self.assertEqual(classify([path]), self.NO_PLATFORM_JOB)

    def test_agent_instructions_do_not_require_platform_builds(self):
        v = classify(["AGENTS.md", "CLAUDE.md", ".claude/rules/prototype.md", ".github/pull_request_template.md"])
        self.assertFalse(any(v.values()))

    def test_changed_workflow_runs_every_lane(self):
        self.assertTrue(all(classify([".github/workflows/ci-gate.yml"]).values()))

    def test_unrecognized_code_fails_safe(self):
        self.assertTrue(all(classify(["backend/new-service.py"]).values()))

    def test_empty_change_list_fails_safe(self):
        self.assertTrue(all(classify([]).values()))

    def test_changing_classifier_fails_safe(self):
        self.assertTrue(all(classify(["tooling/ci/path_scope.py"]).values()))

    def test_protected_seed_rule_is_still_preview_code(self):
        self.assertTrue(classify(["seed/db-rules.json"])["prototype"])

    def test_preview_python_code_is_risk_scoped_but_cheap_to_test(self):
        from path_scope import is_lightweight_path
        self.assertFalse(is_lightweight_path("dev/make_preview.py"))
        v = classify(["dev/make_preview.py", "dev/patches/repair.py"])
        self.assertEqual(v, {"windows": False, "mobile": False,
                             "mac": False, "prototype": True, "rules": False})

    def test_dev_firebase_policy_triggers_full_matrix(self):
        self.assertTrue(all(classify(["dev/firebase/storage-lifecycle.json"]).values()))

    def test_future_firebase_root_config_triggers_full_matrix(self):
        for path in ("firebase.json", ".firebaserc", "functions/index.js",
                     "firestore.indexes.json"):
            with self.subTest(path=path):
                self.assertTrue(all(classify([path]).values()))

    def test_unknown_inside_dev_still_triggers_all_checks(self):
        self.assertTrue(all(classify(["index.html", "dev/unexpected.sh"]).values()))

    def test_unknown_mixed_with_known_path_triggers_all_checks(self):
        self.assertTrue(all(classify([
            "tooling/windows/setup.ps1", "tooling/macos-new/x.sh"
        ]).values()))

    def test_safe_prototype_patterns_are_explicit(self):
        from review_scope import requires_human_review
        for path in ("index.html", "versions/app-v183.html",
                     "dev/mock-claude.js", "dev/preview.html",
                     "seed/devotionals.json", "seed/devotionals-2026.json",
                     "seed/lifts.json", "seed/esv-verses.json", "README.md"):
            with self.subTest(path=path):
                self.assertFalse(requires_human_review(path))
        for path in ("dev/make_preview.py", "dev/patches/a.py",
                     "dev/firebase/media-retention.md", "docs/development/START_HERE.md",
                     "firebase.json", ".firebaserc", "functions/index.js",
                     "seed/db-rules.json", "seed/tasks.json",
                     "dev/new-tool.sh", "some-new-root-file.txt"):
            with self.subTest(path=path):
                self.assertTrue(requires_human_review(path))


if __name__ == "__main__":
    unittest.main()
