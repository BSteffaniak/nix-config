# Local-network SSH

Hosts use their `hosts/<name>/` directory name for their local-network address
and SSH alias. The SSH username comes from that host's `meta.nix`. Existing
system hostnames remain unchanged so rebuild auto-detection keeps working.

| Alias           | Address               | User          |
| --------------- | --------------------- | ------------- |
| `mac-studio`    | `mac-studio.local`    | `bsteffaniak` |
| `macbook-air`   | `macbook-air.local`   | `braden`      |
| `nixos-desktop` | `nixos-desktop.local` | `braden`      |
| `braden-m4`     | `braden-m4.local`     | `braden`      |
| `ubuntu-laptop` | `ubuntu-laptop.local` | `braden`      |

This table illustrates the current inventory; configuration is generated from
host discovery, not this table. No IP reservations or router DNS entries are
needed.

## Minimal Macs and first-time setup

`es-mb-air` is an Apple Silicon Mac managed for the existing macOS account
`elise`. It enables Zsh, Remote Login, and two-way SSH fleet participation only.
Homebrew, Rosetta, developer environments, and personal macOS defaults are off.
Management dependencies (Nix, Home Manager, nvd, and fleet activation tools)
remain necessary; this does not remove pre-existing software from a Mac.

For a new machine, run `./bootstrap.sh` and choose the default minimal path.
Use `./bootstrap.sh --custom` for the full questionnaire. Standalone generation
also defaults to minimal (Darwin or standalone Home Manager):

```sh
bash scripts/new-host-template.sh --platform darwin --arch aarch64-darwin \
  --hostname es-mb-air --username elise --fullname Elise
```

Do not run that generator for an already-configured host: existing files are
never overwritten. Custom templates require `--custom`. Minimal templates
include `meta.nix`; custom bootstrap writes metadata after generation.

On a Mac whose current hostname is unknown, `./rebuild.sh` lists hosts and
allows explicit selection of a compatible configuration, or launching bootstrap.
Selecting an existing Mac requires the configured account to already exist and
confirmation before changing HostName and Bonjour LocalHostName. ComputerName
is left alone. After renaming, rebuild builds a diff only, never switches.
Noninteractive calls and `--diff`/`--compare` never prompt for a rename or
launch
bootstrap. First-time Darwin diff builds using pinned nix-darwin without
activation; Nix must already be installed. A subsequent normal rebuild offers
first-time installation/activation explicitly. Rebuild uses a `path:` flake so
new host files are visible before staging them in Git.

For `es-mb-air`, first build with `./rebuild.sh --diff`, then activate with
`./rebuild.sh`. Confirm Remote Login allows `elise` in macOS settings. Verify
Bonjour resolves `es-mb-air.local`; sleep/firewall/network isolation can prevent
reachability even with a valid configuration.

Fleet enrollment is not complete until the real Mac has activated:

1. Read `~/.ssh/id_ed25519_fleet.pub` on the Mac, never the private key.
2. Verify `/etc/ssh/ssh_host_ed25519_key.pub` and its fingerprint on the Mac's
   console (`ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`).
3. Add these values as `keys.es-mb-air.publicKey` and `keys.es-mb-air.hostKey`
   in `configs/ssh-fleet.nix`; no placeholder keys are shipped.
4. Rebuild the Mac and participating peers. Test fresh connections both ways
   with `ssh -o BatchMode=yes -o ControlPath=none -o StrictHostKeyChecking=yes
   es-mb-air true` (and a peer alias when testing from the Mac).

Two-way fleet trust authorizes enrolled client keys on each participating
account; it is not restricted to administration of this Mac. The Darwin server
module only enables macOS sshd; shared SSH authentication/allowed-user options
are not applied to macOS.

Regression checks: `python3 scripts/test-host-onboarding.py` and
`python3 scripts/test-ssh-fleet.py`.

## Managed hosts

The host builder sets Bonjour's `networking.localHostName` on Darwin and
`services.avahi.hostName` on NixOS. NixOS must also enable
`myConfig.services.avahi.enable` (already enabled on the desktop), which handles
advertising, `.local` resolution, and the mDNS firewall rule.

Home Manager generates aliases whenever `myConfig.shell.ssh.enable` is enabled.
Set `myConfig.shell.ssh.fleetAliases.enable = false` to opt out. An explicit
`myConfig.shell.ssh.matchBlocks.<alias>` replaces that generated alias block;
existing GitHub blocks are unaffected. Aliases do not enable an SSH server or
install keys. Existing SSH-server enablement and authentication settings are
unchanged. Private host files stay encrypted; their shared builder defaults can
only be fully validated on a machine where those files are unlocked.

Build before switching each destination's system configuration and each client's
Home Manager configuration. Nothing takes effect on other machines merely by
updating this checkout.

## Dedicated fleet credentials (Home Manager)

`myConfig.shell.ssh.fleet.enable = true` enables a dedicated
`~/.ssh/id_ed25519_fleet` identity. Ubuntu opts in first; leave other hosts on
existing identities until their new public keys have been enrolled. Generation
runs locally during activation, not during evaluation or builds. The key has no
passphrase for unattended LAN logins; the private file is mode 0600 and never
belongs in Git or the Nix store. Existing keys are not replaced. A lost private
key requires explicit re-enrollment; an orphaned public key is not silently
rotated.

