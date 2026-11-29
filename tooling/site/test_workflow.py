"""Fail-closed checks for the workflows' deliberately simple YAML layout.

Unsupported permission/job/action syntax must fail these checks, rather than
silently disappearing from a regex match. Mutation fixtures exercise that rule.
"""
from collections import Counter
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
PUBLISH_PERMISSIONS = {
    "collect": {"contents": "read", "pull-requests": "read", "checks": "read", "statuses": "read"},
    "tests": {"contents": "read"}, "build": {"contents": "read"},
    "deploy": {"pages": "write", "id-token": "write"},
}
DEPLOY_IF = ("github.ref == 'refs/heads/main' && "
             "(github.event_name == 'push' || github.event_name == 'schedule' || github.event_name == 'workflow_dispatch')")
COLLECT_IF = ("github.ref == 'refs/heads/main' && "
              "(github.event_name != 'pull_request_target' || github.event.pull_request.head.repo.full_name == github.repository)")
UPLOAD_IF = "github.event_name != 'pull_request_target'"


def normalize(value):
    return " ".join(value.split())


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        self.workflow = (ROOT / ".github/workflows/docs-site.yml").read_text(encoding="utf-8")
        self.pr_workflow = (ROOT / ".github/workflows/docs-site-tests.yml").read_text(encoding="utf-8")

    def jobs(self, workflow):
        self.assertEqual(workflow.count("\njobs:\n"), 1)
        body = workflow.split("\njobs:\n")[1]
        headers = re.findall(r"(?m)^  (\S[^\n]*)$", body)
        self.assertTrue(headers)
        for header in headers:
            self.assertRegex(header, r"^[A-Za-z_][A-Za-z0-9_-]*:$")
        pairs = re.findall(r"(?ms)^  ([A-Za-z_][A-Za-z0-9_-]*):\n(.*?)(?=^  \S|\Z)", body)
        self.assertEqual(len(pairs), len(headers))
        self.assertEqual(len(dict(pairs)), len(pairs), "duplicate job")
        return dict(pairs)

    def assert_permissions(self, workflow, expected):
        self.assertIn("\npermissions: {}\n", workflow)
        jobs = self.jobs(workflow)
        self.assertEqual(set(jobs), set(expected))
        # No inline write-all/read-all, flow mapping, duplicate or step-level
        # permission declarations may evade the per-job comparison below.
        self.assertEqual(len(re.findall(r"\bpermissions\s*:", workflow)), len(jobs) + 1)
        for job, body in jobs.items():
            blocks = re.findall(r"(?m)^    permissions:([^\n]*)\n((?:      [^\n]*\n)+)", body)
            self.assertEqual(len(blocks), 1, job)
            inline, block = blocks[0]
            self.assertEqual(inline, "", job)
            entries = []
            for line in block.splitlines():
                match = re.fullmatch(r"      ([a-z-]+): (read|write|none)", line)
                self.assertIsNotNone(match, line)
                entries.append(match.groups())
            self.assertEqual(len(dict(entries)), len(entries), "duplicate permission")
            self.assertEqual(dict(entries), expected[job], job)

    def assert_pins(self, workflow, count):
        actions = re.findall(r"(?m)^\s+(?:- )?uses: (\S+)", workflow)
        self.assertEqual(len(actions), count)
        self.assertEqual(len(re.findall(r"\buses\s*:", workflow)), count)
        for action in actions:
            self.assertRegex(action, r"^[\w/-]+@[0-9a-f]{40}$")
        self.assertIn("ref: 4923affa7722dfc751f1074348e6dad214fe0c08", workflow)

    def assert_publisher_inputs(self, workflow):
        jobs = self.jobs(workflow)
        for job, expected in (("collect", COLLECT_IF), ("deploy", DEPLOY_IF)):
            conditions = re.findall(r"(?m)^    if: >-\n((?:      [^\n]+\n)+)", jobs[job])
            self.assertEqual([normalize(c) for c in conditions], [expected])
        expressions = re.findall(r"\$\{\{(.*?)\}\}", workflow, re.S)
        expected = {
            "github.event_name == 'pull_request_target' && github.event.pull_request.number || 'main'": 1,
            "steps.source.outputs.sha": 1, "github.token": 1,
            "needs.collect.outputs.source_sha": 2, "matrix.os": 1,
            "steps.deployment.outputs.page_url": 1,
            "fromJSON(github.event_name == 'schedule' && '[\"ubuntu-latest\"]' || '[\"ubuntu-latest\", \"macos-26\", \"windows-latest\"]')": 1,
        }
        self.assertEqual(Counter(map(normalize, expressions)), Counter(expected))
        remainder = re.sub(r"\$\{\{.*?\}\}", "", workflow, flags=re.S)
        condition = r"(?m)^\s+if: (?:>-\n(?:      [^\n]+\n)+|[^\n]+)"
        conditions = re.findall(condition, remainder)
        self.assertEqual(Counter(normalize(c.split(":", 1)[1].removeprefix(" >-")) for c in conditions),
                         Counter([COLLECT_IF, DEPLOY_IF, UPLOAD_IF]))
        remainder = re.sub(condition, "", remainder)
        self.assertNotRegex(remainder, r"\b(?:github|secrets|inputs|vars|needs|steps|matrix)\s*[.\[]")
        for forbidden in ("secrets.", "refs/pull/", "GITHUB_HEAD_REF", "GITHUB_EVENT_PATH", "continue-on-error"):
            self.assertNotIn(forbidden, workflow)
        self.assertIn("ref: main", jobs["collect"])
        for job in ("tests", "build"):
            self.assertIn("ref: ${{ needs.collect.outputs.source_sha }}", jobs[job])

    def test_every_action_and_quartz_checkout_is_pinned(self):
        self.assert_pins(self.workflow, 13)
        self.assert_pins(self.pr_workflow, 4)

    def test_permissions_are_job_scoped_and_minimal(self):
        self.assert_permissions(self.workflow, PUBLISH_PERMISSIONS)
        self.assert_permissions(self.pr_workflow, {"docs-site-tests": {"contents": "read"}})

    def test_no_pr_code_or_secrets_and_no_pr_deploy(self):
        self.assertIn("\n  pull_request_target:", self.workflow)
        self.assertNotIn("\n  pull_request:", self.workflow)
        self.assert_publisher_inputs(self.workflow)
        self.assertEqual(self.workflow.count("python-version: '3.13'"), 3)

    def test_permission_guard_rejects_unknown_jobs_and_unsupported_shapes(self):
        mutations = [self.workflow + f"\n  {job}:\n    permissions:\n      contents: write\n    steps: []\n"
                     for job in ("extra", "extra-job_2")]
        for replacement in ("permissions: write-all", "permissions: read-all", "permissions: {contents: write}",
                            "permissions:\n      contents: read\n      contents: write", "permissions:\n      contents: read\n    permissions:"):
            mutations.append(self.workflow.replace("permissions:\n      contents: read", replacement, 1))
        mutations.append(self.pr_workflow.replace("permissions: {}", "permissions: write-all"))
        for mutation in mutations:
            with self.subTest(mutation=mutation[-150:]), self.assertRaises(AssertionError):
                expected = PUBLISH_PERMISSIONS if "pull_request_target:" in mutation else {"docs-site-tests": {"contents": "read"}}
                self.assert_permissions(mutation, expected)

    def test_deploy_guard_rejects_or_and_missing_or_misplaced_event_clauses(self):
        for condition in (DEPLOY_IF.replace(" && ", " || "),
                          DEPLOY_IF.replace(" || github.event_name == 'schedule'", ""),
                          DEPLOY_IF.replace("(github.event_name", "github.event_name").removesuffix(")")):
            mutation = self.workflow.replace("github.ref == 'refs/heads/main' &&\n      (github.event_name == 'push' || github.event_name == 'schedule' || github.event_name == 'workflow_dispatch')", condition)
            with self.subTest(condition=condition), self.assertRaises(AssertionError):
                self.assert_publisher_inputs(mutation)

    def test_input_guard_rejects_pr_derived_checkout_and_shell_expressions(self):
        for expression in ("github.head_ref", "github.event.pull_request.title", "github.event.pull_request.body", "github.event.number"):
            for mutation in (self.workflow.replace("ref: main", "ref: ${{ " + expression + " }}"),
                             self.workflow.replace('run: echo "sha=', 'run: echo "${{ ' + expression + ' }}"; echo "sha=')):
                with self.subTest(expression=expression), self.assertRaises(AssertionError):
                    self.assert_publisher_inputs(mutation)
        with self.assertRaises(AssertionError):
            self.assert_publisher_inputs(self.workflow.replace("ref: main", "ref: refs/pull/105/head"))

    def test_pin_guard_checks_named_steps_and_rejects_missing_actions(self):
        for workflow, count in ((self.workflow, 13), (self.pr_workflow, 4)):
            mutation = re.sub(r"- uses: actions/checkout@[0-9a-f]{40}",
                              "- name: Checkout\n        uses: actions/checkout@main", workflow, count=1)
            for invalid in (mutation, re.sub(r"(?m)^.*uses:.*\n", "", workflow)):
                with self.assertRaises(AssertionError):
                    self.assert_pins(invalid, count)

    def test_pr_merge_tests_have_no_publishing_authority_or_outputs(self):
        workflow = self.pr_workflow
        self.assertIn("\n  pull_request:\n", workflow)
        first_checkout = workflow.split("- uses: actions/checkout@", 1)[1].split("\n      - ", 1)[0]
        self.assertNotIn("ref:", first_checkout)
        self.assertIn("persist-credentials: false", first_checkout)
        self.assertEqual(Counter(map(normalize, re.findall(r"\$\{\{(.*?)\}\}", workflow, re.S))),
                         Counter({"github.event.pull_request.number": 1}))
        self.assertIn("python3 -m unittest discover -s tooling/site -p 'test_*.py' -v", workflow)
        self.assertIn("'tooling/architecture/**'", workflow)
        self.assertIn("'docs/**'", workflow)
        self.assertIn("npm ci --no-audit --no-fund", workflow)
        self.assertIn("python3 tooling/site/build.py --quartz build/site-quartz --snapshot tooling/site/offline-snapshot.json", workflow)
        for forbidden in ("pull_request_target", "secrets.", "upload-artifact", "deploy-pages", "actions/cache", "continue-on-error"):
            self.assertNotIn(forbidden, workflow)

    def test_metadata_events_wait_for_the_scheduled_refresh(self):
        self.assertIn("types: [opened, synchronize, reopened, closed]", self.workflow)


if __name__ == "__main__":
    unittest.main()
