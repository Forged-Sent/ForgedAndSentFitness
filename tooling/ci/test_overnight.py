import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from overnight import drift, gate, overlaps


class PlanningTests(unittest.TestCase):
    def test_missing_and_late_evidence(self):
        self.assertEqual(gate({}), "missing")
        success = dict(name="ci-gate", status="COMPLETED", conclusion="SUCCESS", startedAt="01", completedAt="02")
        self.assertEqual(gate(dict(mergedAt="01", statusCheckRollup=[success])), "no pre-merge result")
        failed = dict(success, startedAt="03", conclusion="FAILURE")
        self.assertEqual(gate(dict(statusCheckRollup=[failed, success])), "failure")

    def test_only_the_requested_paths_are_reported(self):
        prs = [dict(number=n, files=[dict(path="mobile/lib/main.dart"), dict(path="docs/WORK.md")]) for n in (1, 3)]
        self.assertEqual(overlaps(prs, ["mobile/lib"]), ['"mobile/lib/main.dart" in #1, #3'])
        self.assertEqual(overlaps(prs, ["mobile/li"]), [])

    def test_bypass_and_missing_provider_are_visible(self):
        rules = [dict(type="required_status_checks", parameters=dict(
            required_status_checks=[dict(context="ci-gate")]))]
        warnings = drift(rules, [dict(id=7, bypass_actors=[dict(bypass_mode="always")])])
        self.assertTrue(any("bypass" in w for w in warnings))
        self.assertTrue(any("source differs" in w for w in warnings))

    def test_only_merged_built_items_count(self):
        from overnight import built
        self.assertEqual(built({"screens": [{"id": "train", "items": [
            {"state": "built", "label": "Swap"}, {"state": "planned", "label": "Timer"}]}]}),
            {("train", "Swap")})