Enrollment is a two-pass process:

1. Build and activate Home Manager on the originating computer to generate its
   key. Read only `~/.ssh/id_ed25519_fleet.pub` for enrollment.
2. Add that public key once to `keys.<alias>.publicKey` in
   `configs/ssh-fleet.nix`. Store the verified server key as `hostKey` there too.
   Rebuild and activate participating hosts to distribute enrollment. The shared
   module derives names and usernames from host discovery; only Windows needs
   explicit identity data in `externalHosts`. No per-host peer files or IPs are
   needed. Public data originating in encrypted host files must stay private.

Each participating host only needs this in its `home.nix`:

```nix
myConfig.shell.ssh.fleet.enable = true;
```

`myConfig.shell.ssh.fleet.peers` remains available for exceptional local
policy overrides. Its default is the shared registry, including Ubuntu and Scar.
The Macs and NixOS currently retain enrolled legacy client keys; enrolling a
new dedicated key must precede switching their client identity. All enrolled
client keys are trusted for this user account on participating hosts—this is
an explicit all-to-all trust policy, not merely a naming inventory.

Verify server fingerprints on the destination's console before enrolling
`hostKey`; `ssh-keyscan` alone does not authenticate a server. Home Manager
writes
public server keys to `.ssh/fleet_known_hosts` and enables strict verification
for fleet aliases, retaining the normal known-hosts file as a fallback. Fleet
identities are limited to the generated aliases (including the Windows aliases),
not GitHub or arbitrary SSH destinations. Explicit identity settings remain
usable as overrides.

Authorized keys are maintained in a marked block within `authorized_keys`;
other entries are preserved and changed files are backed up. Removing a peer
revokes its entry in that block on the next activation. Copies previously added
outside the block remain authorized and must be separately reviewed for full
revocation. A symlinked `authorized_keys` is refused rather than overwritten.
Disabling the feature does not delete credentials or revoke access; remove peer
entries and activate while enabled before disabling it.

Windows is not managed by Home Manager: retain its locally generated dedicated
fleet key and install enrolled client keys in the SSH server's configured
authorization file with its existing ACLs. The Ubuntu SSH server, Avahi, and
firewall still need the OS setup below. This feature does not enable a server.

Regression checks: `python3 scripts/test-ssh-fleet.py`. After enrollment, test
fresh connections with `BatchMode=yes`, `ControlPath=none`, and
`StrictHostKeyChecking=yes`; installed keys alone do not prove connectivity.

## Ubuntu (standalone Home Manager)

Home Manager configures the SSH client, not OS services. On the Ubuntu laptop,
install and enable mDNS through the OS (review these commands before running):

```sh
sudo apt install avahi-daemon avahi-utils libnss-mdns openssh-server
sudo systemctl enable --now avahi-daemon ssh
```

In the existing `[server]` section of `/etc/avahi/avahi-daemon.conf`, set:

```ini
[server]
host-name=ubuntu-laptop
```

Then restart Avahi with `sudo systemctl restart avahi-daemon`. Check that
`/etc/nsswitch.conf`'s `hosts:` line includes `mdns4_minimal [NOTFOUND=return]`
before `dns`; retain existing distro resolver entries. If using UFW, allow mDNS
(UDP 5353) and SSH only on the trusted LAN interface/subnet, not globally.
Do not enable incoming SSH if this machine should only be a client. Configure
its authorized public keys separately; never copy private keys between hosts.

## Windows desktop

The external Windows host already runs Bonjour and resolves as
`desktop-tko79vi.local`. Shared Home Manager configuration provides the
`windows-desktop` alias with user `brade`, without representing Windows as a
Nix-managed host or renaming its computer. Activate the client configuration
before using `ssh windows-desktop`. Each client needs its own public key
installed on Windows; alias generation does not grant access. For this Windows
administrator account, the existing SSH configuration uses
`C:\ProgramData\ssh\administrators_authorized_keys` (shared across administrator
accounts), with access restricted to SYSTEM and Administrators.

## Scar laptop

The Windows laptop `Scar` resolves as `scar.local`; the shared `scar` alias logs
in as `brade`. Activate the client configuration before using `ssh scar`.
Its existing OpenSSH firewall rule permits Private networks only. On trusted
home Wi-Fi, mark the connection Private rather than adding a duplicate firewall
rule; leave public/untrusted networks Public. Key authorization is separate from
network discovery, and each client must have its public key installed.

## Verification

On a configured client:

```sh
ssh -G mac-studio # check hostname and user without connecting
ssh mac-studio
scp file.txt mac-studio:~/Downloads/
```

For name resolution, use `getent hosts mac-studio.local` on Linux or
`dns-sd -G v4v6 mac-studio.local` on macOS (stop with Ctrl-C). On a Mac, inspect
the advertised name with `scutil --get LocalHostName`; on NixOS, inspect
`systemctl status avahi-daemon`.

Bonjour/Avahi uses mDNS on the local network. Guest Wi-Fi isolation, multicast
filtering, VLAN boundaries, sleep, and duplicate names can prevent access or
cause a renamed advertisement. This is not remote access. Keep SSH host-key
verification enabled and verify unexpected key changes rather than bypassing it.
