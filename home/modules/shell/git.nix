# Git configuration.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.myConfig.shell.git;
  tomlFormat = pkgs.formats.toml { };
  postCommit = inputs.git-hooks.packages.${pkgs.stdenv.hostPlatform.system}.post-commit;

  # Hooks git feeds on stdin; with several steps, each step gets its own copy.
  stdinHooks = [
    "pre-push"
    "post-rewrite"
    "reference-transaction"
  ];

  # One hook from its ordered steps. A `pre-*` hook stops at the first failing
  # step (git aborts the operation on it); any other hook runs every step and
  # exits with the first failure.
  composeHook =
    name: steps:
    if builtins.length steps == 1 then
      builtins.head steps
    else
      pkgs.writeShellScript name ''
        ${lib.optionalString (builtins.elem name stdinHooks) ''input="$(cat)"''}
        status=0
        for step in ${lib.escapeShellArgs (map toString steps)}; do
          ${
            if builtins.elem name stdinHooks then
              ''printf '%s\n' "$input" | "$step" "$@"''
            else
              ''"$step" "$@"''
          }
          code=$?
          if [ "$code" -ne 0 ]; then
            ${
              if lib.hasPrefix "pre-" name then ''exit "$code"'' else ''[ "$status" -ne 0 ] || status=$code''
            }
          fi
        done
        exit "$status"
      '';

  # Git LFS hook that does nothing unless git-lfs is on PATH. git-lfs comes from
  # project dev shells (e.g. MoosicBox's flake), not from the user profile.
  lfsHook =
    name:
    pkgs.writeShellScript "git-lfs-${name}" ''
      command -v git-lfs >/dev/null 2>&1 || exit 0
      exec git lfs ${name} "$@"
    '';
in
{
  options.myConfig.shell.git = {
    enable = lib.mkEnableOption "Git configuration";

    userName = lib.mkOption {
      type = lib.types.str;
      default = "Braden Steffaniak";
      description = "Git user name";
    };

    userEmail = lib.mkOption {
      type = lib.types.str;
      default = "BradenSteffaniak@gmail.com";
      description = "Git user email";
    };

    extraConfig = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.attrsOf (
          lib.types.oneOf [
            lib.types.str
            lib.types.bool
            lib.types.int
          ]
        )
      );
      default = {
        pull.rebase = true;
        core = {
          autocrlf = "input";
          editor = "vim";
          commentChar = ";";
        };
        push = {
          default = "upstream";
          autoSetupRemote = true;
        };
        rerere.enabled = true;
      };
      description = "Additional git configuration";
      example = lib.literalExpression ''
        {
          pull.rebase = true;
          core.autocrlf = "input";
          init.defaultBranch = "main";
          commit.gpgsign = true;
        }
      '';
    };

    aliases = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        set-master = "branch --set-upstream-to=origin/master";
        stash-keep = "!git stash store $(git stash create)";
      };
      description = "Git aliases";
      example = lib.literalExpression ''
        {
          co = "checkout";
          br = "branch";
          st = "status";
          lg = "log --graph --oneline --decorate";
        }
      '';
    };

    hooks.steps = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.path);
      default = { };
      description = ''
        Executables run in order for each git hook. Modules add their steps here
        instead of setting `programs.git.hooks`, so several modules can share one
        hook name.
      '';
      example = lib.literalExpression ''
        { post-checkout = [ ./my-post-checkout.sh ]; }
      '';
    };

    lfs.hooks = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Add Git LFS's pre-push, post-checkout, post-commit and post-merge hooks.
        They do nothing unless git-lfs is on PATH, so git-lfs can come from
        project dev shells rather than the user profile.
      '';
    };

    hooks.settings = lib.mkOption {
      type = tomlFormat.type;
      default = { };
      description = "Post-commit timestamp hook settings. Whitelisted paths and remotes skip timestamp adjustment.";
      example = lib.literalExpression ''
        {
          whitelist.paths = [ "/absolute/path/to/repo" ];
          settings.work_hours = {
            start = "08:00";
            end = "20:00";
            weekdays_only = true;
          };
        }
      '';
    };

    signing = {
      key = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "GPG key ID for signing commits";
      };

      signByDefault = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to sign commits by default";
      };
    };
  };

  config = lib.mkMerge [
    # Every module's hook steps become one hook each.
    (lib.mkIf (cfg.hooks.steps != { }) {
      programs.git.hooks = lib.mapAttrs composeHook cfg.hooks.steps;
    })

    (lib.mkIf cfg.enable {
      # Like the original Python hook, only adjust the timestamps of commits
      # authored with this identity; without it the hook rewrites every author's.
      myConfig.shell.git.hooks.settings.settings.email = lib.mkDefault cfg.userEmail;

      # The hook reads this fixed path, independently of XDG_CONFIG_HOME.
      home.file.".config/git/hooks/config.toml" = lib.mkIf (cfg.hooks.settings != { }) {
        source = tomlFormat.generate "git-hook-config.toml" cfg.hooks.settings;
      };

      myConfig.shell.git.hooks.steps = lib.mkMerge [
        {
          post-commit = [
            (pkgs.writeShellScript "post-commit" ''
              # Clean up any leftover PREPARED_MSG after successful commit
              # when prepare-commit-msg did not consume it (e.g. git commit -m).
              GIT_DIR="$(git rev-parse --git-dir)"
              rm -f "$GIT_DIR/PREPARED_MSG"

              # Use a Nix-built hook so its runtime libraries remain in the closure.
              ${lib.getExe postCommit}
            '')
          ];
          prepare-commit-msg = [
            (pkgs.writeShellScript "prepare-commit-msg" ''
              MSGFILE="$1"
              SOURCE="$2"
              GIT_DIR="$(git rev-parse --git-dir)"
              PREPARED="$GIT_DIR/PREPARED_MSG"

              # Only inject on plain `git commit` (no -m, --amend, merge, etc.)
              if [ -z "$SOURCE" ] && [ -f "$PREPARED" ]; then
                EXISTING=$(cat "$MSGFILE")
                printf '%s\n\n%s\n' "$(cat "$PREPARED")" "$EXISTING" > "$MSGFILE"
                rm "$PREPARED"
              fi
            '')
          ];
        }
        # After the other steps of each hook, so LFS sees their result.
        (lib.mkIf cfg.lfs.hooks (
          lib.genAttrs [
            "pre-push"
            "post-checkout"
            "post-commit"
            "post-merge"
          ] (name: lib.mkAfter [ (lfsHook name) ])
        ))
      ];

      programs.git = {
        enable = true;
        settings = {
          user = {
            name = cfg.userName;
            email = cfg.userEmail;
          };
          alias = cfg.aliases;
        }
        // cfg.extraConfig;
        signing = lib.mkIf (cfg.signing.key != null) {
          inherit (cfg.signing) key signByDefault;
        };
      };
    })
  ];
}
