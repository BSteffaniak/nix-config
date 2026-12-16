# Session history by source

Use the session's actual source, not whichever client happens to be on PATH.
For native Bcode history, read [bcode-session-history](../bcode-session-history/SKILL.md)
for command details and response shapes. Do not recursively reload this
contract.
For the original OpenCode record only, use [opencode-session-history](../opencode-session-history/SKILL.md).
Do not substitute another client's history when one is unavailable. Distinguish
imported copies from originals, and avoid counting both.

## Bcode command setup

- For operational reads, take the **absolute canonical executable**, its SHA-256
  and the serving state root from the latest trusted runtime snapshot. Set
  `BCODE_BIN` to that path (a local shell variable, not an assumed environment
  export). Verify the executable and digest, e.g. `shasum -a 256 "$BCODE_BIN"`
  on macOS or `sha256sum "$BCODE_BIN"` on Linux. Never assume bare `bcode`
  resolves to it. On mismatch, missing provenance or an unavailable image,
  stop and request a verified target; don't try alternate installations.
- Preserve `BCODE_SESSION_ID` and export `BCODE_STATE_DIR` equal to the serving
  root. For a single explicit config, export `BCODE_CONFIG` with its absolute
  path on **every** invocation. Keep any selected `--context` and `--profile`
  as global flags before `session`; do not infer these from a model name.
  For layered inputs, changed config or inline overrides, resolve provenance
  before proceeding. Do not print config contents, environment dumps or keys.
- Examples using `"$BCODE_BIN" session …` assume this setup in the **same**
  shell call, including the global flags if selected. Never use an isolated
  test build or disposable state to draw conclusions about a live session.
- Prefer exact IDs and scoped, bounded reads. For a broad work summary,
  stream catalog pages, filter by the requested time window and repository,
  and corroborate with event timestamps. A last-update timestamp alone does
  not establish when work happened. Report incomplete coverage, not absence.
  Minimize disclosure: report relevant outcomes, not raw tool or message bodies.
