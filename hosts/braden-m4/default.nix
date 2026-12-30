{
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ../../modules/common
    ../../modules/darwin
  ];

  # Host-specific system settings. User tools live in home.nix.
  myConfig = {
    # Login shells
    shell.fish.enable = true;
    shell.bash.enable = true;
    shell.zsh.enable = true;
    shell.nushell.enable = true;

    services.sshd.enable = true;

    # Darwin-specific
    darwin.commandLineTools.enable = true;
    darwin.debloat.enable = true;
    darwin.homebrew.enable = true;
    darwin.systemDefaults.enable = true;
    darwin.systemDefaults.darkMode = true;
    darwin.applications.enable = true;
    darwin.ghostty.enable = true;
    darwin.googleChrome.enable = true;
    darwin.istatMenus.enable = true;
    darwin.scrollReverser.enable = true;
    darwin.scrollReverser.reverseVertical = false;
    darwin.security.touchId.enable = true;
    darwin.security.developerTools = {
      enable = true;
      sshSessions = true;
      apps = [
        "com.mitchellh.ghostty"
        "dev.bmux.bterm"
      ];
    };

    # Desktop environment
    desktop.aerospace.enable = true;
    desktop.sketchybar.enable = true;
  };

  environment.systemPackages = [
    inputs.home-manager.packages."${pkgs.stdenv.hostPlatform.system}".default
  ];

  networking.computerName = "Braden's M4 Mac Studio";
}
