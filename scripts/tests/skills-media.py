#!/usr/bin/env python3
"""Exercise skill snippets with synthetic inputs only: python3 scripts/tests/skills-media.py."""

import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import tempfile
import unittest

SKILLS = Path(__file__).resolve().parents[2] / "configs/agents/skills"


def blocks(skill, marker):
    text = (SKILLS / skill / "SKILL.md").read_text()
    return [b for b in re.findall(r"```bash\n(.*?)\n```", text, re.S) if marker in b]


class Media(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.env = dict(PATH=os.environ["PATH"], HOME=temp.name, TMPDIR=temp.name)

    def invoke(self, *args, data=""):
        result = subprocess.run(
            args,
            input=data,
            text=True,
            capture_output=True,
            cwd=self.root,
            env=self.env,
            timeout=30,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout.strip(), result.stderr.strip()

    def jq(self, snippet, data):
        # Never run the recording command on the left of the pipe.
        args = shlex.split(snippet.split(" | jq ", 1)[1])
        return self.invoke("jq", *args, data=json.dumps(data))[0]

    def test_recording(self):
        listing, skeleton, stream = blocks("bmux-recording-debug", " | jq ")
        summary = dict(id="test", started_epoch_ms=123, event_count=5, payload_bytes=44)
        self.assertEqual(self.jq(listing, [summary]), "test\t123\t5\t44")
        events = []

        def add(kind, **fields):
            events.append(
                dict(
                    seq=len(events),
                    wall_epoch_ms=456,
                    kind=kind,
                    payload={kind: fields},
                    client_id="client",
                )
            )

        add("request_start", request_id=1, request_kind="poll_events")
        add("request_start", request_id=2, request_kind="split_pane", request_data=[99])
        add("request_done", request_id=2, request_kind="split_pane", response_kind="ok")
        add(
            "request_error",
            request_id=3,
            request_kind="select_context",
            error_code="missing",
        )
        add("server_event", event={"client_attached": {}})
        self.assertEqual(len(self.jq(skeleton, events).splitlines()), 5)
        rows = list(map(json.loads, self.jq(stream, events).splitlines()))
        self.assertEqual([r["seq"] for r in rows], [1, 2, 3, 4])
        self.assertEqual(rows[0]["wall_epoch_ms"], 456)
        self.assertEqual(rows[0]["request_kind"], "split_pane")
        self.assertEqual(rows[1]["request_id"], 2)
        self.assertEqual(rows[1]["response_kind"], "ok")
        self.assertEqual(rows[2]["error_code"], "missing")
        self.assertEqual(rows[3]["event"], ["client_attached"])
        self.assertNotIn("request_data", str(rows))

    def test_perf(self):
        (query,) = blocks("bmux-perf-analyze", " | jq ")
        report = dict(
            total_events=6,
            custom_events_captured=True,
            perf_events=2,
            counters={"attach.window": 2},
            attach_window_counters={"frames": 3},
            hints=[],
            timings_ms={"render_ms_max": {"samples": 3, "p95_ms": 22}},
        )
        for covered in (True, False):
            if not covered:
                report.update(
                    custom_events_captured=False,
                    perf_events=0,
                    timings_ms={},
                    counters={},
                    attach_window_counters={},
                    hints=["no capture"],
                )
            expected = report.copy()
            expected["render"] = expected.pop("timings_ms").get("render_ms_max")
            self.assertEqual(json.loads(self.jq(query, report)), expected)

    def test_video(self):
        (plan,) = blocks("video-analyze", "pass_type =")
        (timing,) = blocks("video-analyze", "frame_num =")
        long_clip = plan.replace("duration = 45.2", "duration = 300")
        self.assertEqual(self.invoke(*shlex.split(long_clip))[0], "2/3 200 600 5")
        self.assertEqual(self.invoke(*shlex.split(timing))[0], "1:32.80")
        (extract,) = blocks("video-analyze", "ffmpeg -nostdin")
        (probe,) = blocks("video-analyze", "frame_0001.jpg")
        for size, expected in [("320x180", "320,180"), ("400x800", "300,600")]:
            self.invoke(
                "ffmpeg",
                "-v",
                "error",
                "-f",
                "lavfi",
                "-i",
                f"color=s={size}:r=5:d=2",
                "-c:v",
                "ffv1",
                f"{size}.mkv",
            )
            script = extract.replace("/path/to/video.mp4", f"{size}.mkv").replace(
                "START=90 DURATION=30", "START=1 DURATION=1"
            )
            self.assertEqual(
                self.invoke("bash", "-ec", script + "\n" + probe)[0], expected
            )
        outputs = list(self.root.glob("video-analyze.*"))
        self.assertEqual(len(outputs), 2)
        for output in outputs:
            self.assertEqual(len(list(output.glob("frame_*.jpg"))), 5)

    def test_clean_nvim(self):
        # Scope :checkhealth to one temporary provider, never the user's plugins.
        module = self.root / "lua/fixture/health.lua"
        module.parent.mkdir(parents=True)
        module.write_text(
            'return {check=function() vim.health.start("fixture"); '
            'vim.health.warn("health-marker") end}'
        )
        snippets = blocks("nvim-diagnose", "nvim_exec2") + blocks(
            "nvim-diagnose", "'checkhealth'"
        )
        self.assertEqual(len(snippets), 3)
        for snippet in snippets:
            args = shlex.split(
                snippet.replace("'checkhealth'", "'checkhealth fixture'")
            )
            self.assertEqual(args.pop(), "2>&1")
            self.assertNotIn("/tmp/", snippet)
            _, stderr = self.invoke(
                "nvim",
                "--clean",
                "--cmd",
                "set runtimepath^=.",
                "-c",
                'echomsg "message-marker"',
                *args[1:],
            )
            if "checkhealth" in snippet:
                self.assertIn("health-marker", stderr)
            else:
                self.assertEqual(stderr.count("message-marker"), 2, stderr)
            self.assertNotIn("Error detected", stderr)


if __name__ == "__main__":
    unittest.main()
