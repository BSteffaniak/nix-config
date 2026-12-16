"""Exercise the skill's jq filters offline; never execute shell examples."""

import json
import re
import subprocess
import unittest
from pathlib import Path


SKILL = (
    Path(__file__).resolve().parents[2]
    / "configs/agents/skills/bcode-session-history/SKILL.md"
)
FILTERS = dict(
    re.findall(r"^\| ([^|]+) \| [^|]+ \| `(.+)` \|$", SKILL.read_text(), re.M)
)
ROWS = [dict(id=str(i), name=None, working_directory="/demo") for i in range(12)]
STATUS = dict(
    catalog_status={"degraded": "offline"},
    catalog_revision=4,
    catalog_sources=[{"source_id": "demo", "status": "loading"}],
)


def project(scope, *records):
    stream = "\n".join(map(json.dumps, records))
    result = subprocess.run(
        ["jq", "-c", FILTERS[scope].replace(r"\|", "|")],
        input=stream,
        text=True,
        capture_output=True,
        check=True,
    )
    return [json.loads(line) for line in result.stdout.splitlines()]


class SessionDiscovery(unittest.TestCase):
    def test_cwd_array(self):
        self.assertEqual(project("cwd, default or explicit", ROWS), ROWS[:10])
        self.assertEqual(project("cwd, default or explicit", []), [])

    def test_cwd_snapshot(self):
        snapshot = dict(STATUS, schema_version=1, sessions=ROWS)
        self.assertEqual(
            project("cwd with status", snapshot),
            [dict(STATUS, ids=[row["id"] for row in ROWS[:10]])],
        )

    def test_global_summaries(self):
        self.assertEqual(project("All directories", *ROWS), ROWS)
        self.assertEqual(project("All directories"), [])

    def test_global_pages_preserve_empty_degraded_page_and_cursor(self):
        first = dict(STATUS, next_cursor={"opaque": 1}, unclassified_origin_count=2)
        last = dict(STATUS, next_cursor=None, unclassified_origin_count=0)
        pages = [dict(first, sessions=[]), dict(last, sessions=ROWS[:1])]
        self.assertEqual(
            project("All directories with status", *pages),
            [dict(first, ids=[]), dict(last, ids=["0"])],
        )


if __name__ == "__main__":
    unittest.main()
