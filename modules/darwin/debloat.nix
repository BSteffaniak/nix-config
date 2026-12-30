# Remove or switch off Apple extras.
#
# Most built-in apps (News, Stocks, Chess, ...) live on the sealed system
# volume and cannot be deleted, so only the apps in /Applications go away. The
# background agents of the rest are disabled instead, which SIP permits.
{ config, lib, ... }:

let
  cfg = config.myConfig.darwin.debloat;
  user = config.system.primaryUser;
  # Agents this module disabled, so that dropping one from the list enables it.
  stateFile = "/var/db/myconfig-debloat-agents";
in
{
  options.myConfig.darwin.debloat = {
    enable = lib.mkEnableOption ''
      removing Apple's optional apps and disabling unneeded background agents.
      Turning this off does not reinstall apps or enable agents again; to restore
      agents, first rebuild with `disabledAgents = [ ]`'';

    removeApps = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        "GarageBand.app" = "com.apple.garageband10";
        "iMovie.app" = "com.apple.iMovieApp";
        "Keynote.app" = "com.apple.Keynote";
        "Keynote Creator Studio.app" = "com.apple.Keynote";
        "Numbers.app" = "com.apple.Numbers";
        "Numbers Creator Studio.app" = "com.apple.Numbers";
        "Pages.app" = "com.apple.Pages";
        "Pages Creator Studio.app" = "com.apple.Pages";
      };
      description = ''
        Apps to delete from /Applications, as bundle name to bundle identifier.
        An app whose identifier differs is left alone.
      '';
    };

    disabledAgents = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[A-Za-z0-9._-]+");
      default = [
        # News, Stocks, Weather, Tips, Books, Sports, Home
        "com.apple.bookassetd"
        "com.apple.bookdatastored"
        "com.apple.financed"
        "com.apple.homed"
        "com.apple.homeenergyd"
        "com.apple.homeeventsd"
        "com.apple.newsd"
        "com.apple.sportsd"
        "com.apple.tipsd"
        "com.apple.voicememod"
        "com.apple.weatherd"
        # Games
        "com.apple.gamed"
        "com.apple.gamesaved"
        # Photo library analysis and sync
        "com.apple.cloudphotod"
        "com.apple.mediaanalysisd"
        "com.apple.photoanalysisd"
        # Siri and suggestions
        "com.apple.assistant_cdmd"
        "com.apple.assistant_service"
        "com.apple.assistantd"
        "com.apple.parsec-fbf"
        "com.apple.parsecd"
        "com.apple.Siri.agent"
        "com.apple.siriactionsd"
        "com.apple.siriinferenced"
        "com.apple.siriknowledged"
        "com.apple.sirittsd"
        "com.apple.SiriTTSTrainingAgent"
        "com.apple.suggestd"
        # Apple Intelligence
        "com.apple.generativeexperiencesd"
        "com.apple.GenerativeFunctions.agentstored"
        "com.apple.intelligencecontextd"
        "com.apple.intelligenceflowd"
        "com.apple.intelligencetasksd"
        "com.apple.knowledgeconstructiond"
        "com.apple.visualintelligenced"
        # Ads and usage analytics
        "com.apple.ap.adprivacyd"
        "com.apple.ap.promotedcontentd"
        "com.apple.geoanalyticsd"
        "com.apple.inputanalyticsd"
        "com.apple.triald"
      ];
      description = "Labels of per-user launchd agents to disable. Takes full effect after logging in again.";
    };
  };

  config = lib.mkIf cfg.enable {
    system.defaults = {
      dock = {
        persistent-apps = lib.mkDefault [ ];
        persistent-others = lib.mkDefault [ ];
        show-recents = lib.mkDefault false;
      };

      WindowManager = {
        StandardHideWidgets = lib.mkDefault true;
        StageManagerHideWidgets = lib.mkDefault true;
      };

      CustomUserPreferences = {
        "com.apple.AdLib".allowApplePersonalizedAdvertising = false;
        "com.apple.assistant.support"."Assistant Enabled" = false;
        "com.apple.Siri".StatusMenuVisible = false;
      };
    };

    system.activationScripts.postActivation.text = lib.mkAfter ''
      # Do not send diagnostics and usage data to Apple or app developers. Not a
      # system.defaults setting because nix-darwin does not quote the path.
      for debloat_key in AutoSubmit ThirdPartyDataSubmit; do
        /usr/bin/defaults write "/Library/Application Support/CrashReporter/DiagnosticMessagesHistory" \
          "$debloat_key" -bool false || true
      done

      debloat_remove_app() {
        local app="/Applications/$1" id
        [ -d "$app" ] && [ ! -L "$app" ] || return 0
        id=$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist" 2>/dev/null) || id=""
        if [ "$id" != "$2" ]; then
          echo "debloat: keeping $app (unexpected identifier '$id')" >&2
          return 0
        fi
        echo "debloat: removing $app" >&2
        /bin/rm -rf "$app" || echo "debloat: could not remove $app" >&2
      }
      ${lib.concatStringsSep "\n" (
        lib.mapAttrsToList (
          app: id: "debloat_remove_app ${lib.escapeShellArg app} ${lib.escapeShellArg id}"
        ) cfg.removeApps
      )}

      debloat_uid=$(/usr/bin/id -u ${lib.escapeShellArg user})
      debloat_agents=(${lib.escapeShellArgs cfg.disabledAgents})
      debloat_current=$(/bin/launchctl print-disabled "gui/$debloat_uid" 2>/dev/null) || debloat_current=""
      debloat_managed=""
      for debloat_agent in ''${debloat_agents[@]+"''${debloat_agents[@]}"}; do
        if printf '%s\n' "$debloat_current" | /usr/bin/grep -qF "\"$debloat_agent\" => disabled"; then
          # Keep agents that were disabled before this module out of the state.
          if /usr/bin/grep -qxF "$debloat_agent" ${stateFile} 2>/dev/null; then
            debloat_managed="$debloat_managed$debloat_agent"$'\n'
          fi
          continue
        fi
        if /bin/launchctl disable "gui/$debloat_uid/$debloat_agent"; then
          debloat_managed="$debloat_managed$debloat_agent"$'\n'
          # Stopping it now is best effort; SIP refuses this for some agents.
          /bin/launchctl bootout "gui/$debloat_uid/$debloat_agent" >/dev/null 2>&1 || true
        else
          echo "debloat: macOS refused to disable $debloat_agent" >&2
        fi
      done
      if [ -f ${stateFile} ]; then
        while IFS= read -r debloat_agent; do
          [ -n "$debloat_agent" ] || continue
          case " ''${debloat_agents[*]-} " in
          *" $debloat_agent "*) ;;
          *) /bin/launchctl enable "gui/$debloat_uid/$debloat_agent" || true ;;
          esac
        done < ${stateFile}
      fi
      printf '%s' "$debloat_managed" > ${stateFile}
    '';
  };
}
