{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.myConfig.devops.buildkite.enable = lib.mkEnableOption "Buildkite CLI (bk)";

  config = lib.mkIf config.myConfig.devops.buildkite.enable {
    home.packages = [ pkgs.buildkite-cli ];
  };
}
