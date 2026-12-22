#!/usr/bin/env bash
# claude-code.sh - Track the latest Claude Code release from Anthropic
#
# Anthropic publishes Claude Code's native binaries with a per-release
# manifest (version + sha256 per platform) at downloads.claude.ai. nixpkgs'
# claude-code package takes that manifest as an argument, so this script
# writes the latest one to pkgs/claude-code/manifest.json and
# overlays/claude-code.nix passes it in. Nothing is downloaded but the
# manifest; it carries the hashes.
#
# Usage:
#   ./scripts/claude-code.sh check            # Report whether an update is available
#   ./scripts/claude-code.sh update           # Write manifest.json if a new version exists
#   ./scripts/claude-code.sh update <version> # Pin a specific version
#   ./scripts/claude-code.sh update --force   # Rewrite even if the version is unchanged
#
# Requires: curl, jq

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
MANIFEST_FILE="$REPO_ROOT/pkgs/claude-code/manifest.json"
BASE_URL="https://downloads.claude.ai/claude-code-releases"

# Platforms the nixpkgs package supports (node platform-arch keys).
PLATFORMS=(darwin-arm64 linux-arm64 linux-x64)

if [ -t 1 ]; then
	RED='\033[0;31m' GREEN='\033[0;32m' BLUE='\033[0;34m' NC='\033[0m'
else
	RED='' GREEN='' BLUE='' NC=''
fi
info() { echo -e "${BLUE}[info]${NC} $*"; }
ok() { echo -e "${GREEN}[ok]${NC} $*"; }
err() { echo -e "${RED}[error]${NC} $*" >&2; }

for cmd in curl jq; do
	if ! command -v "$cmd" &>/dev/null; then
		err "Required command '$cmd' not found."
		exit 1
	fi
done

usage() {
	sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

current_version() {
	if [ -f "$MANIFEST_FILE" ]; then
		jq -r '.version' "$MANIFEST_FILE"
	else
		echo "none"
	fi
}

latest_version() {
	curl -fsSL "$BASE_URL/latest" || {
		err "Failed to fetch latest version"
		return 1
	}
}

cmd_check() {
	local latest current
	latest="$(latest_version)"
	current="$(current_version)"
	if [ "$latest" = "$current" ]; then
		ok "claude-code is up to date ($current)"
	else
		info "claude-code: $current -> $latest"
		info "Run: ./scripts/claude-code.sh update"
	fi
}

cmd_update() {
	local version="" force=false arg
	for arg in "$@"; do
		case "$arg" in
		--force) force=true ;;
		*) version="$arg" ;;
		esac
	done
	[ -n "$version" ] || version="$(latest_version)"

	local current
	current="$(current_version)"
	if [ "$version" = "$current" ] && [ "$force" != true ]; then
		ok "claude-code is up to date ($current)"
		return 0
	fi

	local manifest platform
	manifest="$(curl -fsSL "$BASE_URL/$version/manifest.zst.json")" || {
		err "Failed to fetch manifest for $version"
		return 1
	}
	if [ "$(jq -r '.version' <<<"$manifest")" != "$version" ]; then
		err "Manifest version does not match requested version $version"
		return 1
	fi
	for platform in "${PLATFORMS[@]}"; do
		if ! jq -e --arg p "$platform" '.platforms[$p] | .binary and (.checksum | test("^[0-9a-f]{64}$"))' >/dev/null <<<"$manifest"; then
			err "Manifest for $version has no valid entry for $platform"
			return 1
		fi
	done

	mkdir -p "$(dirname "$MANIFEST_FILE")"
	jq . <<<"$manifest" >"$MANIFEST_FILE"
	ok "claude-code: $current -> $version"
}

main() {
	case "${1:-}" in
	check) cmd_check ;;
	update)
		shift
		cmd_update "$@"
		;;
	-h | --help | help | "") usage ;;
	*)
		err "Unknown command '$1'"
		usage
		exit 1
		;;
	esac
}

main "$@"
