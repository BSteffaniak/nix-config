# Tools module - shared utility tools installed via home-manager
#
# This module uses home.packages instead of environment.systemPackages
# for better portability across standalone home-manager setups (e.g., Ubuntu).
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.myConfig.tools;
  jsonFormat = pkgs.formats.json { };
  claudeManagedSettings = jsonFormat.generate "claude-code-managed-settings.json" cfg.ai.claudeCode.settings;

  # Claude Code writes to its own settings.json (/model, plugins), so it can't
  # be a store symlink. Merge in only the declared keys and keep the rest.
  mergeClaudeSettings = pkgs.writeShellScript "merge-claude-settings" ''
    set -eu
    file="$HOME/.claude/settings.json"
    mkdir -p "''${file%/*}"
    # Follow a symlink, so the merge updates its target instead of replacing it.
    if [ -L "$file" ]; then file=$(${pkgs.coreutils}/bin/realpath -m "$file"); fi
    current="$file"
    if [ ! -s "$file" ]; then current=${jsonFormat.generate "empty.json" { }}; fi
    tmp=$(${pkgs.coreutils}/bin/mktemp "$file.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    if ! ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$current" ${claudeManagedSettings} > "$tmp"; then
      echo "warning: $file is not a valid JSON object; left it unchanged" >&2
      exit 0
    fi
    if ! ${pkgs.diffutils}/bin/cmp -s "$tmp" "$file"; then mv "$tmp" "$file"; fi
  '';

  claudeCode = pkgs.symlinkJoin {
    name = "claude-code-with-ca-certs";
    paths = [ pkgs.claude-code ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      # The bundled runtime does not reliably use the system CA bundle by default.
      wrapProgram "$out/bin/claude" \
        --set-default NODE_EXTRA_CA_CERTS /etc/ssl/certs/ca-certificates.crt \
        --set-default CLAUDE_CODE_DISABLE_BG_SHELL_PRESSURE_REAP 1
    '';
  };
  ollamaHost =
    let
      url = cfg.ai.ollama.serverUrl;
    in
    if lib.hasSuffix "/v1" url then lib.substring 0 (lib.stringLength url - 3) url else url;
  pullOllamaModelCommands = lib.concatMapStringsSep "\n" (model: ''
    echo "pulling ollama model ${model}..." >&2
    OLLAMA_HOST=${lib.escapeShellArg ollamaHost} ${pkgs.ollama}/bin/ollama pull ${lib.escapeShellArg model} || true
  '') cfg.ai.ollama.modelsToPull;
in
{
  imports = [
    ./awake.nix
    ./tts.nix
  ];
  options.myConfig.tools = {
    # Archive tools
    archiving = {
      enable = lib.mkEnableOption "Archive tools (7-zip)";
    };

    # Mapping/GIS tools
    mapping = {
      enable = lib.mkEnableOption "Mapping tools (tippecanoe)";
    };

    # Encryption tools
    encryption = {
      enable = lib.mkEnableOption "Encryption tools (age)";
    };

    # Web tools
    web = {
      enable = lib.mkEnableOption "Web tools (httrack website copier)";
    };

    # Database tools
    database = {
      postgresql = {
        enable = lib.mkEnableOption "PostgreSQL client tools";
      };
    };

    # AI tools
    ai = {
      claudeCode = {
        enable = lib.mkEnableOption "Claude Code CLI";
        settings = lib.mkOption {
          inherit (jsonFormat) type;
          default = { };
          description = ''
            Settings merged into ~/.claude/settings.json on activation. Declared
            keys win; all other keys stay under Claude Code's control. Removing a
            key here does not remove it from the file.
          '';
        };
      };
      t3code = {
        enable = lib.mkEnableOption "T3 Code nightly CLI and browser UI";
      };
      gemini = {
        enable = lib.mkEnableOption "Google Gemini CLI";
      };
      ollama = {
        enable = lib.mkEnableOption "Ollama local AI runner";
        serverUrl = lib.mkOption {
          type = lib.types.str;
          default = "http://localhost:11434/v1";
          description = "Ollama server URL (for remote hosts, use e.g. http://mac-studio:11434/v1)";
        };
        model = lib.mkOption {
          type = lib.types.str;
          default = "qwen3:14b";
          description = "Primary Ollama model ID used by local coding tools";
        };
        extraModels = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [
            "qwen3:30b-a3b"
            "qwen2.5-coder:14b"
          ];
          description = "Additional Ollama models to register for model pickers";
        };
        modelsToPull = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [
            "qwen3:14b"
            "qwen3:30b-a3b"
          ];
          description = "Ollama models to pull during home-manager activation";
        };
      };
    };
  };

  config = {
    home.packages =
      with pkgs;
      (lib.optional cfg.archiving.enable _7zz)
      ++ (lib.optional cfg.mapping.enable tippecanoe)
      ++ (lib.optional cfg.encryption.enable age)
      ++ (lib.optional cfg.web.enable httrack)
      ++ (lib.optional cfg.database.postgresql.enable postgresql)
      ++ (lib.optional cfg.ai.claudeCode.enable claudeCode)
      ++ (lib.optional cfg.ai.t3code.enable t3code-nightly)
      ++ (lib.optional cfg.ai.gemini.enable unstable.gemini-cli)
      ++ (lib.optional cfg.ai.ollama.enable ollama);

    # Never clean up old sessions: 0 is rejected, so use 100 years.
    myConfig.tools.ai.claudeCode.settings.cleanupPeriodDays = lib.mkDefault 36500;

    home.activation.mergeClaudeSettings = lib.mkIf cfg.ai.claudeCode.enable (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${mergeClaudeSettings}
      ''
    );

    home.activation.pullOllamaModels = lib.mkIf (
      cfg.ai.ollama.enable && cfg.ai.ollama.modelsToPull != [ ]
    ) (lib.hm.dag.entryAfter [ "writeBoundary" ] pullOllamaModelCommands);
  };
}
