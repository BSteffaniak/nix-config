# mkGitHubRelease - Generic builder for GitHub release binaries
#
# Takes a per-project config and auto-generated version data, and produces
# a derivation that downloads and installs the pre-built binary.
#
# Usage in an overlay:
#   let
#     mkGitHubRelease = import ../pkgs/github-releases/mk-github-release.nix { pkgs = final; };
#     config = builtins.fromJSON (builtins.readFile ../pkgs/github-releases/configs/foo.json);
#     versionData = builtins.fromJSON (builtins.readFile ../pkgs/github-releases/versions/foo.json);
#   in
#   mkGitHubRelease { inherit config versionData; }
#
{ pkgs }:

{ config, versionData }:

let
  system = pkgs.stdenv.hostPlatform.system;

  platformData =
    versionData.platforms.${system}
      or (throw "Unsupported platform '${system}' for ${config.pname}. Available: ${builtins.concatStringsSep ", " (builtins.attrNames versionData.platforms)}");

  isTarGz = pkgs.lib.hasSuffix ".tar.gz" platformData.url;
  isZip = pkgs.lib.hasSuffix ".zip" platformData.url;

  # format describes what each release asset is:
  #   "archive"    - (default) a .tar.gz or .zip containing the binary
  #   "executable" - the asset itself is the binary, whatever its file name
  format = config.format or "archive";

  binaryName = config.binaryNames.${system} or (config.binaryName or config.pname);
  installedBinaryName = config.installedBinaryName or config.pname;

  # installMode controls how the archive is unpacked into $out:
  #   "binary"    - (default) copy only the single binary into $out/bin
  #   "directory" - copy the entire top-level directory from the archive into
  #                 $out/libexec/<pname>/ and install a wrapper script at
  #                 $out/bin/<installedBinaryName> that execs the binary. Use
  #                 this when the binary requires sibling files (e.g. pi
  #                 expects package.json next to the executable).
  installMode = config.installMode or "binary";

  # Map license string to nixpkgs license attribute
  licenseMap = {
    "mit" = pkgs.lib.licenses.mit;
    "asl20" = pkgs.lib.licenses.asl20;
    "bsd2" = pkgs.lib.licenses.bsd2;
    "bsd3" = pkgs.lib.licenses.bsd3;
    "gpl2" = pkgs.lib.licenses.gpl2;
    "gpl3" = pkgs.lib.licenses.gpl3;
    "lgpl21" = pkgs.lib.licenses.lgpl21;
    "lgpl3" = pkgs.lib.licenses.lgpl3;
    "mpl20" = pkgs.lib.licenses.mpl20;
    "isc" = pkgs.lib.licenses.isc;
    "unlicense" = pkgs.lib.licenses.unlicense;
    "unfree" = pkgs.lib.licenses.unfree;
  };

  license = licenseMap.${config.meta.license or "unfree"} or pkgs.lib.licenses.unfree;

  hasNpmRuntimeDeps = config ? runtimeDeps && config.runtimeDeps ? npm;
  npmRuntimeConfig = if hasNpmRuntimeDeps then config.runtimeDeps.npm else { };
  npmRuntimeDepsDir = ./runtime-deps + "/${config.pname}";
  npmRuntimeDepsHash =
    if hasNpmRuntimeDeps then
      versionData.runtimeDeps.npm.npmDepsHash
        or (throw "Missing runtimeDeps.npm.npmDepsHash in versions/${config.pname}.json")
    else
      null;

  npmRuntimeDeps =
    if hasNpmRuntimeDeps then
      pkgs.buildNpmPackage {
        pname = "${config.pname}-runtime-deps";
        version = versionData.version;
        src = npmRuntimeDepsDir;
        npmDepsHash = npmRuntimeDepsHash;
        npmFlags = [ "--ignore-scripts" ];
        dontNpmBuild = true;
        installPhase = ''
          runHook preInstall
          mkdir -p "$out"
          cp -R node_modules "$out/node_modules"
          runHook postInstall
        '';
      }
    else
      null;

  npmRuntimeValidation =
    if hasNpmRuntimeDeps && npmRuntimeConfig ? syncFromArtifactPackageJson then
      pkgs.lib.concatMapStringsSep "\n" (dep: ''
        artifactSpec="$(${pkgs.jq}/bin/jq -r --arg section '${dep.section}' --arg name '${dep.name}' '.[$section][$name] // empty' "$out/${npmRuntimeConfig.packageJsonPath}")"
        runtimeSpec="$(${pkgs.jq}/bin/jq -r --arg name '${dep.name}' '.dependencies[$name] // empty' '${npmRuntimeDepsDir}/package.json')"
        if [ -z "$artifactSpec" ]; then
          echo "Error: runtime dependency '${dep.name}' not found in $out/${npmRuntimeConfig.packageJsonPath}" >&2
          echo "Run: ./scripts/github-release.sh update ${config.pname}" >&2
          exit 1
        fi
        if [ "$artifactSpec" != "$runtimeSpec" ]; then
          echo "Error: runtime dependency '${dep.name}' is out of sync for ${config.pname}" >&2
          echo "  artifact: $artifactSpec" >&2
          echo "  runtime:  $runtimeSpec" >&2
          echo "Run: ./scripts/github-release.sh update ${config.pname}" >&2
          exit 1
        fi
      '') npmRuntimeConfig.syncFromArtifactPackageJson
    else
      "";

  npmRuntimeWrapperShell =
    if hasNpmRuntimeDeps && npmRuntimeConfig ? wrapExecutables then
      pkgs.lib.concatStringsSep "\n" (
        pkgs.lib.mapAttrsToList (
          executableName: wrapperConfig:
          let
            envLines = pkgs.lib.concatStringsSep "\n" (
              pkgs.lib.mapAttrsToList (envName: envValue: ''export ${envName}="${envValue}"'') (
                wrapperConfig.env or { }
              )
            );
            execPath = wrapperConfig.exec or "@out@/bin/${executableName}";
          in
          ''
            cat > "$out/bin/${executableName}" <<'EOF'
            #!${pkgs.runtimeShell}
            ${envLines}
            exec "${execPath}" "$@"
            EOF
            substituteInPlace "$out/bin/${executableName}" --replace-fail @out@ "$out"
            chmod +x "$out/bin/${executableName}"
          ''
        ) npmRuntimeConfig.wrapExecutables
      )
    else
      "";

  npmRuntimeInstallPhase = pkgs.lib.optionalString hasNpmRuntimeDeps ''
    ${npmRuntimeValidation}

    if [ ! -d "${npmRuntimeDeps}/node_modules" ]; then
      echo "Error: npm runtime deps for ${config.pname} did not produce node_modules" >&2
      exit 1
    fi

    mkdir -p "$out/${npmRuntimeConfig.nodeModulesPath or "libexec/${config.pname}/node_modules"}"
    cp -R "${npmRuntimeDeps}/node_modules/." "$out/${
      npmRuntimeConfig.nodeModulesPath or "libexec/${config.pname}/node_modules"
    }/"

    ${npmRuntimeWrapperShell}
  '';

