#!/usr/bin/env python3
"""Offline skill examples: python3 scripts/tests/skills-issues.py (Bash, jq)."""

import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

SKILLS = Path(__file__).resolve().parents[2] / "configs/agents/skills"
RUN = "clippier-gh-workflow-debug"
SCAN = "code-scanning-address"
PLANS = ("issue-plan", "issue-fix-plan")


def blocks(name):
    return re.findall(
        r"```bash\n(.*?)\n[ \t]*```", (SKILLS / name / "SKILL.md").read_text(), re.S
    )


def example(name, marker):
    (block,) = [b for b in blocks(name) if marker in b]
    return block


class Issues(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="skill cases ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for tool in ("mkdir", "mktemp", "find", "rm", "jq", "ln"):
            (self.root / tool).symlink_to(shutil.which(tool))

    def shell(self, code, success=True, **values):
        env = dict(
            PATH=str(self.root),
            TMPDIR=str(self.root),
            BASE_REPO="a/b",
            OWNER="a",
            REPO="b",
            NUMBER="17",
            RUN_ID="42",
            **values
        )
        stub = r"""gh() { printf '%s\0' "$@"; }"""
        result = subprocess.run(
            ["/bin/bash", "-c", stub + "\n" + code],
            env=env,
            cwd=self.root,
            capture_output=True,
            text=True,
            timeout=5,
        )
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return result.stdout.rstrip("\0").split("\0")

    def test_syntax(self):
        for skill in (*PLANS, SCAN, RUN):
            for block in blocks(skill):
                subprocess.run(["/bin/bash", "-n", "-c", block], check=True)

    def test_pagination(self):
        for plan in PLANS:
            args = self.shell(example(plan, "api graphql"))
            self.assertIn("--paginate", args)
            (query,) = [a for a in args if a.startswith("query=")]
            self.assertNotIn("\\", query)
            for text in (
                "$endCursor: String",
                "after: $endCursor",
                "pageInfo { hasNextPage endCursor }",
            ):
                self.assertIn(text, query)
            self.assertIn("number=17", args)
            for endpoint in (
                ["comments", "events", "timeline"]
                if plan == "issue-fix-plan"
                else ["comments"]
            ):
                (line,) = [
                    line
                    for line in example(plan, "/" + endpoint + "?").splitlines()
                    if "/" + endpoint + "?" in line
                ]
                self.assertIn("--paginate", self.shell(line))
        for skill, marker in [(SCAN, "/instances?"), (RUN, "/jobs?")]:
            self.assertIn("--paginate", self.shell(example(skill, marker), ATTEMPT="2"))

    def test_filters_and_dismissal(self):
        code = example(SCAN, "filters=(")
        args = self.shell(code, TOOL="A & B", STATE="dismissed", SEVERITY="high")
        for value in (
            "--paginate",
            "GET",
            "tool_name=A & B",
            "state=dismissed",
            "severity=high",
        ):
            self.assertIn(value, args)
        self.assertIn("tool_name=CodeQL", self.shell(code))
        self.assertEqual(self.shell(code, TOOL="all", STATE="all").count("-f"), 1)
        comment = "reviewer's note\n$(printf changed) & *"
        args = self.shell(example(SCAN, "PATCH"), REASON="won't fix", COMMENT=comment)
        self.assertIn("repos/a/b/code-scanning/alerts/17", args)
        self.assertIn("dismissed_reason=won't fix", args)
        self.assertIn("dismissed_comment=" + comment, args)

    def test_run_inputs(self):
        code = example(RUN, "url_re=") + "\n" + 'printf "%s:%s" "$BASE_REPO" "$RUN_ID"'
        url = "https://github.com/org/repo/actions/runs/123"
        for value in (url + "?x=y", "org/repo:123", "org/repo 123", "123"):
            self.assertEqual(
                self.shell(code, input=value, local_repo="org/repo"), ["org/repo:123"]
            )
        for value in (
            "123",
            url + "/wrong",
            "prefix" + url,
            "org/..:123",
            "org/repo:0",
        ):
            self.shell(code, input=value, success=False)

    def test_artifact(self):
        fake = r"""
gh() {
  [[ $1 == run && $2 == download && $3 == 42 && $5 == a/b && $8 == --dir ]] || return 1
  dir="$9/sub folder"
  mkdir -p "$dir"
  printf ': > "$TMPDIR/executed"' > "$dir/reproduce_job.sh"
  case $mode in
    link) ln -s "$dir/reproduce_job.sh" "$dir/failures-summary.md"; return ;;
    duplicate) printf other > "$9/failures-summary.md" ;;
    missing) return 0 ;;
  esac
  printf 'summary' > "$dir/failures-summary.md"
}
"""
        code = fake + example(RUN, "gh run download")
        self.assertEqual(json.loads(self.shell(code, mode="nested")[0]), "summary")
        for mode in ("link", "duplicate", "missing"):
            self.shell(code, mode=mode, success=False)
        self.assertFalse((self.root / "executed").exists())
        self.assertFalse(list(self.root.glob("clippier-debug.*")))


if __name__ == "__main__":
    unittest.main()
