"""Run the actual required aggregator with synthetic job results."""
import contextlib
import io
import json
import os
from pathlib import Path
import re
import sys
import textwrap
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
from path_scope import docs_only, plan

GATE = (Path(__file__).resolve().parents[2] / ".github/workflows/ci-gate.yml").read_text(encoding="utf-8")
AGGREGATOR = textwrap.dedent(GATE.split("  ci-gate:\n", 1)[1].split("python3 - <<'PY'\n")[1].split("          PY")[0])


class GateTests(unittest.TestCase):
    def check(self, jobs, **overrides):
        needs = {k: {"result": "success" if v else "skipped"} for k, v in jobs.items()}
        needs["changes"]["outputs"] = {"plan": json.dumps(jobs)}
        for job, result in overrides.items():
            if result is None:
                del needs[job]
            else:
                needs[job]["result"] = result
        with patch.dict(os.environ, NEEDS_JSON=json.dumps(needs)), contextlib.redirect_stdout(io.StringIO()):
            exec(AGGREGATOR, {})

    def test_jobs_and_conditions_match_plan_and_aggregate(self):
        jobs = plan([], False, True)
        self.assertTrue(all(jobs.values()))
        self.assertEqual(set(jobs) | {"ci-gate"}, set(re.findall(r"^  ([a-z-]+):$", GATE.split("jobs:\n")[1], re.M)))
        self.assertEqual(set(jobs), set(re.search(r"needs: \[(.+)\]", GATE)[1].split(", ")))
        self.assertIn("ready_for_review", GATE)
        for name in set(jobs) - {"changes", "policy", "architecture-atlas"}:
            section = GATE.split(f"\n  {name}:\n", 1)[1].split("    runs-on:", 1)[0]
            self.assertIn(f"fromJSON(needs.changes.outputs.plan)['{name}']", section)
        self.check(jobs)

    def test_unplanned_skips_or_missing_checks_never_pass(self):
        jobs = plan(["mobile/lib/main.dart"], False, False)
        for job in ("changes", "policy", "flutter", "ios-simulator", "android-restart", "windows-goldens", "firebase-rules"):
            for result in ("failure", "cancelled", "skipped", None):
                with self.subTest(job=job, result=result), self.assertRaises(SystemExit):
                    self.check(jobs, **{job: result})
        self.check(jobs)

    def test_batch_metadata_cannot_hide_app_changes(self):
        paths = ["docs/knowledge/batch/train.json"]
        self.assertTrue(docs_only(paths))
        self.assertTrue(plan(paths + ["mobile/lib/main.dart"], True, False)["flutter"])
        self.assertTrue(all(plan([" docs/innocent.md"], False, True).values()))

    def test_windows_golden_job_uses_the_project_pin_before_running_flutter(self):
        job = GATE.split("  windows-goldens:\n", 1)[1].split("\n  firebase-rules:", 1)[0]
        self.assertIn("tooling/versions.json", job)
        self.assertRegex(job, r"rev-parse HEAD\) -ne '[0-9a-f]{40}'")
        self.assertLess(job.index("$env:GITHUB_PATH"), job.index("flutter pub get --enforce-lockfile"))
        self.assertIn("flutter test --no-pub --machine", job)

    def test_ios_checks_the_same_simulator_across_two_launches(self):
        job = GATE.split("  ios-simulator:\n", 1)[1].split("\n  android-restart:", 1)[0]
        self.assertIn("runs-on: macos-26\n", job)
        steps = [job.index(word) for word in ("flutter build ios", 'simctl bootstatus "$sim"',
                 'settings_restart_1_switch_test.dart -d "$sim" --no-uninstall',
                 'settings_restart_2_verify_test.dart -d "$sim"')]
        self.assertEqual(steps, sorted(steps))

    def test_restart_requires_a_live_emulator_and_both_launches(self):
        job = GATE.split("  android-restart:\n", 1)[1].split("\n  windows-goldens:", 1)[0]
        self.assertIn('kill -0 "$pid"', job)
        self.assertIn("SECONDS >= deadline", job)
        self.assertIn("exit 1", job)
        self.assertIn("-gpu swiftshader -feature -Vulkan", job)
        self.assertEqual(job.count("flutter test --no-pub --reporter expanded integration_test/"), 2)
        steps = [job.index(word) for word in ("adb start-server", "emulator -avd", "sys.boot_completed",
                 "restart_1_complete_test.dart", "--no-uninstall", "restart_2_verify_test.dart")]
        self.assertEqual(steps, sorted(steps))

    def test_overnight_draft_and_ready(self):
        draft = plan(["mobile/lib/main.dart"], True, False)
        self.assertTrue(draft["flutter"] and draft["firebase-rules"])
        self.assertFalse(draft["ios-simulator"] or draft["windows-goldens"])
        self.check(draft)
        ready = plan(["mobile/lib/main.dart"], False, False)
        self.assertTrue(ready["windows-goldens"] and ready["ios-simulator"])
        self.assertFalse(ready["mac-preview"])
        self.assertTrue(plan(["mobile/lib/main.dart"], False, True)["mac-preview"])
        self.assertTrue(plan(["mobile/lib/main.dart", "tooling/macos/setup.sh"], False, False)["mac-preview"])

    def test_rules_and_decisions(self):
        for f in ["firebase/firestore.rules", "firebase/storage.rules", "tooling/firebase/tests/a.mjs"]:
            jobs = plan([f], False, False)
            self.assertTrue(jobs["firebase-rules"])
            self.assertFalse(jobs["flutter"] or jobs["windows-preview"])
            self.assertFalse(docs_only([f]))
        docs = ["docs/decisions/example.md"]
        self.assertTrue(docs_only(docs))
        self.assertFalse(docs_only(docs + ["mobile/lib/old.dart"]))
        self.assertFalse(docs_only([]))
        self.assertFalse(docs_only(["docs/script.js"]))
        self.assertTrue(all(plan(docs + ["unknown"], False, False).values()))
        self.check(plan(docs, False, False))
