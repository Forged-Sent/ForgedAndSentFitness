"""The answer form and the workflows this feature adds, checked as text.

The layout is kept deliberately simple so that these checks fail closed: a permission, an
action, a trigger or an expression that is not listed here is a failure, not something a
pattern quietly misses.
"""
from collections import Counter
from pathlib import Path
import re
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers

ROOT = Path(__file__).resolve().parents[2]
FORM = ROOT / ".github/ISSUE_TEMPLATE" / answers.FORM
ANSWER = ROOT / ".github/workflows/decision-answer.yml"
SITE = ROOT / ".github/workflows/decision-site.yml"
CLONE = 'git clone --quiet --depth 1 --branch main "$GITHUB_SERVER_URL/$GITHUB_REPOSITORY.git" main'
FORBIDDEN = ("secrets.", "pull_request", "workflow_dispatch", "workflow_run", "GITHUB_EVENT_PATH", "continue-on-error",
             "contents:", "pull-requests:", "id-token", "write-all", "read-all", "anthropic", "openai", "claude", "codex")


def normalize(value):
    return " ".join(value.split())


def jobs(case, workflow):
    case.assertEqual(workflow.count("\njobs:\n"), 1)
    text = workflow.split("\njobs:\n")[1]
    headers = re.findall(r"(?m)^  (\S[^\n]*)$", text)
    pairs = re.findall(r"(?ms)^  ([A-Za-z_][A-Za-z0-9_-]*):\n(.*?)(?=^  \S|\Z)", text)
    case.assertTrue(headers)
    case.assertEqual(len(pairs), len(headers))
    case.assertEqual(len(dict(pairs)), len(pairs), "duplicate job")
    return dict(pairs)


def permissions(case, workflow, expected):
    """Top level grants nothing; each job's block is exactly what is expected; no other grant anywhere."""
    case.assertIn("\npermissions: {}\n", workflow)
    found = jobs(case, workflow)
    case.assertEqual(set(found), set(expected))
    case.assertEqual(len(re.findall(r"\bpermissions\s*:", workflow)), len(found) + 1)
    for job, text in found.items():
        blocks = re.findall(r"(?m)^    permissions:([^\n]*)\n((?:      [^\n]*\n)+)", text)
        case.assertEqual(len(blocks), 1, job)
        inline, block = blocks[0]
        case.assertEqual(inline, "", job)
        entries = []
        for line in block.splitlines():
            match = re.fullmatch(r"      ([a-z-]+): (read|write|none)", line)
            case.assertIsNotNone(match, line)
            entries.append(match.groups())
        case.assertEqual(len(dict(entries)), len(entries), "duplicate permission")
        case.assertEqual(dict(entries), expected[job], job)


def expressions(workflow):
    return Counter(map(normalize, re.findall(r"\$\{\{(.*?)\}\}", workflow, re.S)))


def commands(case, workflow, expected):
    """Every step of every job runs one listed command: no action, no extra step, no block of script."""
    case.assertNotRegex(workflow, r"\buses\s*:")
    found = re.findall(r"(?m)^\s+(?:- )?run:[ \t]*(.*)$", workflow)
    case.assertEqual(found, expected)
    case.assertEqual(len(re.findall(r"\brun\s*:", workflow)), len(expected))
    steps = re.findall(r"(?m)^      - ", workflow)
    case.assertEqual(len(steps), len(expected))
    case.assertEqual(len(re.findall(r"(?m)^\s*- ", workflow.split("\njobs:\n")[1])), len(expected), "a list item that is not a step")
    case.assertEqual(len(re.findall(r"\bsteps\s*:", workflow)), 1)


def event_inputs(case, workflow, group):
    """The issue's number and the job's own token reach the job, and nothing else from the event does."""
    case.assertEqual(expressions(workflow), Counter({"github.event.issue.number": 2, "github.token": 1}))
    case.assertEqual(re.findall(r"(?m)^\s+(\w+): \$\{\{ (.+?) \}\}$", workflow),
                     [("GH_TOKEN", "github.token"), ("ISSUE_NUMBER", "github.event.issue.number")])
    case.assertIn("\n  group: " + group + "-${{ github.event.issue.number }}\n  cancel-in-progress: false\n", workflow)
    remainder = re.sub(r"\$\{\{.*?\}\}", "", workflow, flags=re.S)
    case.assertNotRegex(remainder, r"\b(?:github|secrets|inputs|vars|needs|steps|matrix|env)\s*[.\[]")
    # The whole environment of the one step that has one, and no setting that changes how a step runs.
    case.assertEqual(re.findall(r"(?m)^        env:[^\n]*\n((?:          [^\n]*\n)*)", workflow),
                     ["          GH_TOKEN: ${{ github.token }}\n          ISSUE_NUMBER: ${{ github.event.issue.number }}\n"])
    case.assertEqual(len(re.findall(r"\benv\s*:", workflow)), 1)
    keys = re.findall(r"(?m)^      (?:- |  )([A-Za-z_-]+):", workflow.split("    steps:\n")[1])
    case.assertEqual(keys, ["name", "run", "name", "working-directory", "env", "run"])
    for setting in ("shell:", "defaults:", "container:", "services:", "BASH_ENV", "PATH:", "LD_PRELOAD", "PYTHONPATH"):
        case.assertNotIn(setting, workflow)


