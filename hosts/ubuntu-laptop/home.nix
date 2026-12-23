# Ubuntu Laptop - Standalone Home Manager Configuration
{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ../../home/standalone/ubuntu.nix
  ];

  # No automatic locking on this host (idle or before suspend).
  services.swayidle.enable = lib.mkForce false;

  # Enable all the development tools and features
  myConfig = {
    cliTools.utilities.sendsafely.enable = true;
    # Development environments
    development.rust.enable = true;
    development.rust.includeNightly = true;
    development.nodejs.enable = true;
    development.go.enable = true;
    development.python.enable = true;
    development.zig.enable = true;
    development.openssl.enable = true;
    development.act.enable = true;
    development.bcode.enable = true;
    development.bcodeGit.enable = true;
    development.bclean.enable = true;
    development.bdata.enable = true;
    development.bcode.extraSettings.invariants.mode = "relevant";
    development.lspmux.enable = true;
    development.opencode.enable = true;
    development.opencode.aliases.openai-api = {
      provider = "openai";
      sshenvProfile = "openai-api";
      ignorePersistedAuth = true;
    };
    development.opencode.aliases.openai-api-fast = {
      provider = "openai-fast";
      sshenvProfile = "openai-api";
      ignorePersistedAuth = true;
    };
    development.pi.enable = true;

    # Containers - rootless!
    containers.podman.enable = true;
    containers.podman.dockerCompatibility = true;
    containers.podman.composeEnable = true;
    containers.tools.enable = true;

    # DevOps tools
    devops.kubernetes.enable = true;
    devops.cloud.enable = true;
    devops.infrastructure.enable = true;
    devops.github.enable = true;

    # Shell configuration
    shell.fish.enable = true;
    shell.bash.enable = true;
    shell.zsh.enable = true;
    shell.nushell.enable = true;
    shell.git.enable = true;
    shell.ssh.enable = true;
    shell.ssh.fleet.enable = true;

    # Editors
    editors.neovim.enable = true;
    editors.neovim.useNightly = true;

    # Tools
    tools.ai.claudeCode.enable = true;
    tools.ai.t3code.enable = true;
    tools.awake.enable = true;
    tools.archiving.enable = true;
    tools.encryption.enable = true;
    tools.tts.piper.enable = true;

    desktop.wallpaper.enable = true;

    # Optional extra login session; GNOME remains the fallback.
    desktop.hyprland.standalone.enable = true;
    desktop.hyprland.monitorsConfig = ./monitors.conf;

    # Desktop utilities previously installed as common Home Manager packages
    desktop.utilities = {
      screenshot.enable = true;
      brightness.enable = true;
      inputDiagnostics.enable = true;
      calculator.enable = true;
      music.enable = true;
    };

    # CLI Tools - granular enables (no system-level on Ubuntu standalone)
    cliTools = {
      terminals.bmux.enable = true;
      terminals.zellij.enable = true;
      terminals.tmux.enable = true;
      terminals.wezterm.enable = true;
      terminals.ghostty.enable = true;

      monitoring.bottom.enable = true;
      monitoring.htop.enable = true;
      monitoring.ncdu.enable = true;

      fileTools.fzf.enable = true;
      fileTools.ripgrep.enable = true;
      fileTools.fd.enable = true;
      fileTools.unzip.enable = true;
      fileTools.zip.enable = true;

      formatters.nixfmt.enable = true;
      formatters.eslint.enable = true;
      formatters.prettier.enable = true;
      formatters.taplo.enable = true;

      utilities.direnv.enable = true;
      utilities.jq.enable = true;
      utilities.parallel.enable = true;
      utilities.writeGood.enable = true;
      utilities.cronstrue.enable = true;
      utilities.cloc.enable = true;
      utilities.watchexec.enable = true;
      utilities.lsof.enable = true;
      utilities.killall.enable = true;
      utilities.nixSearch.enable = true;
      utilities.media.ffmpeg.enable = true;
      utilities.media.flac.enable = true;
      utilities.media.mediainfo.enable = true;
      utilities.opencodeUpstream.enable = true;
      utilities.codexUpstream.enable = true;
      utilities.antigravity.enable = true;
      utilities.boat.enable = true;
      utilities.sshenv.enable = true;
      utilities.clippier.enable = true;
      utilities.worktreeSetup.enable = true;
    };
  };
}
