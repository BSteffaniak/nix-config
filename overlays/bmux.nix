{ inputs }:
final: prev:
let
  source = import ../lib/locked-source.nix { inherit (prev) lib; } {
    inherit inputs;
    inputName = "bmux-src";
    hashFile = ../pkgs/source-builds/hashes/bmux.json;
    updateCommand = "./scripts/source-build.sh update bmux";
  };
  fetchCargoVendor = import ../pkgs/source-builds/fetch-cargo-vendor.nix {
    pkgs = final;
    rustPlatform = final.makeRustPlatform {
      cargo = final.rustStable;
      rustc = final.rustStable;
    };
  };
in
if source == null then
  { }
else
  let
    hostPlatform = final.makeRustPlatform {
      cargo = final.rustStable;
      rustc = final.rustStable;
    };
  in
  {
    bmux = (hostPlatform.buildRustPackage.override { inherit fetchCargoVendor; }) {
      pname = "bmux";
      version = "unstable";
      inherit (source) src;
      cargoHash = source.hashes.cargoHash;
      depsExtraArgs.env.PYTHONPATH = "${../pkgs/source-builds/cargo-vendor-sitecustomize}";
      cargoBuildFlags = [
        "--package"
        "bmux_cli"
      ];
      doCheck = false;
    };
  }