class FormTests(unittest.TestCase):
    def setUp(self):
        self.form = FORM.read_text(encoding="utf-8")

    def test_the_form_has_the_three_fields_the_page_fills_and_the_scripts_read(self):
        fields = re.findall(r"(?m)^  - type: (input|textarea)\n    id: ([a-z]+)\n    attributes:\n      label: ([^\n]+)\n", self.form)
        self.assertEqual([(ident, label) for _, ident, label in fields],
                         list(zip(("question", "option", "note"), answers.HEADINGS)))
        # Only fields a person can type into, and no others: nothing to tick, choose or upload.
        self.assertEqual(re.findall(r"(?m)^  - type: (\S+)", self.form), ["markdown", "input", "textarea", "textarea"])
        self.assertEqual(re.findall(r"(?m)^      required: (\S+)", self.form), ["true", "true", "false"])

    def test_it_marks_the_answer_and_tells_the_maintainer(self):
        self.assertIn(f'\nlabels: ["{answers.LABEL_ANSWER}"]\n', self.form)
        self.assertIn(f"\nassignees:\n  - {answers.MAINTAINER}\n", self.form)
        self.assertIn('\ntitle: "Answer: "\n', self.form)
        self.assertIn(answers.SITE + "decide/", self.form)

    def test_the_page_opens_this_form_by_its_file_name(self):
        self.assertTrue(FORM.is_file())
        self.assertIn("template=" + answers.FORM, answers.form_url("q", "A. One.", ""))


class AnswerWorkflowTests(unittest.TestCase):
    def setUp(self):
        self.workflow = ANSWER.read_text(encoding="utf-8")

    def check(self, workflow):
        permissions(self, workflow, {"reply": {"issues": "write"}})
        self.assertEqual(re.findall(r"(?ms)^on:\n(.*?)(?=^\S|\Z)", workflow), ["  issues:\n    types: [opened, edited, reopened]\n\n"])
        commands(self, workflow, [CLONE, "python3 tooling/decide/reply.py"])
        event_inputs(self, workflow, "decision-answer")
        for forbidden in FORBIDDEN + ("actions:",):
            self.assertNotIn(forbidden, workflow.lower() if forbidden.islower() else workflow)

    def test_it_may_write_to_issues_and_to_nothing_else(self):
        self.check(self.workflow)

    def test_the_guard_refuses_more(self):
        workflow = self.workflow
        mutations = (
            workflow.replace("      issues: write\n", "      issues: write\n      contents: write\n"),
            workflow.replace("      issues: write\n", "      issues: write\n      pull-requests: write\n"),
            workflow.replace("permissions: {}", "permissions: write-all"),
            workflow.replace("    permissions:\n      issues: write\n", "    permissions: write-all\n"),
            workflow + "  extra:\n    runs-on: ubuntu-latest\n    permissions:\n      contents: write\n    steps: []\n",
            workflow.replace("types: [opened, edited, reopened]", "types: [opened, edited, reopened, labeled]"),
            workflow.replace("  issues:\n    types: [opened, edited, reopened]\n", "  issues:\n"),
            workflow.replace("  issues:\n", "  issue_comment:\n    types: [created]\n  issues:\n"),
            workflow.replace("ISSUE_NUMBER: ${{ github.event.issue.number }}", "ISSUE_TITLE: ${{ github.event.issue.title }}"),
            workflow.replace("run: python3 tooling/decide/reply.py", 'run: python3 tooling/decide/reply.py "${{ github.event.issue.body }}"'),
            workflow.replace("run: python3 tooling/decide/reply.py", "run: python3 tooling/decide/reply.py && gh issue close $ISSUE_NUMBER"),
            workflow.replace("      - name: Read main without a credential\n",
                             "      - uses: actions/checkout@main\n      - name: Read main without a credential\n"),
            workflow.replace("--branch main", "--branch \"$GITHUB_HEAD_REF\""),
            workflow + "      - run: echo unexpected\n",
            workflow + "      - name: More\n        run: |\n          echo unexpected\n",
            workflow.replace("        run: python3 tooling/decide/reply.py", "        run: |\n          python3 tooling/decide/reply.py\n          echo more"),
            workflow.replace("          ISSUE_NUMBER:", "          EXTRA: ${{ github.event.issue.user.login }}\n          ISSUE_NUMBER:"),
            workflow.replace("          ISSUE_NUMBER:", "          PYTHONSTARTUP: /tmp/x.py\n          ISSUE_NUMBER:"),
            workflow.replace("          ISSUE_NUMBER:", "          GH_REPO: someone/else\n          ISSUE_NUMBER:"),
            workflow.replace("        working-directory: main\n", "        working-directory: main\n        shell: python {0}\n"),
            workflow.replace("    steps:\n", "    env:\n      GH_HOST: example.invalid\n    steps:\n"),
            workflow.replace("    steps:\n", "    defaults:\n      run:\n        shell: sh\n    steps:\n"),
        )
        for number, mutation in enumerate(mutations):
            self.assertNotEqual(mutation, workflow, number)
            with self.subTest(mutation=number), self.assertRaises(AssertionError):
                self.check(mutation)


