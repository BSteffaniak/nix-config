---
name: pr-description-write
description: Generate a PR title and description for the current branch and write it to a temp file.
allowed-tools: Bash(git:*), Bash(mktemp:*), Write(*)
disable-model-invocation: true
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Command execution

Follow the [non-interactive Git and GitHub command rules](../_shared/non-interactive-git.md) for every `git` or `gh` invocation. These rules are mandatory even when an example below omits the environment prefix for brevity.

## Purpose

Generate a PR title and description for the current branch's changes, and write
it to a temporary file.

## Steps

Follow the [Gathering Branch Changes](../_shared/pr-description-rules.md#gathering-branch-changes) steps, then:

4. Analyze the branch-only commits and diff carefully
5. Compose the PR description following the [PR Description Format](../_shared/pr-description-rules.md#pr-description-format)
6. Allocate a fresh private output directory following [temporary resources](../_shared/temporary-resources.md). Bind its verified absolute path to `RUN_DIR`. Write only the new file below; stop on allocation failure, collision or unsafe path.
   ```bash
   tmpfile="${RUN_DIR:?}/pr-description.md"
   ```
7. Display the description and verified absolute path. Retain this user-facing output for pickup; explain cleanup.

## Rules

Follow the rules in [Strictly Forbidden](../_shared/pr-description-rules.md#strictly-forbidden).
