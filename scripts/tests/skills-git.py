"""Offline Git skill fixtures. Run with python3 scripts/tests/skills-git.py."""

import os
import re
import subprocess
import tempfile
from pathlib import Path

SKILLS = Path(__file__).resolve().parents[2] / "configs/agents/skills"
GATHER = SKILLS / "commit-message-staged-bcode-git-write/scripts/gather-context.sh"
SCOPE = (SKILLS / "_shared/git-scope.md").read_text()
DEFAULT = SCOPE.split("```bash\n", 1)[1].split("```", 1)[0] + "\ndefault_ref"


def exercise(home):
    repo = home / "test repo"
    repo.mkdir()
    env = dict(
        PATH=os.environ["PATH"],
        HOME=str(home),
        LC_ALL="C",
        GIT_CONFIG_NOSYSTEM="1",
        GIT_CONFIG_GLOBAL=os.devnull,
        GIT_TERMINAL_PROMPT="0",
        GIT_ALLOW_PROTOCOL="",
        GIT_CEILING_DIRECTORIES=str(home),
        GIT_PAGER="cat",
        PAGER="cat",
    )

    def run(*args, expected=0, **extra):
        result = subprocess.run(
            args,
            cwd=repo,
            env={**env, **extra},
            capture_output=True,
            text=True,
            timeout=10,
        )
        if result.returncode != expected:
            raise AssertionError((args, result.returncode, result.stderr))
        return result.stdout.rstrip("\n")

    def git(*args, **kwargs):
        return run("git", "--no-pager", *args, **kwargs)

    git("init", "-q", "--template=", "-b", "main")
    git("config", "user.name", "Fixture")
    git("config", "user.email", "fixture@example.invalid")
    run("bash", "-c", DEFAULT, expected=1)
    file = repo / "sample file"
    file.write_text("base\n")
    assert git("ls-files", "--others", "--exclude-standard", "-z") == file.name + "\0"
    run("bash", GATHER, expected=3)
    git("add", "--", file.name)
    assert "(no commits yet)" in run("bash", GATHER)
    git("commit", "-qm", "root")
    assert run("bash", "-c", DEFAULT) == "refs/heads/main"
    assert (
        git(
            "show",
            "--name-only",
            "--format=",
            "--root",
            "--diff-merges=first-parent",
            "HEAD",
        )
        == file.name
    )
    file.write_text("staged\n")
    git("add", "--", file.name)
    file.write_text("unstaged\n")
    context = run("bash", GATHER)
    assert "+staged" in context and "unstaged" not in context
    assert "+unstaged" in git("diff") and git("show", ":" + file.name) == "staged"
    assert git("show", "HEAD:" + file.name) == "base"
    bad = home / "invalid-index"
    bad.write_text("broken")
    assert not run("bash", GATHER, expected=128, GIT_INDEX_FILE=str(bad))
    git("commit", "-qm", "left")
    git("switch", "-q", "-c", "topic", "HEAD~1", "--discard-changes")
    file.write_text("right\n")
    git("add", "--", file.name)
    git("commit", "-qm", "right")
    git("update-ref", "refs/remotes/origin/main", "HEAD")
    assert run("bash", "-c", DEFAULT) == "refs/remotes/origin/main"
    git("update-ref", "refs/remotes/origin/trunk", "main")
    git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/trunk")
    assert run("bash", "-c", DEFAULT) == "refs/remotes/origin/trunk"
    assert "-staged" in git("diff", "main..HEAD")
    assert "-base" in git("diff", "main...HEAD")
    assert git("log", "--format=%s", "main..HEAD") == "right"
    assert git("show", "-s", "--format=%s", "HEAD") == "right"
    git("merge", "--no-edit", "main", expected=1)
    stages = git("ls-files", "-u")
    assert len(stages.splitlines()) == 3 and "<<<<<<<" in file.read_text()
    file.write_text("resolved\n")
    git("diff", "--check")
    assert git("ls-files", "-u") == stages
    assert git("diff", "--name-only", "--diff-filter=U") == file.name
    git("add", "--", file.name)
    assert not git("ls-files", "-u")
    git("diff", "--cached", "--check")
    assert "+resolved" in git("diff", "--cached")
    rule = next(
        line
        for line in (SKILLS / "de-slop/SKILL.md").read_text().splitlines()
        if "vite|next" in line
    ).split("'")[1]
    assert re.search(rule, "app/vite.config.ts") and re.search(rule, "next.config.js")
    assert not re.search(rule, "vite.config.")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="skills-git-") as directory:
        exercise(Path(directory).resolve())
    print("Git skill fixtures passed")
