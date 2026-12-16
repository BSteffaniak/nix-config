# Build only the Bcode view. Other clients keep their own tool syntax.
{ lib, pkgs }:
{ shared, native }:
let
  entries = root: lib.mapAttrs (name: _: root + "/${name}") (builtins.readDir root);
  # These wildcard hints name whole tools. Never turn a command-scoped Bash
  # hint into shell.run, or Task into blanket delegation. Unmatched operations
  # must still go through the skill's ask policy and the agent's permissions.
  equivalents = {
    "Read(*)" = "filesystem.read";
    "Write(*)" = "filesystem.write";
    "Edit(*)" = "filesystem.edit";
    "Glob(*)" = "filesystem.find";
    "Grep(*)" = "filesystem.grep";
    "Question(*)" = "question";
  };
  adapt =
    dir:
    let
      file = dir + "/SKILL.md";
      lines = lib.splitString "\n" (builtins.readFile file);
      end = lib.lists.findFirstIndex (line: line == "---") null (builtins.tail lines);
      header = lib.take end (builtins.tail lines);
      hints = lib.filter (lib.hasPrefix "allowed-tools:") header;
      tokens = map lib.trim (
        lib.splitString "," (lib.removePrefix "allowed-tools:" (builtins.head hints))
      );
      tools = lib.unique (map (t: equivalents.${t}) (lib.filter (t: equivalents ? ${t}) tokens));
      policy = [
        "permissions:"
        "  mode: ask"
      ]
      ++ lib.optional (tools != [ ]) "  tools: ${lib.concatStringsSep ", " tools}";
      rendered = lib.concatStringsSep "\n" (
        [ "---" ] ++ lib.subtractLists hints header ++ policy ++ lib.drop (end + 1) lines
      );
    in
    if
      !(builtins.pathExists file)
      || builtins.head lines != "---"
      || end == null
      || hints == [ ]
      || hints == [ "allowed-tools:" ]
    then
      entries dir
    else if builtins.length hints != 1 || lib.any (lib.hasPrefix "permissions:") header then
      throw "Conflicting permission headers for ${baseNameOf dir}"
    else
      (entries dir) // { "SKILL.md" = pkgs.writeText "SKILL.md" rendered; };
  # Keep real directories so skill/../_shared works even when the shell
  # follows symlinks before resolving '..'. Link individual files only.
  files = lib.concatLists (
    lib.mapAttrsToList (
      name: dir:
      lib.mapAttrsToList (file: path: {
        name = "${name}/${file}";
        inherit path;
      }) (if builtins.hasAttr name nativeEntries then entries dir else adapt dir)
    ) ((entries shared) // nativeEntries)
  );
  nativeEntries = entries native;
in
pkgs.linkFarm "bcode-skills" files
