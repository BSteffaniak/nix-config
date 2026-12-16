# Skill sources and visibility

Work from the confirmed Nix checkout. Resolve the requested name or ID to a
source file before editing; never edit a deployed copy or a store path.

| Source relative to the checkout         | Intended use                       | Managed destination when enabled                                                     |
| --------------------------------------- | ---------------------------------- | ------------------------------------------------------------------------------------ |
| `configs/agents/skills/<name>/SKILL.md` | Portable workflows (default)       | `~/.config/opencode/skills/`, `~/.pi/agent/agent-skills/`, `~/.config/bcode/skills/` |
| `configs/bcode/skills/<name>/SKILL.md`  | Requires Bcode-native capabilities | `~/.config/bcode/skills/`                                                            |
| `configs/pi/skills/<name>/SKILL.md`     | Requires Pi-native capabilities    | `~/.pi/agent/skills/`                                                                |

Check all three roots for matching directories and frontmatter IDs, including
variants. If ambiguous, identify the intended source with the user. Choose a
unique name for new skills; never assume collision precedence or overwrite a
same-named skill. A repository-local skill may be outside this Nix checkout.

Shared references live in `configs/agents/skills/_shared/`. Link them as
`../_shared/user-overrides.md` (for example) from a shared skill. The Bcode
deployment also puts
this directory beside native skills; check the shared source separately when
validating those links before deployment. Keep private assets with their skill.

## Bcode visibility

Installation, explicit invocation and prompt advertisement are separate.
For manual-only skills set `disable-model-invocation: true`; this excludes them
from the model catalog, not from explicit user selection. For model discovery,
omit that flag or set it to false **and** check
`skills.prompt.sources.user_config`
in `home/modules/development/bcode.nix`. With `advertise = "allowlist"`, the
skill ID must be in `ids`. Neither condition overrides the other. Check relevant
overrides and user-source enablement; ranking and prompt limits can still omit
an eligible skill. Absence from a prompt does not prove a missing installation.

Preserve existing visibility unless a change is requested. Report any needed
allowlist change separately; do not broaden discovery as a side effect. New
files must be included in the flake source before rebuilding. Report what was
verified in source separately from deployment or runtime checks.
