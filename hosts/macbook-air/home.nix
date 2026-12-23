# Personal home-manager overrides for macbook-air host
# Contains personal preferences and should not be copied when bootstrapping new hosts
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # Previously inherited system-wide; keep user tools explicit here.
  home.packages = [
    pkgs.vim
    pkgs.wget
    pkgs.clang
    pkgs.glib
  ];

  # Fish shell - feature-based configuration
  myConfig.shell.fish = {
    # Zellij
    zellij = {
      enable = true;
      resurrect = true;
    };
  };

  myConfig = {
    cliTools.utilities.sendsafely.enable = true;
    # Desktop
    desktop.hex.enable = true;
    desktop.aerospace.enable = true;
    desktop.sketchybar.enable = true;
    desktop.browsers.firefox.enable = true;
    desktop.mkalias.enable = true;
    desktop.sledge.enable = true;
    desktop.wallpaper.enable = true;

    # CLI tools - now configured directly in home-manager
    cliTools = {
      terminals.bmux.enable = true;
      terminals.zellij.enable = true;
      terminals.tmux.enable = true;
      terminals.ghostty = {
        enable = true;
        hideWindowDecoration = true;
      };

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

    # Development environments
    development.nodejs.enable = true;
    development.go.enable = true;
    development.python.enable = true;
    development.openssl.enable = true;

    # Containers and DevOps
    containers.podman.enable = true;
    containers.tools.enable = true;
    devops.kubernetes.enable = true;
    devops.cloud.enable = true;
    devops.infrastructure.enable = true;

    # Editors
    editors.neovim.enable = true;
    editors.neovim.useNightly = true;

    # Development tool configs
    development.act.enable = true;
    development.bcode.enable = true;
    development.bcodeGit.enable = true;
    development.bclean.enable = true;
    development.bdata.enable = true;
    development.bcode.extraSettings.invariants.mode = "relevant";
    development.opencode.enable = true;
    development.opencode.provider = "openai";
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
    development.agents.permissions.restricted = [
      "git"
      "brew"
    ];
    development.pi.enable = true;
    development.lspmux.enable = true;

    # DevOps tool configs
    devops.github.enable = true;

    shell.git.enable = true;
    shell.ssh = {
      enable = true;
      matchBlocks = {
        "github.com" = {
          user = "git";
          identityFile = "~/.ssh/github";
        };
      };
    };

    # Neovim plugin configuration (macOS)
    editors.neovim.plugins = {
      supermaven = true; # Enable Supermaven AI assistant
      copilot = false; # Disable GitHub Copilot
      avante = false; # Disable Avante
      jdtls = false; # Disable Java development tools (not needed on laptop)
      elixir = false; # Disable Elixir plugins (not used on laptop)
      ionide = false; # Disable F# support (not used on laptop)
      dadbod = true; # Enable database tools
      treesitterHypr = false; # Disable Hyprland tree-sitter (macOS doesn't use Hyprland)
    };

    # Rust development
    development.rust = {
      enable = true;
      includeNightly = true;
      bpfLinker = true;
    };

    # Tools
    tools = {
      awake.enable = true;
      archiving.enable = true;
      mapping.enable = true;
      encryption.enable = true;
      web.enable = true;
      database.postgresql.enable = true;
      tts.piper.enable = true;
      ai.claudeCode.enable = true;
      ai.t3code.enable = true;
      ai.ollama.enable = true;
    };
  };
}