in
pkgs.stdenv.mkDerivation {
  pname = config.pname;
  version = versionData.version;

  src = pkgs.fetchurl {
    url = platformData.url;
    sha256 = platformData.sha256;
  };

  nativeBuildInputs =
    (if isZip then [ pkgs.unzip ] else [ ])
    ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
      pkgs.autoPatchelfHook
    ];

  buildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux [
    pkgs.stdenv.cc.cc.lib
  ];

  unpackPhase =
    if format == "executable" then
      ''
        cp "$src" "${binaryName}"
      ''
    else if format != "archive" then
      throw "Unknown format '${format}' for ${config.pname}. Expected 'archive' or 'executable'."
    else if isTarGz then
      ''
        tar xzf $src
      ''
    else if isZip then
      ''
        unzip $src
      ''
    else
      throw "Unsupported archive format for ${platformData.url}. If the asset is a bare executable, set \"format\": \"executable\" in its config.";

  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    mkdir -p $out/bin
  ''
  + (
    if installMode == "binary" then
      ''
        # Search common locations for the binary
        if [ -f "${binaryName}" ]; then
          cp "${binaryName}" "$out/bin/${installedBinaryName}"
        elif [ -f "bin/${binaryName}" ]; then
          cp "bin/${binaryName}" "$out/bin/${installedBinaryName}"
        elif [ -f */"${binaryName}" ]; then
          cp */"${binaryName}" "$out/bin/${installedBinaryName}"
        else
          echo "Error: Could not find '${binaryName}' binary in extracted archive"
          echo "Archive contents:"
          find . -type f | head -50
          exit 1
        fi

        chmod +x "$out/bin/${installedBinaryName}"
      ''
    else if installMode == "directory" then
      ''
        # Copy the entire top-level directory from the archive. The binary stays
        # together with any sibling files it expects (e.g. package.json, assets,
        # bundled resources).
        mkdir -p "$out/libexec"

        # Find the top-level directory that contains the binary.
        srcDir=""
        if [ -f "${binaryName}" ]; then
          srcDir="."
        elif [ -f */"${binaryName}" ]; then
          srcDir=$(dirname */"${binaryName}")
        else
          echo "Error: Could not find '${binaryName}' binary in extracted archive"
          echo "Archive contents:"
          find . -type f | head -50
          exit 1
        fi

        cp -r "$srcDir" "$out/libexec/${config.pname}"
        chmod -R u+w "$out/libexec/${config.pname}"
        chmod +x "$out/libexec/${config.pname}/${binaryName}"

        # Wrapper script so the binary is reachable on PATH while still being
        # exec'd from its install directory (needed for sibling-file lookups).
        cat > "$out/bin/${installedBinaryName}" <<EOF
        #!/bin/sh
        exec "$out/libexec/${config.pname}/${binaryName}" "\$@"
        EOF
        chmod +x "$out/bin/${installedBinaryName}"
      ''
    else
      throw "Unknown installMode '${installMode}' for ${config.pname}. Expected 'binary' or 'directory'."
  )
  + npmRuntimeInstallPhase;

  meta = {
    description = config.meta.description or "${config.pname} (from GitHub releases)";
    homepage = config.meta.homepage or "https://github.com/${config.owner}/${config.repo}";
    inherit license;
    platforms = builtins.attrNames versionData.platforms;
    mainProgram = installedBinaryName;
  };
}
