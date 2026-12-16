# Agent capabilities

Use the active tool schemas, not the names in another client's examples.
In Bcode, Read/Write/Edit are
`filesystem.read`/`filesystem.write`/`filesystem.edit`,
Glob/Grep are `filesystem.find`/`filesystem.grep`, and Bash is `shell.run`.
Use the runtime's actual file and shell boundaries. A missing tool is not a
reason to bypass permissions. For independent work use native delegation when
available and authorized; otherwise inspect sequentially. Do not invent a Task
agent, model or profile.

Use `question` with `questions`, `question`, `options` and `selection_mode`
(`single` or `multiple`). State suggested choices in prose; don't promise
preselection. If no structured question is available, ask in plain text.

The Bcode Nix export maps whole-tool hints in shared manifests to native
names. Command patterns cannot safely be mapped to unrestricted `shell.run`;
these and other unmatched operations remain subject to approval. A skill is
never an authorization to expand the agent's permissions.

## Formatting changed files

When formatting is in scope, use plain `clippier fmt` from the repository
root in personal projects and repositories using Clippier. It already selects
changed files, including staged and untracked files. Inspect the selection for
unrelated work first; in parallel workflows have the coordinator format once
after integration. Use `clippier fmt --check` for permitted read-only checks.
Use the project's development shell if required tools are missing. Report
skipped formatters rather than claiming coverage. In other repositories,
follow their documented formatter. This does not authorize edits in a
read-only workflow or replace an exact CI reproduction command.
