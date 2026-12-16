"""Offline PR skill examples. Run: python3 scripts/tests/skills-pr.py"""

import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

SKILLS = Path(__file__).resolve().parents[2] / "configs/agents/skills"
TARGET = (SKILLS / "_shared/github-target.md").read_text()
ADDRESS = (SKILLS / "pr-address/SKILL.md").read_text()
REVIEW = (SKILLS / "pr-review/SKILL.md").read_text()
DESCRIPTION = (SKILLS / "_shared/pr-description-rules.md").read_text()


def blocks(text):
    return re.findall(r"```bash\n(.*?)\n *```", text, re.S)


def exercise(root):
    env = dict(
        PATH=os.environ["PATH"],
        HOME=str(root),
        LC_ALL="C",
        GIT_ALLOW_PROTOCOL="",
        GIT_CONFIG_NOSYSTEM="1",
        GIT_CONFIG_GLOBAL=os.devnull,
        GIT_PAGER="cat",
        PAGER="cat",
        GIT_TERMINAL_PROMPT="0",
        GIT_CEILING_DIRECTORIES=str(root),
    )

    def shell(script, **values):
        return subprocess.run(
            ["bash", "-eu", "-c", script],
            cwd=root,
            env={**env, **values},
            check=True,
            text=True,
            capture_output=True,
            timeout=10,
        ).stdout

    for doc in [
        TARGET,
        DESCRIPTION,
        *(p.read_text() for p in SKILLS.glob("pr-*/SKILL.md")),
    ]:
        for block in blocks(doc):
            subprocess.run(["bash", "-n"], input=block, text=True, check=True, env=env)

    def arguments(doc, fragment):
        (line,) = [line for line in doc.splitlines() if fragment in line]
        assert line.startswith("GH_PAGER=cat GH_PROMPT_DISABLED=1 gh ")
        return shell(
            'gh() { printf "%s\\n" "$@"; }\n' + line,
            BASE_REPO="owner/base",
            HEAD_REPO="fork/renamed",
            HEAD_SHA="a" * 40,
            PR_NUMBER="42",
            ENCODED_PATH="a%20b",
            FILE_PATH="a & b",
        ).splitlines()

    assert arguments(TARGET, 'gh pr view "$PR_NUMBER"')[:5] == [
        "pr",
        "view",
        "42",
        "-R",
        "owner/base",
    ]
    contents = arguments(TARGET, "gh api -H")
    assert (
        "repos/fork/renamed/contents/a%20b" in contents
        and "ref=" + "a" * 40 in contents
    )
    history = arguments(ADDRESS, "gh api -X GET")
    assert "path=a & b" in history and "sha=" + "a" * 40 in history
    assert TARGET.count("pageInfo { hasNextPage endCursor }") >= 5
    (review,) = [
        json.loads(raw)
        for raw in re.findall(r"```json\n(.*?)\n```", REVIEW, re.S)
        if "addPullRequestReview" in raw
    ]
    (anchor,) = review["variables"]["input"]["threads"]
    assert (anchor["side"], anchor["line"]) == (
        "RIGHT",
        42,
    ) and "position" not in anchor

    # Capture ranges without creating any commits or consulting a real checkout.
    (diff,) = [block for block in blocks(DESCRIPTION) if "diff --stat" in block]
    calls = shell(
        'git() { echo "$*"; }\n' + diff, BASE_SHA="base", HEAD_SHA="tip"
    ).splitlines()
    assert "base..tip" in calls[0] and all("base...tip" in c for c in calls[1:])

    # A prior accepted edit on the very same file must survive an undo.
    source = root / "file.txt"
    source.write_text("already accepted\nbefore\n")
    patch = root / "item two.patch"
    patch.write_text(
        "--- a/file.txt\n+++ b/file.txt\n@@ -1,2 +1,2 @@\n already accepted\n-before\n+after\n"
    )
    apply, undo = [
        block for block in blocks(ADDRESS) if "git --no-pager apply " in block
    ]
    shell(apply, PATCH=str(patch))
    assert source.read_text() == "already accepted\nafter\n"
    shell(undo, PATCH=str(patch))
    assert source.read_text() == "already accepted\nbefore\n"
    source.write_text("concurrent edit\n")
    try:
        shell(undo, PATCH=str(patch))
    except subprocess.CalledProcessError:
        assert source.read_text() == "concurrent edit\n"
    else:
        raise AssertionError("undo accepted a conflicting edit")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="pr fixture ") as tmp:
        exercise(Path(tmp))
    print("PR skill fixtures passed")
