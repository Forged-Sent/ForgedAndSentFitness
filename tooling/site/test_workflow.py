"""Regression checks for the documented workflow trust and permission boundary."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.workflow = (ROOT / ".github/workflows/docs-site.yml").read_text(encoding="utf-8")

    def test_every_action_and_quartz_checkout_is_pinned(self):
        actions = re.findall(r"(?m)^\s+(?:- )?uses: (\S+)", self.workflow)
        self.assertGreater(len(actions), 5)
        for action in actions:
            self.assertRegex(action, r"^[\w/-]+@[0-9a-f]{40}$")
        self.assertIn("ref: 4923affa7722dfc751f1074348e6dad214fe0c08", self.workflow)

    def test_permissions_are_job_scoped_and_minimal(self):
        self.assertIn("\npermissions: {}\n", self.workflow)
        jobs = dict(re.findall(r"(?ms)^  (collect|tests|build|deploy):\n(.*?)(?=^  [a-z]+:|\Z)", self.workflow))
        expected = {"collect": {"contents": "read", "pull-requests": "read", "checks": "read", "statuses": "read"},
                    "tests": {"contents": "read"}, "build": {"contents": "read"},
                    "deploy": {"pages": "write", "id-token": "write"}}
        self.assertEqual(set(jobs), set(expected))
        for job, body in jobs.items():
            permissions = re.search(r"(?m)^    permissions:\n((?:      [^\n]+\n)+)", body).group(1)
            self.assertEqual(dict(re.findall(r"      ([\w-]+): (\w+)", permissions)), expected[job])

    def test_no_pr_code_or_secrets_and_no_pr_deploy(self):
        self.assertIn("  pull_request_target:", self.workflow)
        self.assertNotIn("\n  pull_request:", self.workflow)
        self.assertNotIn("secrets.", self.workflow)
        self.assertEqual(self.workflow.count("github.event.pull_request.head"), 1)
        self.assertIn("github.event.pull_request.head.repo.full_name == github.repository", self.workflow)
        self.assertNotIn("ref: ${{ github.event.pull_request", self.workflow)
        self.assertIn("ref: main", self.workflow)
        self.assertIn("ref: ${{ needs.collect.outputs.source_sha }}", self.workflow)
        deploy = self.workflow.split("\n  deploy:")[1]
        self.assertIn("github.ref == 'refs/heads/main'", deploy)
        self.assertIn("github.event_name == 'push'", deploy)
        self.assertNotIn("pull_request_target", deploy)
        self.assertIn('["ubuntu-latest", "macos-26", "windows-latest"]', self.workflow)
        self.assertIn("github.event_name == 'schedule'", self.workflow)
        self.assertEqual(self.workflow.count("python-version: '3.13'"), 3)

    def test_pr_head_tests_have_no_publishing_authority_or_outputs(self):
        workflow = (ROOT / ".github/workflows/docs-site-tests.yml").read_text(encoding="utf-8")
        self.assertIn("\n  pull_request:", workflow)
        self.assertIn("ref: ${{ github.event.pull_request.head.sha }}", workflow)
        self.assertIn("persist-credentials: false", workflow)
        self.assertIn("python3 -m unittest discover -s tooling/site -p 'test_*.py' -v", workflow)
        self.assertIn("\npermissions: {}\n", workflow)
        self.assertEqual(re.findall(r"(?m)^      (\S+): (read|write)$", workflow), [("contents", "read")])
        self.assertIn("'tooling/architecture/**'", workflow)
        self.assertIn("'docs/**'", workflow)
        self.assertIn("ref: 4923affa7722dfc751f1074348e6dad214fe0c08", workflow)
        self.assertIn("npm ci --no-audit --no-fund", workflow)
        self.assertIn("python3 tooling/site/build.py --quartz build/site-quartz --snapshot tooling/site/offline-snapshot.json", workflow)
        for forbidden in ("pull_request_target", "secrets.", "upload-artifact", "deploy-pages", "actions/cache", "continue-on-error"):
            self.assertNotIn(forbidden, workflow)
        for action in re.findall(r"(?m)^\s+- uses: (\S+)", workflow):
            self.assertRegex(action, r"^[\w/-]+@[0-9a-f]{40}$")

    def test_metadata_events_wait_for_the_scheduled_refresh(self):
        self.assertIn("types: [opened, synchronize, reopened, closed]", self.workflow)


if __name__ == "__main__":
    unittest.main()
