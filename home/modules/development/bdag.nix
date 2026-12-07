{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.myConfig.development.bdag;
  tomlFormat = pkgs.formats.toml { };
in
{
  options.myConfig.development.bdag = {
    enable = lib.mkEnableOption "bdag Dagster terminal client configuration";

    settings = lib.mkOption {
      type = tomlFormat.type;
      default = { };
      description = "bdag's config.toml (~/.config/bdag/config.toml).";
    };

    fragments = lib.mkOption {
      type = lib.types.attrsOf tomlFormat.type;
      default = { };
      example = {
        "50-work" = {
          env.staging.url = "https://dagster.staging.example.com/graphql";
        };
      };
      description = ''
        Extra config layers written to ~/.config/bdag/config.d/<name>.toml.
        bdag applies them after config.toml in filename order, merging
        tables recursively.
      '';
    };

    assistantInstructions = lib.mkOption {
      type = lib.types.nullOr lib.types.lines;
      default = null;
      description = ''
        Deployment notes for bdag's assistant, written to
        ~/.config/bdag/assistant.md and referenced from config.toml as
        [assistant] instructions_file.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile = lib.mkMerge [
      {
        "bdag/config.toml".source = tomlFormat.generate "bdag-config.toml" (
          lib.recursiveUpdate cfg.settings (
            lib.optionalAttrs (cfg.assistantInstructions != null) {
              assistant.instructions_file = "${config.xdg.configHome}/bdag/assistant.md";
            }
          )
        );
      }
      (lib.mapAttrs' (
        name: value:
        lib.nameValuePair "bdag/config.d/${name}.toml" {
          source = tomlFormat.generate "bdag-${name}.toml" value;
        }
      ) cfg.fragments)
      (lib.mkIf (cfg.assistantInstructions != null) {
        "bdag/assistant.md".text = cfg.assistantInstructions;
      })
    ];
  };
}
