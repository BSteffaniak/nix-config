# Completion aid

Use in conversation/context when useful, not as a persisted checklist or report
schema. Start with the user's original and refined outcomes and explicit scope
changes, not the last assignments or a green test suite.

## Inspect before calling it complete

- Does the actual target deliver each requested outcome? Inspect current source,
  dependent wiring, and the representative product path. Source-ready reports,
  compilation, mocks, or screenshots alone do not prove product acceptance.
- Does the evidence distinguish the intended behavior from relevant negative
  controls, such as typing versus paste, multiple choices, or normal startup?
  Keep measured results separate from source concerns and unverified claims.
  Fake-provider checks do not prove LLM decisions or skill quality.
- Were concrete findings verified against the current coherent source? Are
  required formatting, lint, tests, architecture/plugin checks, and product
  acceptance covered as applicable? State exact commands/results and unavailable
  checks; relevant later edits may require revalidation.
- Has a fresh `harness.wait` or `harness.result` on every child (status,
  `latest_result`, pending approvals/questions) accounted for active writers,
  commands, queued turns, and ownership transfers? Reconcile against
  `harness.context` so no child is missed. Interrupt requests, `settled` status,
  and worker reports alone do not establish acceptance.
- Re-read the user's latest request verbatim. Does the ledger cover every
  outcome in it, including follow-on clauses ("then continue with the rest
  of the plan")? Reconcile the ledger against every plan, lane, and closeout
  document the project has, not only the one you were last working from.
- Does `harness.ledger` match reality: every delivered item has evidence, and
  every blocked item names its exact blocker?
- Does each delivered item's evidence show the user's requested outcome
  itself, with no concession of a remaining gap? Is the ledger at least as
  granular as the plan's assignments? Does each blocked item cover only the
  blocked part, with an external cause rather than your own load or a
  schedule you control?
- Would you honestly answer "yes, everything is done" if the user asked right
  now? If not, update the ledger to match that answer and continue.
- Walk the outcome ledger item by item. Is any item not started, in progress,
  or only planned (written into a plan or closeout document but not built)?
  If it is actionable, continue it now; a plan is not completion, and a
  passing validation matrix proves only what was built.
- Is the ready queue empty because its items were delivered, or only because
  it was never refilled? Does `harness.queue` show blocked tasks or a paused
  dispatch? Are background jobs still running (`shell.job`)? Split any
  remaining ledger item into lanes and enqueue or delegate them before
  considering a stop.
- Are all lane worktrees integrated or deliberately removed, and is any
  leftover worktree reported with its reason?
- Is useful authorized work still actionable? Continue it. Review the acceptance
  scenario before adding workers; do not create generic polish work or silently
  narrow the goal to match what was delivered.

## Honest stopping

Successful completion means requested outcomes are supported by evidence and
relevant work has settled, not merely that workers finished their assignments.
Summarize outcomes, actual validation, and limitations in the session.

When an external dependency blocks remaining work, first finish other safe work,
then name the unmet outcome, exact blocker, and next action or authority needed.
When stopped, interrupted, or failed, preserve work and report known live-work
and ownership disposition plus reconciliation steps. Do not claim success,
transfer ownership prematurely, retry ambiguous effects, or promise automatic
restart. No separate orchestration document is needed.
