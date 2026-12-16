---
name: pr-self-review
description: Review your own pull request to find issues and produce a prioritized fix plan without posting GitHub comments.
allowed-tools: Bash(gh:*), Bash(git:*), Read(*)
disable-model-invocation: true
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Command execution

Follow the [non-interactive Git and GitHub command rules](../_shared/non-interactive-git.md) for every `git` or `gh` invocation. These rules are mandatory even when an example below omits the environment prefix for brevity.

## Purpose

Review your own pull request before external review. Analyze the full PR delta,
identify concrete issues and risks, and return a prioritized plan of fixes. This
skill is strictly internal: it never drafts comments and never submits anything
to GitHub.

## Steps

### 1. Determine PR context

Follow the [GitHub target contract](../_shared/github-target.md) for URL, number
and branch discovery, the mandatory PR snapshot and every subsequent read or
mutation. Pin both SHAs and the actual fork. Use verified local objects or
SHA-qualified remote contents, never ambient worktree files. Recheck the
snapshot after evidence collection and immediately before each mutation.

Never clone.

Parse depth:

- `--quick` or "quick self-review" -> quick mode (diff and immediate context)
- `--deep` or no flag -> deep mode (default, full context)

### 2. Gather PR data

Use the [pinned PR commands](../_shared/github-target.md#pin-a-pull-request)
for the diff, complete changed-file list and commit history. Check for drift
and truncation before relying on them.

### 3. Read changed code with context

For each changed file:

- Quick mode: review diff hunks and about 10-15 lines around each hunk.
- Deep mode: read full changed files (or relevant sections for very large files), then read key imports/types and one-hop related callers/callees where needed.

Apply the pinned read rules in Step 1, including to related files.

### 4. Identify findings

Evaluate changes across these categories:

- `bug`
- `security`
- `performance`
- `error-handling`
- `logic`
- `test-gap`
- `maintainability`

Severity levels:

- `blocking`: likely incorrect behavior, data risk, or security risk; must fix before merge
- `suggestion`: meaningful risk reduction or quality improvement; should fix
- `nit`: optional low-impact cleanup

For each finding include:

- severity and category
- evidence (`path:line`)
- why it matters
- minimal fix direction

Only report findings verified against real code context.

### 5. Build a prioritized fix plan

Convert findings into an implementation sequence:

1. blocking fixes first
2. suggestion-level fixes next
3. optional nits last

Each fix item should include:

- target file(s)
- expected code change
- dependency ordering notes
- verification commands (for example `bun run test`, `bun run type-check`, `bun run lint`, or package-scoped equivalents)

### 6. Return structured output

Return results in this order:

- PR context (title, scope, depth, changed-file summary)
- prioritized findings
- prioritized fix plan
- validation checklist

Keep output execution-oriented and internal. Do not draft reviewer comments.

## Rules

- **Never post to GitHub.** Do not create comments, reviews, or thread replies.
- **Read-only self-review workflow.** This skill analyzes and plans; it does not edit code.
- **Review full PR scope.** Analyze all commits and changed files in the PR delta.
- **Evidence is required.** Every non-trivial finding must cite concrete file and line evidence.
- **Do not inflate severity.** Use `blocking` only for genuine merge-stopping risk.
- **Skip style-only noise.** Avoid nits unless they have practical impact.
- **Be actionable.** Every `blocking` and `suggestion` finding must include a concrete fix direction.
- **Be explicit when clean.** If no meaningful issues are found, say so and list areas checked.
