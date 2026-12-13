{ config, lib, ... }:

let
  user = config.myConfig.username;
  ssh = config.home-manager.users.${user}.myConfig.shell.ssh;
  fleetKeys = lib.filter (key: key != null) (
    map (peer: peer.publicKey) (builtins.attrValues ssh.fleet.peers)
  );
in
{
  # nix-darwin only toggles the system sshd; its settings are managed by macOS.
  config = lib.mkIf config.myConfig.services.sshd.enable {
    services.openssh.enable = true;

    # Also authorize fleet keys through sshd's AuthorizedKeysCommand
    # (/etc/ssh/nix_authorized_keys.d). Agents like JumpCloud rebuild
    # ~/.ssh/authorized_keys from their own source and drop the block the
    # home-manager activation writes there.
    users.users.${user}.openssh.authorizedKeys.keys = lib.mkIf (
      ssh.enable && ssh.fleet.enable
    ) fleetKeys;
  };
}
