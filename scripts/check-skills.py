#!/usr/bin/env python3
"""Offline checks for the shared skill tree and Bcode's generated overlay."""

from __future__ import annotations

import json
import posixpath
import re
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
MODULE = Path("home/modules/development/bcode.nix")
ID = r"[a-z0-9]+(?:-[a-z0-9]+)*"
FLAGS = ("disable-model-invocation", "disable_model_invocation")


def metadata(text: str, directory: str) -> tuple[str, bool]:
    """Accept the repository's flat, one-field-per-line frontmatter dialect."""
    header = re.match(r"\A---\n(.*?)\n---\n", text, re.S)
    if not header:
        raise ValueError("missing or unterminated frontmatter")
    fields = {}
    for line in header[1].splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        match = re.fullmatch(r"([\w-]+):(?:[ \t]+(.*))?", line)
        if not match:
            raise ValueError("malformed frontmatter field")
        key, value = match.groups("")
        value = value.strip()
        if key in fields:
            raise ValueError(f"duplicate field {key}")
        if key in FLAGS and value not in ("true", "false"):
            raise ValueError(f"{key} must be true or false")
        if key in ("name", "description", "id"):
            if value.startswith('"'):
                value = json.loads(value)
            elif value.startswith("'"):
                if not re.fullmatch(r"'(?:[^']|'')*'", value):
                    raise ValueError(f"malformed {key}")
                value = value[1:-1].replace("''", "'")
            elif (
                value.startswith(("[", "{", "|", ">", "#"))
                or value.lower() in ("null", "~", "true", "false")
                or ": " in value
            ):
                raise ValueError(f"invalid {key} scalar")
            if not value.strip():
                raise ValueError(f"empty {key}")
        fields[key] = value
    if fields.get("name") != directory or not re.fullmatch(ID, directory):
        raise ValueError(f"expected name matching skill directory {directory}")
    if not fields.get("description"):
        raise ValueError("missing description")
    skill_id = fields.get("id", directory)
    if not re.fullmatch(ID, skill_id):
        raise ValueError("invalid skill id")
    return skill_id, any(fields.get(key) == "true" for key in FLAGS)


def advertised(module: str) -> list[str]:
    # Match just the literal source policy, never unrelated ids or commented entries.
    source = re.sub(r"/\*.*?\*/|#[^\n]*", "", module, flags=re.S)
    blocks = re.findall(
        r"\bskills\.prompt\.sources\.user_config\s*=\s*\{([^{}]*)\}\s*;", source
    )
    if len(blocks) != 1 or not re.search(
        r'\badvertise\s*=\s*"allowlist"\s*;', blocks[0]
    ):
        raise ValueError("expected one literal user_config allowlist")
    lists = re.findall(r"\bids\s*=\s*\[([^\]]*)\]\s*;", blocks[0])
    if len(lists) != 1 or not re.fullmatch(rf'(?:\s*"{ID}")+\s*', lists[0]):
        raise ValueError("expected nonempty literal allowlist ids")
    return re.findall(r'"([^"]+)"', lists[0])


def references(text: str):
    fence = None
    for number, line in enumerate(text.splitlines(), 1):
        # Script invocations in fenced examples are real dependencies too.
        for target in re.findall(r"<skill-directory>/([^\s`'\"]+)", line):
            yield number, target
        marker = re.match(r"\s*(`{3,}|~{3,})", line)
        if marker and not fence:
            fence = marker[1]
            continue
        if fence:
            if line.strip().startswith(fence):
                fence = None
            continue
        for target in re.findall(
            r"`((?:\.\.?/|assets/|references/|scripts/)[^`\s]+)`", line
        ):
            yield number, target
        prose = re.sub(r"`[^`]*`", "", line)
        for match in re.finditer(
            r"(?:\]\(\s*|^\s*\[[^]]+\]:\s*)(?:<([^>]+)>|([^\s)]+))", prose
        ):
            target = match[1] or match[2]
            if not re.match(r"(?:[\w+.-]+:|/|#)", target):
                yield number, target


def validate(trees: dict[str, dict[Path, str]], module: str) -> list[str]:
    errors = []
    skills = {}
    directories = {}
    for owner, files in trees.items():
        # Shared skills must also work without the Bcode-only overlay.
        available = files.keys() | trees["agents"].keys()
        for directory in sorted({p.parts[0] for p in files if p.parts[0] != "_shared"}):
            if Path(directory, "SKILL.md") not in files:
                errors.append(f"configs/{owner}/skills/{directory}: missing SKILL.md")
        for path, text in files.items():
            location = f"configs/{owner}/skills/{path}"
            if path.name == "SKILL.md":
                if path.parent in directories:
                    errors.append(
                        f"{location}: directory collision with {directories[path.parent]}"
                    )
                directories[path.parent] = location
                try:
                    key, disabled = metadata(text, path.parent.name)
                    if key in skills:
                        errors.append(
                            f"{location}: duplicate ID {key} with {skills[key][0]}"
                        )
                    skills[key] = location, disabled
                except ValueError as exc:
                    errors.append(f"{location}: {exc}")
            for line, target in references(text):
                name = unquote(re.split(r"[?#]", target)[0])
                dest = Path(posixpath.normpath(str(path.parent / name)))
                if dest not in available and not any(
                    dest in p.parents for p in available
                ):
                    errors.append(
                        f"{location}:{line}: missing relative target {target}"
                    )
    try:
        seen = set()
        for key in advertised(module):
            if key in seen:
                errors.append(f"{MODULE}: duplicate advertisement {key}")
            seen.add(key)
            if key not in skills:
                errors.append(f"{MODULE}: unknown advertised ID {key}")
            elif skills[key][1]:
                errors.append(
                    f"{MODULE}: {key} disables model invocation ({skills[key][0]})"
                )
    except ValueError as exc:
        errors.append(f"{MODULE}: {exc}")
    return errors


def main() -> int:
    trees = {}
    for owner in ("agents", "bcode"):
        root = ROOT / "configs" / owner / "skills"
        files = {}
        for path in sorted(root.rglob("*")):
            if path.is_symlink():
                sys.exit(f"Unexpected symlink: {path}")
            if path.is_file() and not path.name.startswith("."):
                files[path.relative_to(root)] = (
                    path.read_text(encoding="utf-8") if path.suffix == ".md" else ""
                )
        if not files:
            sys.exit(f"Missing or empty skills tree: {root}")
        trees[owner] = files
    errors = validate(trees, (ROOT / MODULE).read_text(encoding="utf-8"))
    if errors:
        print(*errors, sep="\n", file=sys.stderr)
        return 1
    count = sum(p.name == "SKILL.md" for files in trees.values() for p in files)
    print(f"Validated {count} skills and Bcode user_config allowlist.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
