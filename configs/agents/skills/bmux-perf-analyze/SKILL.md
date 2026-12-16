---
name: bmux-perf-analyze
description: Analyze bmux recording performance telemetry and produce actionable troubleshooting guidance. Read-only - prints findings and next steps for you to apply.
allowed-tools: Bash(bmux:*), Bash(jq:*)
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Purpose

Analyze a bmux recording's `bmux.perf` telemetry and convert raw metrics into an
actionable troubleshooting summary. This skill is diagnostics-only: it does not
modify files, change config, toggle runtime settings, or make code edits.

## Prerequisites

- `bmux` is installed and accessible in PATH.
- The target recording exists.
- The recording captures `custom` events (required for perf telemetry).

## Steps

### 1. Run perf analysis in JSON mode

Set `rid` to the confirmed recording ID. Run:

```bash
bmux recording analyze "$rid" --perf --json
```

If the command fails, return the error and stop.

### 2. Extract core signals

Use `jq` to extract the minimum diagnostics surface:

```bash
bmux recording analyze "$rid" --perf --json | jq '{
  total_events, custom_events_captured, perf_events, counters,
  attach_window_counters, hints,
  render: .timings_ms.render_ms_max
}'
```

### 3. Classify bottlenecks

- **Coverage first:** if `custom_events_captured` is false or `perf_events`
  is zero, report the capture limitation and hints. `custom_events` and
  `perf_events` count the same matching events, not validated payloads.
- **Render:** require positive `render.samples` and a numeric `render.p95_ms`.
  Above 16 ms, flag possible render pressure, citing sample count, p95 and
  maximum. Null or empty timing data means unknown, not zero latency.
- **Counters:** bare event names count occurrences; numeric fields can also
  be summed under composite keys. `attach_window_counters` contains the last
  observed values per key. Quote exact keys; do not treat sums as percentiles.
- This report does not establish malformed/drop totals, startup or reconnect
  latency, IPC p95, level mix, time span or individual outliers. Request
  separate evidence rather than inferring those metrics.

### 4. Produce actionable recommendations

Output recommendations in priority order:

1. **Capture quality actions first** (if telemetry quality is weak).
2. **Most likely bottleneck class** with evidence values.
3. **Targeted next checks** tied to observed counters and timings.
4. **Confidence level** (`high`, `medium`, `low`) based on data completeness.

When capture quality is weak, recommend explicit recapture steps as instructions
(not actions to execute), for example:

- ensure recording includes `custom` events
- use a higher perf profile for next capture
- check perf rate limits only if independent evidence indicates drops

### 5. Print a concise troubleshooting report

Use this output structure:

- Recording analyzed
- Data quality summary
- Top bottlenecks (ordered)
- Evidence (coverage, hints, counters and available render percentiles)
- Recommended next actions (numbered)
- Confidence level

Keep the report concise and evidence-backed.

## Rules

- **Read-only only.** Never run mutating actions (no file edits, no config writes, no `bmux perf on/off`, no commits).
- **Evidence-bound conclusions.** Every diagnosis must cite concrete report fields and values.
- **Quality-first triage.** If telemetry quality is insufficient, prioritize recapture guidance before deeper claims.
- **No fabricated details.** If a field is missing or null, say so explicitly.
- **Actionable output.** Recommendations must be specific and directly tied to observed signals.
- **Respect user scope.** Analyze only the recording(s) the user requested.
