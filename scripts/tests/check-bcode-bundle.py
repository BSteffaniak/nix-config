"""Check the built Home Manager skill bundle without activating it."""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUNDLE = Path(sys.argv[1]).resolve(strict=True)
SKILLS = {
    p.parent.name: p
    for owner in ("agents", "bcode")
    for p in (ROOT / "configs" / owner / "skills").glob("*/SKILL.md")
}
assert {p.parent.name for p in BUNDLE.glob("*/SKILL.md")} == SKILLS.keys()
for name, source in SKILLS.items():
    deployed = BUNDLE / name
    # Do not normalize '..' away: a directory symlink can break this read.
    assert (deployed / "../_shared/user-overrides.md").is_file(), name
    original = source.read_text().split("\n---\n", 1)
    header, body = (deployed / "SKILL.md").read_text().split("\n---\n", 1)
    assert body == original[1], name
    assert ("disable-model-invocation: true" in header) == (
        "disable-model-invocation: true" in original[0]
    ), name
    if re.search(r"^allowed-tools: .+", original[0], re.M):
        assert "allowed-tools:" not in header and "mode: ask" in header, name
        assert "shell.run" not in header and "harness.delegate" not in header, name
        if "Read(*)" in original[0]:
            assert "filesystem.read" in header, name
    for resource in source.parent.rglob("*"):
        if resource.is_file() and resource != source:
            assert (
                deployed / resource.relative_to(source.parent)
            ).read_bytes() == resource.read_bytes(), resource
print(f"Checked {len(SKILLS)} deployed manifests, resource paths and tool hints")
