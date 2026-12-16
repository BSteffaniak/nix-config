# Temporary resources

Prefer streams when possible. If the task permits temporary writes, create a
private directory per invocation, never a shared predictable filename:

```sh
umask 077
scratch=$(mktemp -d "${TMPDIR:-/tmp}/skill.XXXXXXXX") || exit 1
```

Quote paths. Keep the returned absolute path for later tool calls; variables
and traps do not span calls. Use a separate directory for concurrent workers.
Treat summaries, patches, requests and media as sensitive. Never execute
untrusted downloaded files by default. Clean up only files you created and
remove the empty directory when finished (including on failure). If keeping
an explicitly requested deliverable, report its location instead.
