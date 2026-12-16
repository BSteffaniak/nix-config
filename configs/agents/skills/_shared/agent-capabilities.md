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
