# OpenAI Model Aliases for Pi

Maps Pi-visible OpenAI model aliases to the raw OpenAI API request shape.

Currently:

- `gpt-5.5-fast` sends `model: "gpt-5.5"` with `service_tier: "priority"`.
- `openai-codex/gpt-6-astra` and `openai-codex/gpt-6.3-astra` always request
  `service_tier: "priority"` (Astra Fast); Pi still displays the plain model name.
  `gpt-6.3-astra` is added to the built-in `openai-codex` provider by
  `configs/pi/models.json` until Pi ships it.

This matches OpenCode's `models.dev` experimental mode behavior for
`gpt-5.5-fast`.
