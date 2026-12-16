---
name: commit-message-staged-bcode-git-write
description: Generate a commit message from staged changes and write it to bcode-git's pending commit message file with minimal tool calls.
allowed-tools: Bash(bash:*), Bash(git:*)
disable-model-invocation: true
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Command execution

**Never invoke bare `git`.** Every Git invocation must include the global
`--no-pager` option before the subcommand: `git --no-pager …`. This applies
inside scripts, command substitutions, pipelines, and compound commands.
Before submitting a shell command, check every Git invocation. Piping output
or expecting short output is not a substitute; pagers can hang until timeout.

Follow the [non-interactive Git and GitHub command rules](../_shared/non-interactive-git.md) for every `git` or `gh` invocation.

## Purpose

Generate a commit message from currently staged changes only and write it to
`BCODE_GIT_COMMIT_MSG` for possible commit panel prefill.

Optimize for a fast, single-turn workflow. In the normal case, gather all Git
context with the bundled script in one tool call, generate the message, and
write it in one more tool call. Do not ask questions or perform separate
inspection calls unless the gathered context is genuinely insufficient.

Prefill uses the first available configured source. A nonblank environment
message takes precedence over the draft by default. Report only the file write;
do not inspect or change the environment or Git UI settings.

## Steps

### 1. Gather context

From the repository being committed, run the bundled script once:

```bash
bash <skill-directory>/scripts/gather-context.sh
```

Resolve `<skill-directory>` as the directory containing this `SKILL.md`.

The script verifies that staged changes exist and prints:

- The Git directory to receive `BCODE_GIT_COMMIT_MSG`
- Recent commit subjects for repository style
- The staged diff stat
- The complete staged diff

On any nonzero exit, report the diagnostic and stop without writing. Never fall
back
to unstaged changes.

### 2. Generate the message

Generate the commit message directly from the script output. Follow the
[Commit Message Rules](../_shared/commit-rules.md#commit-message-rules).

Do not make more tool calls merely to gather the same context in a different
form. Additional inspection is appropriate only when the script output is
insufficient to identify the staged change accurately, such as:

- Tool output was truncated
- The diff primarily contains generated or binary content
- A submodule pointer changed without enough identifying context
- The semantic purpose cannot be inferred from the diff
- Conflicting evidence makes an accurate message uncertain

When more context is required, inspect only the specific staged files or Git
metadata needed to resolve the uncertainty. Ask the user a concise question
only when targeted inspection cannot resolve it.

### 3. Write the message

Using the Git directory printed by the context script, write the generated
message to `<git-directory>/BCODE_GIT_COMMIT_MSG` in one tool call. Preserve
the message exactly: one newline between summary and description, no blank
separator line, and only intentional newlines within the description. Do not
hard-wrap the description to a line length limit.

Do not create a commit, stage files, or alter the index. Invocation of this
skill authorizes replacing only the pending commit message file.

### 4. Report completion

Respond tersely that the bcode-git pending commit message was written. Do not
display the message or add explanation unless an error occurred.

## Rules

- **Staged changes only.** Never inspect, describe, or fall back to unstaged changes.
- **Prefer the two-call fast path.** Normally use one call for context and one call to write the message.
- **Probe only when necessary.** Additional calls must resolve a concrete insufficiency in the gathered context.
- **Avoid normal-path interaction.** Do not ask for confirmation or clarification when the staged diff is sufficient.
- **Do not commit.** Only replace `BCODE_GIT_COMMIT_MSG`; never run `git commit`.
- **Preserve message quality.** Token efficiency must not override the shared commit-message rules or factual accuracy.
- **Fail clearly.** Stop with a concise explanation when outside a repository, when nothing is staged, or when writing fails.
