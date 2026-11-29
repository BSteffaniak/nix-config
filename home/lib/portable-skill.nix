# Strip Bcode's invocation flag from shared skills exported to another client.
# Keep the original directory when the manifest needs no adaptation.
{ lib, pkgs }:
dir:
let
  file = dir + "/SKILL.md";
  lines = lib.splitString "\n" (builtins.readFile file);
  rest = builtins.tail lines;
  end = lib.lists.findFirstIndex (line: line == "---") null rest;
  header = lib.take end rest;
  filtered = lib.filter (line: !(lib.hasPrefix "disable-model-invocation:" line)) header;
in
if
  !(builtins.pathExists file) || builtins.head lines != "---" || end == null || filtered == header
then
  dir
else
  pkgs.linkFarm "portable-skill-${baseNameOf dir}" (
    lib.mapAttrsToList (name: _: {
      inherit name;
      path =
        if name == "SKILL.md" then
          pkgs.writeText name (lib.concatStringsSep "\n" ([ "---" ] ++ filtered ++ lib.drop end rest))
        else
          dir + "/${name}";
    }) (builtins.readDir dir)
  )