class SiteWorkflowTests(unittest.TestCase):
    """decision-site.yml: the one job that may start the site build for an answer."""

    def setUp(self):
        self.workflow = SITE.read_text(encoding="utf-8")

    def check(self, workflow):
        permissions(self, workflow, {"rebuild": {"actions": "write", "issues": "read"}})
        self.assertEqual(re.findall(r"(?ms)^on:\n(.*?)(?=^\S|\Z)", workflow),
                         ["  issues:\n    types: [opened, edited, reopened, closed]\n\n"])
        commands(self, workflow, [CLONE, "python3 tooling/decide/rebuild.py"])
        event_inputs(self, workflow, "decision-site")
        for forbidden in FORBIDDEN:
            self.assertNotIn(forbidden, workflow.lower() if forbidden.islower() else workflow)

    def test_it_may_start_a_workflow_and_read_issues_and_nothing_else(self):
        self.check(self.workflow)

    def test_the_guard_refuses_more(self):
        workflow = self.workflow
        mutations = (
            workflow.replace("      issues: read\n", "      issues: write\n"),
            workflow.replace("      issues: read\n", "      issues: read\n      contents: write\n"),
            workflow.replace("      actions: write\n", "      actions: write\n      pages: write\n"),
            workflow.replace("permissions: {}", "permissions: write-all"),
            workflow + "  extra:\n    runs-on: ubuntu-latest\n    permissions:\n      contents: write\n    steps: []\n",
            workflow.replace("types: [opened, edited, reopened, closed]", "types: [opened, edited, reopened, closed, labeled]"),
            workflow.replace("  issues:\n    types: [opened, edited, reopened, closed]\n", "  issues:\n"),
            workflow.replace("  issues:\n", "  issue_comment:\n    types: [created]\n  issues:\n"),
            workflow.replace("ISSUE_NUMBER: ${{ github.event.issue.number }}", "ISSUE_TITLE: ${{ github.event.issue.title }}"),
            workflow.replace("run: python3 tooling/decide/rebuild.py", "run: gh workflow run docs-site.yml"),
            workflow.replace("run: python3 tooling/decide/rebuild.py", 'run: python3 tooling/decide/rebuild.py "${{ github.event.issue.body }}"'),
            workflow + "      - run: gh workflow run ci-gate.yml\n",
            workflow.replace("          ISSUE_NUMBER:", "          GH_REPO: someone/else\n          ISSUE_NUMBER:"),
            workflow.replace("        working-directory: main\n", "        working-directory: main\n        shell: python {0}\n"),
            workflow.replace("      - name: Read main without a credential\n",
                             "      - uses: actions/checkout@main\n      - name: Read main without a credential\n"),
        )
        for number, mutation in enumerate(mutations):
            self.assertNotEqual(mutation, workflow, number)
            with self.subTest(mutation=number), self.assertRaises(AssertionError):
                self.check(mutation)

    def test_the_site_workflow_it_starts_takes_no_issue_event_and_one_fixed_input(self):
        site = (ROOT / ".github/workflows/docs-site.yml").read_text(encoding="utf-8")
        triggers = re.findall(r"(?ms)^on:\n(.*?)(?=^\S|\Z)", site)[0]
        self.assertEqual(re.findall(r"(?m)^  ([a-z_]+):", triggers), ["push", "pull_request_target", "schedule", "workflow_dispatch"])
        self.assertIn("  workflow_dispatch:\n    inputs:\n      quick:\n", triggers)
        self.assertEqual(re.findall(r"(?m)^      ([a-z_]+):$", triggers), ["quick"])
        sys.path.insert(0, str(ROOT / "tooling/decide"))
        import rebuild
        self.assertTrue((ROOT / ".github/workflows" / rebuild.SITE_WORKFLOW).is_file())


if __name__ == "__main__":
    unittest.main()
