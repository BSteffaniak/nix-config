# Bcode's X-ray inspector embeds an npm-built web UI from BCODE_XRAY_WEB_DIST
# and silently embeds nothing when it is unset. Build it here, the way
# `cargo xtask release` does (npm ci --ignore-scripts, npm run build).
{
  pkgs,
  source,
  pname,
  requireHash,
  ...
}:
let
  src = source.src + "/packages/xray/web";
  npmDeps =
    hash:
    pkgs.fetchNpmDeps {
      name = "${pname}-xray-web-npm-deps";
      inherit src hash;
    };
in
{
  hashFields.xrayWebNpmDepsHash = npmDeps;

  apply =
    pkg:
    let
      dist = pkgs.buildNpmPackage {
        pname = "${pname}-xray-web";
        version = "unstable";
        inherit src;
        npmDeps = npmDeps (requireHash "xrayWebNpmDepsHash");
        npmFlags = [ "--ignore-scripts" ];
        installPhase = ''
          runHook preInstall
          test -f dist/index.html
          cp -r dist "$out"
          runHook postInstall
        '';
      };
    in
    pkg.overrideAttrs (old: {
      BCODE_XRAY_WEB_DIST = dist;
      passthru = (old.passthru or { }) // {
        xrayWeb = dist;
      };
    });
}
