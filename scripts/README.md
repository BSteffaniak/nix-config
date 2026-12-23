# Bootstrap Scripts

Helper scripts for creating and managing NixOS/Darwin host configurations.

## Scripts Overview

### `check-skills.py` (Offline skill validation)

From the repository root, using Python 3 (standard library only):

```bash
python3 scripts/check-skills.py
for test in scripts/tests/skills-*.py; do python3 -B "$test" || exit 1; done
# After building the Home Manager bcode/skills source, before switching:
python3 scripts/tests/check-bcode-bundle.py /path/to/built/bcode-skills
```

Checks `configs/agents/skills` independently and `configs/bcode/skills` with
shared files visible, matching the Bcode overlay. Checks flat `SKILL.md`
frontmatter (directory name, description, optional ID and invocation flags),
ID collisions, relative Markdown links, backticked paths and bundled scripts
invoked via `<skill-directory>/`. The literal
`skills.prompt.sources.user_config`
allowlist in `home/modules/development/bcode.nix` must contain unique, known,
model-invocable IDs. Manual-only skills need not be advertised.

This is a source check, not a Nix evaluator or full YAML/Markdown parser. It
exits nonzero on errors. Offline tests use synthetic inputs and temporary
repositories (requires Git, Bash, jq, FFmpeg and Neovim). The bundle check
reads the supplied build output without switching the host or running Bcode.

### `bootstrap.sh` (Main Script)

Interactive bootstrap script that guides you through creating a new host
configuration.

