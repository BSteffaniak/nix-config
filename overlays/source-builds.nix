# Auto-discovery overlay for source-built Rust packages.
#
# Scans pkgs/source-builds/configs/*.json and builds each simple
# (buildSystem = "rust", not "complex") entry with buildRustPackage.
#
# To add a package:
#   1. Add a flake input to flake.nix (flake = false)
#   2. Create pkgs/source-builds/configs/<name>.json
#   3. Run: nix flake lock && ./scripts/source-build.sh update <name>
#
# Complex builds set "complex": true and get their own overlay file.
#
# Inputs a build script would fetch or build with network access (BMUX's
# Mermaid guest, Tesseract sources, web UIs) come from "providers"; see
# pkgs/source-builds/providers/default.nix.
{ inputs }:
final: prev:
let
  lockedSource = import ../lib/locked-source.nix { inherit (prev) lib; };
  readJsonDir = import ../lib/read-json-dir.nix;

  configs = readJsonDir ../pkgs/source-builds/configs;
  hashesDir = ../pkgs/source-builds/hashes;
  hooksDir = ../pkgs/source-builds/hooks;
  fetchCargoVendorFor =
    rustPlatform:
    import ../pkgs/source-builds/fetch-cargo-vendor.nix {
      pkgs = final;
      inherit rustPlatform;
    };

  isSimpleBuild = config: config.buildSystem == "rust" && !(config.complex or false);

  rustPlatformFor =
    toolchain:
    if toolchain == "stable" then
      final.makeRustPlatform {
        cargo = final.rustStable;
        rustc = final.rustStable;
      }
    else if toolchain == "nightly" then
      final.makeRustPlatform {
        cargo = final.rustNightly;
        rustc = final.rustNightly;
      }
    else
      final.rustPlatform;

  mkPackage =
    name: config:
    let
      source = lockedSource {
        inherit inputs;
        inputName = config.flakeInput;
        hashFile = hashesDir + "/${name}.json";
        updateCommand = "./scripts/source-build.sh update ${name}";
      };
      rustPlatform = rustPlatformFor (config.rustToolchain or null);
      buildRustPackage = rustPlatform.buildRustPackage.override {
        fetchCargoVendor = fetchCargoVendorFor rustPlatform;
      };
      pkgsByName = names: map (n: final.${n}) names;
      cargoBuildFlags = config.cargoBuildFlags or [ ];
      isDarwin = prev.stdenv.hostPlatform.isDarwin;
      nativeBuildInputs =
        pkgsByName (config.nativeBuildInputs or [ ]) ++ prev.lib.optional isDarwin final.llvmPackages.lld;
      buildInputs = pkgsByName (config.buildInputs or [ ]);
      withProviders =
        pkg:
        (import ../pkgs/source-builds/providers {
          pkgs = final;
          fetchCargoVendor = fetchCargoVendorFor rustPlatform;
          inherit name config source;
          inherit (pkg) cargoDeps;
        }).apply
          pkg;
    in
    if source == null then
      { }
    else
      {
        ${config.pname} = withProviders (
          buildRustPackage (
            {
              inherit (config) pname;
              version = "unstable";
              inherit (source) src;
              ${config.hashField} = source.hashes.${config.hashField};
              depsExtraArgs.env.PYTHONPATH = "${../pkgs/source-builds/cargo-vendor-sitecustomize}";
              doCheck = config.doCheck or true;
            }
            // prev.lib.optionalAttrs (cargoBuildFlags != [ ]) { inherit cargoBuildFlags; }
            // prev.lib.optionalAttrs (nativeBuildInputs != [ ]) { inherit nativeBuildInputs; }
            // prev.lib.optionalAttrs (buildInputs != [ ]) { inherit buildInputs; }
            // prev.lib.optionalAttrs (config ? postInstallFile) {
              postInstall = builtins.readFile (hooksDir + "/${config.postInstallFile}");
            }
            # The default Mach-O linker cuts the offsets it writes into the unwind table to 24 bits.
            # In a program with more than 16 MiB of unwind information (Bcode), a panic then crashes
            # instead of being caught. LLD leaves such an offset out, which the unwinder handles.
            // prev.lib.optionalAttrs isDarwin { NIX_CFLAGS_LINK = "-fuse-ld=lld"; }
            // (config.env or { })
          )
        );
      };
in
prev.lib.concatMapAttrs mkPackage (prev.lib.filterAttrs (_: isSimpleBuild) configs)
