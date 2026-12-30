# Apple's Command Line Tools (clang, git, macOS SDK), installed when missing.
#
# Apple licenses and versions them, so they cannot come from the Nix store;
# updates arrive through Software Update.
{ config, lib, ... }:

{
  options.myConfig.darwin.commandLineTools.enable =
    lib.mkEnableOption "installing Apple's Command Line Tools when no developer directory is active";

  config = lib.mkIf config.myConfig.darwin.commandLineTools.enable {
    # Before everything else: Homebrew and display-ctl need them.
    system.activationScripts.preActivation.text = lib.mkBefore ''
      if ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
        echo "installing Apple Command Line Tools..." >&2
        # softwareupdate only offers the tools while this marker exists.
        clt_marker=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
        /usr/bin/touch "$clt_marker"
        clt_label=$(/usr/sbin/softwareupdate -l 2>/dev/null \
          | /usr/bin/sed -n 's/^\* Label: \(Command Line Tools.*\)$/\1/p' \
          | /usr/bin/sort -V | /usr/bin/tail -n 1) || clt_label=""
        if [ -n "$clt_label" ]; then
          /usr/sbin/softwareupdate -i "$clt_label" >&2 || true
        fi
        /bin/rm -f "$clt_marker"
        if ! /usr/bin/xcode-select -p >/dev/null 2>&1; then
          echo "error: Command Line Tools are still missing; run 'xcode-select --install', then rebuild" >&2
          exit 1
        fi
      fi
    '';
  };
}
