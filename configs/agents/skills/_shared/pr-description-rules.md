# PR Description Shared Instructions

## Gathering Branch Changes

1. From the worktree root, identify the current branch with `git --no-pager branch --show-current`. Stop on detached HEAD. Use the explicit intended base, including a stacked parent, or a locally verified PR base. Otherwise propose the local symbolic remote HEAD (`git --no-pager symbolic-ref refs/remotes/origin/HEAD` for `origin`) and ask for confirmation. Never guess by branch spelling or assume the tracking branch is the PR base. Do not fetch; disclose local ref freshness limitations.
2. Set `BASE_REF` to the verified full local ref. Pin both tips; require one merge base. If refs or history are missing, ambiguous, shallow/incomplete or stale, stop and ask. Report the selected base and SHAs. Exclude uncommitted work.
   ```bash
   BASE_SHA=$(git --no-pager rev-parse --verify --end-of-options "${BASE_REF:?}^{commit}") &&
     HEAD_SHA=$(git --no-pager rev-parse --verify 'HEAD^{commit}') &&
     git --no-pager merge-base --all "$BASE_SHA" "$HEAD_SHA"
   ```
3. Read branch-only history and the merge-base diff. Use the diff as authority for the net changes, not changes introduced only on the base after divergence. For large diffs start with stats and drill into the relevant paths. Include meaningful asset changes but omit binary payloads. If there are no commits or no net changes, say so rather than inventing a description. Check both tips again before output and restart on drift.
   ```bash
   git --no-pager log --oneline "$BASE_SHA..$HEAD_SHA" --
   git --no-pager diff --stat "$BASE_SHA...$HEAD_SHA" --
   git --no-pager diff --no-ext-diff --no-textconv "$BASE_SHA...$HEAD_SHA" --
   ```

## PR Description Format

Output as markdown with this structure:

### Title Line

- Format: `# <type>: <concise descriptive title>`
- Types: `feat`, `fix`, `refactor`, `chore`, `docs`, `test`, `perf`
- Specific to what the branch actually does

### Summary Section

- `## Summary`
- 1-3 sentences describing the high-level change
- Should read like an elevator pitch for the PR

### What Changed Section

- `## What Changed`
- Group changes by logical area, each with a `### Heading`
- Bullet points describing specific, concrete changes
- Name actual files, functions, constants, config keys, endpoints touched
- Multiple logical changes get their own subsection

## Strictly Forbidden

- "Files Touched" sections, line counts, or file lists — GitHub already shows this
- Anything that duplicates what the PR diff view shows (raw file names, addition/deletion counts)
- Including changes that are NOT unique to this branch (from the base branch)
- Generic descriptions — be specific about what was actually changed
- Motivation/reasoning paragraphs — the PR description is the WHAT, conversation/comments are the WHY
