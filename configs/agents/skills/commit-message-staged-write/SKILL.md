---
name: commit-message-staged-write
description: Generate a commit message from staged changes only and write it for plain commits with the configured prepare-commit-msg hook.
allowed-tools: Bash(git:*)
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

Follow the [non-interactive Git and GitHub command rules](../_shared/non-interactive-git.md) for every `git` or `gh` invocation. These rules are mandatory even when an example below omits the environment prefix for brevity.

## Purpose

Generate a commit message from currently staged changes ONLY, and write it to
the repo for a plain `git --no-pager commit` via the
`prepare-commit-msg` hook reading `PREPARED_MSG`.

Do not consider unstaged changes.

This requires the configured hook and an empty message source. Explicit
messages, templates, merges and amendments can bypass the file. Report the
write, not guaranteed consumption.

## Steps

Follow the [Gathering Staged Changes](../_shared/commit-rules-staged.md#gathering-staged-changes) steps, then:

4. Compose the commit message following the [Commit Message Rules](../_shared/commit-rules.md#commit-message-rules)
5. Write the message to the normal git prepared message file:
   ```bash
   git_dir=$(git --no-pager rev-parse --git-dir)
   # Write the commit message to:
   # - $git_dir/PREPARED_MSG (for git commit via prepare-commit-msg hook)
   ```
6. Respond tersely that the file was written. Do not display the generated commit message. Do not include extra explanation unless there is an error.
