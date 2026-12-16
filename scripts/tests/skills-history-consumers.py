"""Offline checks for skill contracts and the documented OpenCode reader."""

import io
import json
import os
import re
import sqlite3
import tempfile
from contextlib import closing, redirect_stdout
from pathlib import Path
from unittest.mock import patch

skills = Path(__file__).resolve().parents[2] / "configs/agents/skills"
for name in ("work-summary", "self-improve-skill"):
    doc = (skills / name / "SKILL.md").read_text()
    assert f"/skill {name} " in doc
    assert "../_shared/session-history.md" in doc
    assert "sqlite3" not in doc and "opencode.db" not in doc
    examples = re.findall(r"```json\n(.*?)\n```", doc, re.S)
    assert examples
    for example in examples:
        for q in json.loads(example)["questions"]:
            assert q["question"] and not {"default", "multiple"} & q.keys()
            if q.get("options"):
                assert (q["control"], q["selection_mode"]) in {
                    ("radio", "single"),
                    ("checkbox", "multiple"),
                }
    for shell in re.findall(r"```bash\n(.*?)\n```", doc, re.S):
        assert not re.search(r"(?:^|\$\()git (?!--no-pager)", shell, re.M)

reader = (skills / "opencode-session-history/SKILL.md").read_text()
setup, *queries = re.findall(r"```python\n(.*?)\n```", reader, re.S)
with tempfile.TemporaryDirectory() as tmp, patch.dict(
    os.environ, {"HOME": tmp, "XDG_DATA_HOME": tmp + "/data #?"}
):
    db = Path(os.environ["XDG_DATA_HOME"]) / "opencode/opencode.db"
    db.parent.mkdir(parents=True)
    try:
        exec(setup, {})
    except SystemExit:
        pass
    else:
        raise AssertionError("missing database accepted")
    assert not list(db.parent.iterdir())
    with closing(sqlite3.connect(db)) as fixture:
        fixture.executescript(
            """
            CREATE TABLE session(id, title, directory, time_created, time_updated);
            CREATE TABLE message(id, data);
            CREATE TABLE part(id, session_id, message_id, time_created, data);
            INSERT INTO session VALUES ('ses_XXXXX', 'fixture', '/example', 1, 2);
            INSERT INTO message VALUES ('m', '{"role":"user"}');
            INSERT INTO part VALUES ('p','ses_XXXXX','m',1,'{"type":"text","text":"search term"}');
        """
        )
    before = db.read_bytes()
    scope = {}
    exec(setup, scope)
    with closing(scope["conn"]) as conn, redirect_stdout(io.StringIO()) as output:
        for query in queries:
            exec(query, scope)
        assert "user: search term" in output.getvalue()
        conn.execute("PRAGMA query_only = OFF")  # Verify the underlying open mode.
        try:
            conn.execute("DELETE FROM session")
        except sqlite3.OperationalError as error:
            assert "readonly" in str(error)
        else:
            raise AssertionError("writable database")
    assert db.read_bytes() == before and list(db.parent.iterdir()) == [db]
print("History consumer checks passed")
