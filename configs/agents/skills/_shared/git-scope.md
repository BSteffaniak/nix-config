# Git scope

Use the [non-interactive rules](non-interactive-git.md). Work from the repository root.
Resolve each revision separately with `git --no-pager rev-parse --verify
--end-of-options "${ref}^{commit}"`.
Use verified IDs for A, B and C below; stop on missing or ambiguous input. Never
interpolate raw user arguments into shell commands.

## Default branch

Keep the full remote ref, even when a local branch has the same name. Run in
Bash:

```bash
default_ref() {
    local ref
    if ref=$(git --no-pager symbolic-ref -q refs/remotes/origin/HEAD); then
        git --no-pager rev-parse --verify --quiet "${ref}^{commit}" >/dev/null || return 1
        printf '%s\n' "$ref"
        return 0
    fi
    for ref in refs/remotes/origin/main refs/remotes/origin/master refs/heads/main refs/heads/master; do
        if git --no-pager rev-parse --verify --quiet "${ref}^{commit}" >/dev/null; then
            printf '%s\n' "$ref"
            return 0
        fi
    done
    return 1
}
```

Capture `base=$(default_ref)` and check its status. Ask for the base on failure
or if the fallback is ambiguous. Do not fetch to guess.

## Diff, context and intent

Run the selected command separately with `--stat`, `--name-only`, and `-U5`
before revisions. For a single commit use `show` for all three, not a diff
against the working tree. Read both sides at the indicated snapshots, including
related code. Use the old path for deletions and renames.

| Scope    | Patch                                                               | Before → after                        | Intent                                          |
| -------- | ------------------------------------------------------------------- | ------------------------------------- | ----------------------------------------------- |
| Staged   | `git --no-pager diff --cached`                                      | HEAD (empty on unborn branch) → index | none                                            |
| Unstaged | `git --no-pager diff`                                               | index → worktree                      | none                                            |
| Commit C | `git --no-pager show --format= --root --diff-merges=first-parent C` | first parent (empty for root) → C     | `git --no-pager show -s --format='%h %s%n%b' C` |
| A..B     | `git --no-pager diff A..B`                                          | A → B                                 | `git --no-pager log --format='%h %s%n%b' A..B`  |
| A...B    | `git --no-pager diff A...B`                                         | merge base → B                        | `git --no-pager log --format='%h %s%n%b' A..B`  |

- Current/named branch: default base...branch tip. Last N: HEAD~N...HEAD
  (first-parent distance; verify depth). For three dots verify a single base
  with `git --no-pager merge-base --all A B`. Three-dot log would include both
  sides; two-dot log describes B-only history, not changes unique to A.
- Combined uncommitted: inspect staged and unstaged separately, even if they
  cancel out. For working changes inventory `git --no-pager ls-files --others --exclude-standard -z`;
  report untracked paths separately and only inspect contents in scope.
- Use `git --no-pager show ":$path"` for index blobs and
  `git --no-pager show "$oid:$path"` for committed blobs. Only read local files
  directly for the worktree side. For PRs use the reviewed base/head revisions
  and PR metadata, not unrelated local files. Report unavailable context.
- Before any approved edits, verify the target checkout and compare the current
  file to the reviewed version. Stop on drift or unrelated overlapping edits;
  never silently switch branches, stage changes or overwrite local work.