The default path creates a minimal Darwin or standalone Home Manager host:
Zsh and two-way SSH fleet only, with no developer tools, Homebrew, Rosetta, or
personal macOS defaults. It generates metadata too. NixOS still uses custom
setup because boot and hardware configuration are machine-specific. Existing
hosts are never overwritten. See [minimal Mac setup](../docs/local-network-ssh.md#minimal-macs-and-first-time-setup)
for hostname recovery and enrollment.

Use `./bootstrap.sh --custom` for the full questionnaire below. Pass `--custom`
to standalone template generation to retain developer-oriented defaults.

**Features:**

- Auto-detects platform (NixOS/Darwin) and architecture
- Interactive prompts for all configuration options
- Generates complete host configuration (`meta.nix`, `default.nix`, `home.nix`)
- Handles hardware-configuration.nix for NixOS
- Auto-discovered by flake and `rebuild.sh` (no manual edits needed)
- Optional git commit

**Usage:**

```bash
./bootstrap.sh
```

The script will prompt you for:

1. Platform selection (NixOS or Darwin)
2. Architecture (x86_64, aarch64)
3. Hostname and user information
4. Development tools (Rust, Node.js, Go, Python, Java, Zig, Android, DevOps)
5. Editors and shell (Neovim, Fish/Bash/Zsh/Nushell, optional default-shell override, Git config, CLI tools)
6. Platform-specific options:
   - **NixOS**: Desktop environment, hardware support, services
   - **Darwin**: Homebrew, system defaults, applications
7. State version

### `new-host-template.sh` (Template Generator)

Generates `hosts/<host>/home.nix` (user-level) and, for NixOS/Darwin,
`hosts/<host>/default.nix` (system-level) from command-line arguments. Called by
`bootstrap.sh` but can be used standalone. Host identity (hostname, username,
state versions) lives in `meta.nix`, which `bootstrap.sh` writes.

**Usage:**

```bash
./scripts/new-host-template.sh \
  --platform nixos \
  --hostname my-laptop \
  --username myuser \
  --fullname "My Name" \
  --arch x86_64-linux \
  --rust true \
  --nodejs true \
  --go true
```

**Available Options:**

Platform options:

- `--platform` - "nixos", "darwin", or "linux" (standalone home-manager)
- `--hostname` - Host name
- `--username` - Primary user
- `--fullname` - Full name
- `--arch` - Architecture (x86_64-linux, aarch64-linux, x86_64-darwin, aarch64-darwin)

Development tools (written to `home.nix`):

- `--rust`, `--nodejs`, `--go`, `--python`, `--java`, `--zig` - true/false
- `--android`, `--devops`, `--openssl`, `--podman` - true/false
- `--dotnet` and the `--dotnet-*` family - see `bootstrap.sh`

Editors and shell:

- `--neovim`, `--neovim-nightly` - true/false (home.nix)
- `--git`, `--ssh`, `--clitools` - true/false (home.nix)
- `--fish`, `--bash`, `--zsh`, `--nushell` - true/false (login shells; default.nix)
- `--default-shell` - optional host override; one of: `fish`, `bash`, `zsh`, `nushell`

NixOS-specific (default.nix):

- `--desktop`, `--hyprland`, `--waybar`, `--gtk`, `--xserver` - true/false
- `--nvidia`, `--graphics` - true/false
- `--boot`, `--latest-kernel` - true/false
- `--system`, `--networking`, `--security`, `--audio`, `--locale` - true/false
- `--timezone` - Timezone string
- `--docker`, `--docker-data-root` - Docker daemon
- `--observability`, `--minecraft` - true/false

Darwin-specific (default.nix):

- `--homebrew`, `--system-defaults`, `--applications` - true/false
- `--computer-name` - Display name for the computer

### `source-build.sh` (Source Build Hash Manager)

Manages dependency hashes (`npmDepsHash`, `cargoHash`) for source-built Nix
packages. Eliminates the need to manually update hashes when flake inputs
change.

**The problem it solves:** When you run `nix flake update cronstrue` and the
upstream `package-lock.json` or `Cargo.lock` changed, the hardcoded hash in the
overlay becomes stale and the build breaks. This script automates hash
computation so you never have to manually copy hashes from error messages.

**Safety feature:** Each overlay validates the git rev at Nix evaluation time.
If you run `nix flake update` and forget to update hashes, you get a clear
error:

```
error: cronstrue: hash file is stale.
  flake.lock rev: abc1234
  hash file rev:  def5678
Run: ./scripts/source-build.sh update cronstrue
```

**Usage:**

```bash
# Interactive main menu
./scripts/source-build.sh

# Subcommands
./scripts/source-build.sh update                  # Interactive: pick packages
./scripts/source-build.sh update --all            # Non-interactive: update all
./scripts/source-build.sh update cronstrue        # Non-interactive: update one
./scripts/source-build.sh list                    # List packages + stale status
./scripts/source-build.sh check                   # Check for stale hashes (dry run)
./scripts/source-build.sh add                     # Interactive wizard
./scripts/source-build.sh remove                  # Interactive remove
./scripts/source-build.sh remove <name>           # Non-interactive remove
```

**Supported build systems:**

- **npm** (`npmDepsHash`): Uses `prefetch-npm-deps` for fast, single-download hash computation
- **Rust** (`cargoHash`): Uses `fetchCargoVendoredDeps` with automatic hash extraction. Downloads cargo dependencies once; they're cached for the real build

**Auto-discovery:** Simple source-built packages (Rust `buildRustPackage` with
no custom build steps) are **automatically discovered** from
`pkgs/source-builds/configs/*.json`. No manual Nix file edits are needed —
just create a config JSON, compute the hash, and the package appears in `pkgs`.

**Adding a new simple source-built package:**

```bash
# 1. Add flake input to flake.nix (the only Nix file edit needed)
#    my-tool-src = { url = "github:someone/my-tool"; flake = false; };

# 2. Create config JSON
cat > pkgs/source-builds/configs/my-tool.json << 'EOF'
{
    "flakeInput": "my-tool-src",
    "buildSystem": "rust",
    "pname": "my-tool",
    "hashField": "cargoHash"
}
EOF

# 3. Lock the input and compute hash
nix flake lock
./scripts/source-build.sh update my-tool

# 4. Use pkgs.my-tool in your host config — done!
```

**Config JSON fields:**

| Field             | Required | Description                                                                  |
| ----------------- | -------- | ---------------------------------------------------------------------------- |
| `flakeInput`      | Yes      | Name of the flake input in `flake.nix`                                       |
| `buildSystem`     | Yes      | `"rust"` or `"npm"`                                                          |
| `pname`           | Yes      | Package attribute name in `pkgs`                                             |
| `hashField`       | Yes      | `"cargoHash"` or `"npmDepsHash"`                                             |
| `doCheck`         | No       | Run tests? Default: `true`                                                   |
| `cargoBuildFlags` | No       | Array of extra cargo flags, e.g. `["--package", "my-bin"]`                   |
| `cargoLockFile`   | No       | Path to repo-managed lockfile for repos without `Cargo.lock`                 |
| `complex`         | No       | Set to `true` to skip auto-discovery (use a standalone overlay file instead) |

**Complex builds:** Packages that need custom toolchains, build phases,
`nativeBuildInputs`, etc. should set `"complex": true` in their config and use a
standalone overlay file in `overlays/`. See `overlays/cronstrue.nix` for an
example.

**Directory structure:**

```
pkgs/source-builds/
  configs/              # Per-package config (committed)
    my-tool.json        # { flakeInput, buildSystem, pname, hashField, ... }
  hashes/               # Auto-generated hash data (committed)
    my-tool.json        # { rev, cargoHash }
```

**Important:** The `hashes/` directory contains pinned dependency hashes that
Nix reads at evaluation time. These files must be committed to git so all
machines use the same hashes.

For packages with a separate Cargo workspace, `additionalCargoLocks` maps extra
hash fields to lockfile paths within the pinned source. For example, bmux maps
`guestCargoHash` to `packages/mermaid-render/guest/Cargo.lock.in`. Updating bmux
fetches and validates both dependency sets before writing either hash, even if
the revision is unchanged but an additional hash is missing. These downloaded
sources live only in the Nix store, never in this repository.

Packages whose build scripts would fetch or build extra inputs over the network
list **providers** (`"providers": [...]`, see
`pkgs/source-builds/providers/default.nix`). Providers can pin extra hashes
(`hashFields`); `update` discovers them, computes them in the provider's
declared order, validates each by building it, and writes them next to the
cargo hash, again even when only a hash is missing. For example, packages that
embed BMUX's Mermaid renderer list `bmux-mermaid-guest`, which records
`mermaidGuestCargoHash`; the guest is built from the renderer crate the package
itself vendors, so the `bmux-src`, `bcode-src`, and `bcode-git-src` pins never
need to agree. bcode also records `xrayWebNpmDepsHash` and the
`wasm-bindgen-cli` hashes for its browser TUI.

For Rust repos that do not commit a `Cargo.lock`, set `cargoLockFile` in the
package config and point it to a lock file in this repo (for example
`pkgs/source-builds/locks/<name>-Cargo.lock`).

**Typical workflow after updating flake inputs:**

```bash
nix flake update                           # Update all flake inputs
./scripts/source-build.sh check            # See what's stale
./scripts/source-build.sh update --all     # Fix all stale hashes
# Commit the updated hashes/ files
```

**Network cost:** Dependencies are downloaded exactly once during hash
computation. The subsequent Nix build finds them cached in the store. No
double-downloads.

### `clean.sh` (Nix Store Cleanup Helper)

Runs common Nix cleanup commands so you do not need to remember them.

**What it does:**

- Cleans old user generations with `nix-collect-garbage`
- Optionally cleans system generations with `sudo nix-collect-garbage`
- Optionally optimizes the store with `sudo nix-store --optimise`

**Default behavior:**

- Deletes generations older than `14d`
- Runs both user and system cleanup (if `sudo` is available)

**Usage:**

```bash
./scripts/clean.sh
./scripts/clean.sh --older-than 30d
./scripts/clean.sh --delete-all-old
./scripts/clean.sh --delete-all-old --no-sudo
```

**Options:**

- `-o, --older-than <duration>` - Delete generations older than a duration (default: `14d`)
- `-d, --delete-all-old` - Aggressive cleanup (equivalent to `nix-collect-garbage -d`)
- `--no-sudo` - Skip system cleanup and store optimization
- `-y, --yes` - Skip confirmation prompt
- `-h, --help` - Show help text

### `antigravity-cli.sh` (Antigravity CLI Version Tracker)

Google publishes the Antigravity CLI (`agy`) outside GitHub, via per-platform
JSON manifests (`version`, `url`, `sha512`) served by its auto-updater. This
script reads those manifests and writes `pkgs/antigravity-cli/version.json`,
which `overlays/antigravity-cli.nix` uses to override the nixpkgs-unstable
package's version and source. No files are downloaded; the manifests carry the
hashes. It refuses to write if platforms disagree on the version (mid-rollout).

```bash
./scripts/antigravity-cli.sh check            # Is a newer version available?
./scripts/antigravity-cli.sh update           # Write version.json if so
./scripts/antigravity-cli.sh update --force   # Rewrite even if unchanged
```

### `claude-code.sh` (Claude Code Version Tracker)

Anthropic publishes Claude Code's native binaries with a per-release manifest
(version and sha256 per platform) at `downloads.claude.ai`. nixpkgs'
`claude-code` package accepts that manifest as an argument, so this script
writes the latest one to `pkgs/claude-code/manifest.json` and
`overlays/claude-code.nix` passes it to the package from the
`nixpkgs-claude-code` pin. Only the manifest is downloaded.

```bash
./scripts/claude-code.sh check              # Is a newer version available?
./scripts/claude-code.sh update             # Write manifest.json if so
./scripts/claude-code.sh update 2.1.355     # Pin a specific version
./scripts/claude-code.sh update --force     # Rewrite even if unchanged
```

To pick up packaging changes (wrapper, runtime deps) from nixpkgs, run
`nix flake update nixpkgs-claude-code`.

### `update-all.sh` (Unified Update Helper)

Runs all update steps in one command so you do not need to remember each script.

**Default order:**

1. `nix flake update`
2. `./scripts/source-build.sh update --all`
3. `./scripts/github-release.sh update --all`
4. `./scripts/antigravity-cli.sh update`
5. `./scripts/claude-code.sh update`

If any step fails, the script exits immediately so you can fix the issue before
continuing.

**Usage:**

```bash
./scripts/update-all.sh
./scripts/update-all.sh --yes
./scripts/update-all.sh --no-github
```

**Options:**

- `--no-flake` - Skip flake input updates
- `--no-source` - Skip source-build hash updates
- `--no-antigravity` - Skip the Antigravity CLI update
- `--no-claude-code` - Skip the Claude Code update
- `--no-github` - Skip GitHub release updates
- `-y, --yes` - Skip confirmation prompt
- `-h, --help` - Show help text

At the end it prints `git status --short` so you can immediately see what
changed.

### `detect-hardware.sh` (Hardware Detection)

NixOS-only script that detects hardware and suggests appropriate configuration
options.

**Features:**

- Detects CPU (AMD/Intel) and suggests microcode updates
- Detects GPU (NVIDIA/AMD/Intel) and suggests drivers
- Detects audio hardware
- Detects network interfaces and WiFi
- Detects Bluetooth
- Detects storage type (NVMe, SSD)
- Detects virtualization (KVM, VMware, VirtualBox)
- Detects laptop touchpad
- Provides configuration snippet suggestions

**Usage:**

```bash
./scripts/detect-hardware.sh
```

Run this before bootstrapping a NixOS host to get hardware-specific
recommendations.

### `check-all-hosts.sh` (Evaluation Regression Gate)

Evaluates the toplevel derivation of every host discovered from
`hosts/*/meta.nix` and compares against a saved baseline. Use it to prove a
refactor changed nothing, or to see exactly which hosts a change affects.

```bash
./scripts/check-all-hosts.sh save      # write .host-drvs.baseline (gitignored)
# ...make changes...
./scripts/check-all-hosts.sh compare   # exit 1 and print the differing hosts
./scripts/check-all-hosts.sh eval      # just print current drvPaths
```

When hosts differ, inspect with `nix-diff <old-drv> <new-drv>` (available in the
dev shell). Evaluation uses `path:` so untracked files are picked up without
staging. `nix flake check` exposes the same set of toplevels via the `checks`
output.

### `check-bcode-git-config.sh` (bcode git Settings Check)

Validates `configs/bcode-git/config.toml` against the settings schema of a
`bcode-git` binary. The standalone Home Manager module installs this config at
`~/.config/bcode-git/config.toml`; the Bcode module also nests it into
`bcode.toml`.
Use the installed binary, or pass an explicit build:

```bash
./scripts/check-bcode-git-config.sh
./scripts/check-bcode-git-config.sh ~/GitHub/bcode/target/release/bcode-git
BCODE_GIT=... ./scripts/check-bcode-git-config.sh
```

Bcode and standalone Bcode Git use independent source pins and dependency
hashes:

```bash
./scripts/source-build.sh update bcode --refresh
./scripts/source-build.sh update bcode-git --refresh
```

The file is checked in isolation (no user, repository or environment
configuration);
problems are printed with their key and the script exits non-zero. TOML syntax
errors
also fail Nix evaluation, since the module reads the file with
`builtins.fromTOML`.

### `check-bdata-config.sh` (bdata Settings Check)

Validates `configs/bdata/config.toml` with `bdata config check`. The bdata Home
Manager module installs this config at `~/.config/bdata/config.toml` (bdata
writes `connections.toml` and `snippets.toml` itself, so those stay unmanaged).
bdata isn't packaged here yet, so pass a build from the bdata checkout:

```bash
./scripts/check-bdata-config.sh ~/GitHub/bdata/target/nix/<toolchain>/debug/bdata
BDATA=... ./scripts/check-bdata-config.sh
```

The file is checked in isolation (no user, project or environment
configuration); problems are printed and the script exits non-zero. TOML syntax
errors also fail Nix evaluation, since the module reads the file with
`builtins.fromTOML`.

### `github-release.sh` (GitHub Release Manager)

Manages pre-built binary packages from GitHub releases. Supports both
interactive and non-interactive modes.

This script handles the full lifecycle: adding new projects, updating versions,
listing status, and removing projects. It works with the auto-discovery overlay
system in `overlays/github-releases.nix` — adding a new project only requires
creating a config JSON file (no Nix file edits).

**Usage:**

```bash
# Interactive main menu
./scripts/github-release.sh

# Subcommands
./scripts/github-release.sh update                    # Interactive: pick projects to update
./scripts/github-release.sh update --all              # Non-interactive: update all
./scripts/github-release.sh update opencode           # Non-interactive: update one
./scripts/github-release.sh add                       # Interactive: wizard to add new project
./scripts/github-release.sh add --non-interactive \   # Non-interactive: create from args
    --owner org --repo tool --pname tool-dev
./scripts/github-release.sh remove                    # Interactive: pick project to remove
./scripts/github-release.sh remove some-tool          # Non-interactive: remove by name
./scripts/github-release.sh list                      # List all configured projects
./scripts/github-release.sh check                     # Check all for updates (dry run)
```

**Interactive `add` wizard:**

1. Prompts for GitHub `owner/repo`
2. Fetches the latest release and displays available assets
3. Prompts for Nix package name, binary name, installed binary name
4. Auto-detects version prefix stripping (e.g., `v` from `v1.2.3`)
5. Auto-detects platform-to-asset mapping from asset filenames (linux/darwin, x64/arm64)
6. Prompts for license and description
7. Writes the config JSON and fetches version data automatically

**Non-interactive `add`:**

```bash
./scripts/github-release.sh add --non-interactive \
    --owner junegunn \
    --repo fzf \
    --pname fzf-bleeding \
    --binary-name fzf \
    --installed-binary-name fzf-bleeding \
    --strip-prefix v \
    --license mit \
    --description "Fuzzy finder (latest from GitHub releases)"
```

Platform asset names can be specified explicitly or auto-detected:

```bash
# Explicit platform mapping
./scripts/github-release.sh add --non-interactive \
    --owner user --repo tool --pname tool-dev \
    --x86_64-linux "tool-linux-amd64.tar.gz" \
    --aarch64-darwin "tool-darwin-arm64.zip"

# Or omit platform flags for auto-detection from release assets
./scripts/github-release.sh add --non-interactive \
    --owner user --repo tool --pname tool-dev
```

**Directory structure:**

```
pkgs/github-releases/
  configs/           # Per-project config (written once, committed)
    opencode.json    # Repo, asset mapping, binary names, metadata
  versions/          # Auto-generated version data (committed)
    opencode.json    # URLs, sha256 hashes, version number
  mk-github-release.nix  # Shared Nix builder function
```

**Important:** The `versions/` directory contains pinned version data that Nix
reads at evaluation time. These files must be committed to git so that all
machines see the same versions.

**Install modes:** The per-project config supports an optional `installMode`
field:

- `"binary"` (default) — copies only the single binary into `$out/bin`. Use for self-contained binaries.
- `"directory"` — copies the entire archive's top-level directory into `$out/libexec/<pname>/` and installs a wrapper script at `$out/bin/<installedBinaryName>` that execs the binary. Use when the binary expects sibling files next to it (e.g. `pi` requires `package.json` alongside the executable).

**Asset formats:** The optional `format` field says what each release asset is:

- `"archive"` (default) — a `.tar.gz` or `.zip` containing the binary.
- `"executable"` — the asset itself is the binary (e.g. `boat-darwin-arm64`). `add` sets this when none of the chosen assets has an archive extension.

**Release selection:** By default, updates use GitHub's latest stable release.
Set `releaseTagPattern` to a regular expression to select the newest published,
non-draft matching release from the latest 100 releases (including prereleases).
Asset names in `platforms` may contain `{version}`, expanded after
`stripVersionPrefix` is applied.

Set `latestReleaseUrl` when a repository mixes release channels or publishes so
often that neither option finds the right release. It is the vendor's own
download URL, which must redirect to a release asset of the configured
repository; the update pins that release's tag. It takes precedence over
`releaseTagPattern`.

**T3 Code nightly:** `myConfig.tools.ai.t3code.enable` installs the pinned CLI
and browser UI (`t3`), not the Electron desktop app. Run `t3` to open the UI,
or `t3 serve` for a foreground server without opening a browser. Update the
shared pin with `./scripts/github-release.sh update t3code`, then rebuild each
host. Use Nix for updates rather than `t3 update`; no background service is
enabled automatically. The selected nightly includes orchestration v2.

**Hash resolution:** The script uses the GitHub API `digest` field (sha256) when
available for fast hash lookups. Falls back to `nix-prefetch-url` for repos that
don't provide digests.

## Workflow Examples

### New NixOS Desktop

```bash
# 1. Detect hardware (optional but recommended)
./scripts/detect-hardware.sh

# 2. Run bootstrap
./bootstrap.sh
# - Select NixOS
# - Enable desktop, Hyprland, etc.
# - Enable NVIDIA if detected
# - Enable development tools as needed

# 3. Test and apply (host is auto-discovered from meta.nix)
sudo nixos-rebuild build --flake .#new-hostname
./rebuild.sh
```

### New Darwin (macOS) Laptop

```bash
# 1. Run bootstrap
./bootstrap.sh
# - Select Darwin
# - Choose architecture (Apple Silicon vs Intel)
# - Enable development tools
# - Enable Homebrew and system defaults

# 2. Test and apply (host is auto-discovered from meta.nix)
darwin-rebuild build --flake .#new-hostname
./rebuild.sh
```

### Programmatic Host Creation

```bash
# Create a minimal server configuration
./scripts/new-host-template.sh \
  --platform nixos \
  --hostname server-01 \
  --username admin \
  --fullname "Admin User" \
  --arch x86_64-linux \
  --rust false \
  --nodejs false \
  --go true \
  --desktop false \
  --boot true \
  --system true \
  --networking true \
  --ssh true \
  --docker true

# Then write hosts/server-01/meta.nix (see docs/hosts.md) -- the host is
# auto-discovered from it; no flake or rebuild.sh edits needed.
```

## Notes

- Hosts are **auto-discovered** from `hosts/*/meta.nix`. No manual edits to `flake.nix` or `rebuild.sh` are needed when adding a new host.
- For NixOS, make sure to generate or copy `hardware-configuration.nix` - the bootstrap script will help with this.
- Always test your configuration with `build` before applying with `switch`.
- The scripts preserve your existing hosts and configurations - they only add new ones.
- State versions live in `meta.nix` (`stateVersion`, `homeStateVersion`) and should match the release at the time of first install.

## Troubleshooting

**"nixos-generate-config not found"**

- This command is only available on NixOS systems
- If bootstrapping from another system, you'll need to copy hardware-configuration.nix manually after installation

**"Configuration build failed"**

- Check that `hosts/<name>/meta.nix` exists and has correct `type`, `system`, `hostname`, and `username` values
- Verify all referenced modules exist
- Check syntax of generated configuration
