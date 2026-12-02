# Build-input providers for source-built packages.
#
# Some build scripts fetch or compile extra inputs during `cargo build`
# (Tesseract sources, a wasm guest, an npm-built web UI). That needs network
# access, which the Nix sandbox forbids. A provider builds or fetches such an
# input as its own derivation and hands it to the package, usually through an
# environment variable the build script reads, with the tool's offline flag
# set so a forgotten input fails loudly even where the sandbox is off.
#
# A package opts in from its config:
#
#   "providers": [ "bcode-tesseract", { "name": "git-revision", "env": "FOO_REV" } ]
#
# Each entry names ./<name>.nix; object entries pass their other keys as
# `options`. A provider file is a function of the context below returning:
#
#   hashFields.<field> = hash: <fixed-output derivation>   (optional)
#     Hashes the provider pins in hashes/<package>.json. scripts/source-build.sh
#     discovers these and computes them; read them with `requireHash`.
#   hashFieldOrder = [ <field> ... ]                         (optional)
#     Computation order when one field's derivation needs another's hash
#     (via requireHash). Defaults to the attribute names of hashFields.
#   apply = pkg: <pkg with the input attached>              (optional)
#
# This file is shared by overlays/source-builds.nix and scripts/source-build.sh;
# the script only evaluates `hashFields`, so providers must keep anything that
# needs the overlay's toolchains inside `apply`.
{
  pkgs,
  fetchCargoVendor,
  # Package name (config file basename) and its parsed config.
  name,
  config,
  # { src; rev; hashes; } as returned by lib/locked-source.nix.
  source,
  # The package's vendored crates. Lazy: only providers that inspect
  # vendored sources force it.
  cargoDeps,
}:
let
  inherit (pkgs) lib;
  updateCommand = "./scripts/source-build.sh update ${name}";

  load =
    entry:
    let
      spec = if builtins.isString entry then { name = entry; } else entry;
      file = ./. + "/${spec.name}.nix";
    in
    if !builtins.pathExists file then
      throw "${name}: unknown source-build provider '${spec.name}' (no pkgs/source-builds/providers/${spec.name}.nix)"
    else
      import file {
        inherit
          pkgs
          fetchCargoVendor
          source
          cargoDeps
          ;
        inherit (config) pname;
        package = name;
        options = removeAttrs spec [ "name" ];
        requireHash =
          field: source.hashes.${field} or (throw "${name}: ${field} is missing. Run: ${updateCommand}");
      };

  providers =
    if config ? bmuxMermaidGuest then
      throw ''${name}: "bmuxMermaidGuest" was replaced by "providers": [ "bmux-mermaid-guest" ]''
    else
      map load (config.providers or [ ]);
in
{
  hashFields = lib.foldl' (acc: provider: acc // (provider.hashFields or { })) { } providers;
  hashFieldOrder = lib.concatMap (
    provider: provider.hashFieldOrder or (lib.attrNames (provider.hashFields or { }))
  ) providers;
  apply = pkg: lib.foldl' (acc: provider: (provider.apply or lib.id) acc) pkg providers;
}
