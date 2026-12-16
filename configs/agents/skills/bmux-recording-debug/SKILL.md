---
name: bmux-recording-debug
description: Investigate bmux terminal recordings to reconstruct user actions and isolate failure points. Interactive — narrows timelines, validates expected event chains, and produces evidence-ready findings.
allowed-tools: Bash(cargo:*), Bash(ls:*), Bash(rg:*), Bash(python3:*), Bash(jq:*), Question(*)
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Purpose

Use bmux recordings to debug behavior regressions by reconstructing what
happened on the timeline, separating signal from polling noise, and validating
whether expected request and server-event chains completed. This skill is
optimized for incident triage and bug reproduction analysis (for example: split
pane -> create window/context -> switch back failure).

## Prerequisites

- Run from the bmux repository root so `cargo run -p bmux_cli -- ...` works.
- The target machine must have access to bmux runtime recordings.

## Steps

### 1. Resolve the recording target

If the user already provided a recording ID, use it directly. Otherwise discover
candidates:

```bash
cargo run -p bmux_cli -- recording list --json
```

Parse and present top candidates by recency and size:

```bash
cargo run -p bmux_cli -- recording list --json | jq -r '.[] | [.id, .started_epoch_ms, .event_count, .payload_bytes] | @tsv'
```

If multiple candidates could match the repro, ask the user which one to inspect
before continuing.

### 2. Build a quick timeline skeleton

Inspect an initial prefix. Set `rid` to the confirmed recording ID.

```bash
cargo run -p bmux_cli -- recording inspect "$rid" --json --limit 400 | jq -c '.[] | {seq, wall_epoch_ms, kind}'
```

Capture the user-expected flow in one line (example: `split pane -> create
context -> reattach -> select previous context`).

Treat this as the expected chain to validate in later steps.

### 3. Find anchor events fast

Native recordings use binary segments. Use `inspect` to decode them, not
`rg` or a line reader on the recording directory. `--limit` selects a prefix,
not a sequence offset. Increase it deliberately if needed; absence in a
prefix is not evidence that a request never completed. The CLI can load the
entire recording even when its output is limited.

### 4. Reduce noise and extract a high-signal stream

Keep request failures and server transitions, omitting raw input, response
bytes and unrelated successful polling. Inspect the event variant names for
anchors like `client_attached` and `client_detached`.

```bash
cargo run -p bmux_cli -- recording inspect "$rid" --json --limit 400 | jq -c '
  .[] | select(.kind == "request_start" or .kind == "request_done" or
                .kind == "request_error" or .kind == "server_event")
  | .payload[.kind] as $p
  | select($p.request_kind != "poll_events" or .kind == "request_error")
  | {seq, wall_epoch_ms, session_id, client_id, pane_id, kind,
     request_id: $p.request_id, request_kind: $p.request_kind,
     response_kind: $p.response_kind, error_code: $p.error_code,
     event: ($p.event | if type == "object" then keys else . end)}'
```

For relevant sequences only, inspect `.payload.server_event.event` for
transition IDs. Do not infer unavailable context IDs from binary fields.

### 5. Validate critical transitions

For each user action, verify the expected request/event chain:

1. `request_start` for the action
2. matching `request_done` (check `response_kind`) or `request_error` (check `error_code`), correlated by `request_id` and client
3. related `server_event` transitions (for context/window changes, especially `client_detached` and `client_attached`)

For context switch issues, confirm whether `select_context` resolves to the
expected session/context IDs and whether attach lifecycle events follow.

When IDs differ from expectation, flag the first diverging sequence as the
likely failure point.

### 6. Produce evidence-ready findings

Report findings in this format:

```text
Recording: <id>
Expected flow: <one-line chain>
Observed anchors:
- <action> at seq <n> ... <result>
- <action> at seq <n> ... <result>
First divergence:
- seq <n>: <why it diverges>
Confidence:
- <high|medium|low> (<short reason>)
Suggested next probe:
- <exact command and why>
```

Include exact sequence numbers and IDs (session/context/client) whenever
available.

### 7. Optional deep-dive loop

If root cause is still unclear, iterate with one focused refinement at a time:

- tighter seq window around divergence
- include `pane_output_raw` only near the suspect window
- compare expected and observed ID transitions side-by-side

After each refinement, restate whether the failure appears client-side request
handling, server state transition, or attach synchronization.

## Rules

- **Confirm the target recording before deep analysis.** If candidate recordings are ambiguous, ask the user to choose one instead of guessing.
- **Filter before interpreting.** Never draw conclusions from raw unfiltered streams dominated by `poll_events`.
- **Anchor every claim to seq numbers.** Findings must cite exact sequence IDs and relevant request/event names.
- **Differentiate expected vs observed chains.** Always state both so the first divergence is explicit.
- **One refinement at a time.** In deep dives, change only one filter/window dimension per iteration to avoid mixed signals.
- **No fabrication.** If an event is missing or unclear, state uncertainty and propose the next concrete probe command.
