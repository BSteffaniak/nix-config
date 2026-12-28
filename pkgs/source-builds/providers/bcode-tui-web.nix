# Bcode's web renderer embeds a browser TUI (a wasm build of bcode_tui_web
# plus JS glue) from BCODE_TUI_WEB_BUNDLE, and embeds nothing when it is
# unset. Upstream builds it with scripts/build-tui-web.sh, which installs
# wasm-bindgen-cli and pins clang at build time; this mirrors that script
# offline from the package's own vendored crates.
{
  pkgs,
  fetchCargoVendor,
  source,
  pname,
  requireHash,
  ...
}:
let
  inherit (pkgs) lib;

  lockedPackages = (builtins.fromTOML (builtins.readFile (source.src + "/Cargo.lock"))).package;
  locked =
    name:
    let
      matches = builtins.filter (p: p.name == name) lockedPackages;
    in
    if builtins.length matches == 1 then
      builtins.head matches
    else
      throw "${pname}: expected exactly one ${name} in Cargo.lock, found ${toString (builtins.length matches)}";

  # The CLI must match the wasm-bindgen ABI in Cargo.lock exactly.
  bindgenVersion = (locked "wasm-bindgen").version;
  bindgenSrc =
    hash:
    pkgs.fetchCrate {
      pname = "wasm-bindgen-cli";
      version = bindgenVersion;
      inherit hash;
    };
  bindgenDeps =
    hash:
    fetchCargoVendor {
      name = "wasm-bindgen-cli-${bindgenVersion}";
      src = bindgenSrc (requireHash "tuiWebBindgenSrcHash");
      inherit hash;
    };
in
{
  hashFields = {
    tuiWebBindgenSrcHash = bindgenSrc;
    tuiWebBindgenCargoHash = bindgenDeps;
  };
  hashFieldOrder = [
    "tuiWebBindgenSrcHash"
    "tuiWebBindgenCargoHash"
  ];

  apply =
    pkg:
    let
      wasmBindgen = pkgs.buildWasmBindgenCli {
        version = bindgenVersion;
        src = bindgenSrc (requireHash "tuiWebBindgenSrcHash");
        cargoDeps = bindgenDeps (requireHash "tuiWebBindgenCargoHash");
      };
      toolchain = pkgs.rustStable.override { targets = [ "wasm32-unknown-unknown" ]; };
      platform = pkgs.makeRustPlatform {
        cargo = toolchain;
        rustc = toolchain;
      };
      bmuxSource = (locked "bmux_web_renderer").source or "unknown";

      bundle = platform.buildRustPackage {
        pname = "${pname}-tui-web";
        version = "unstable";
        inherit (source) src;
        # Same workspace and Cargo.lock as the package itself.
        inherit (pkg) cargoDeps;
        nativeBuildInputs = [
          wasmBindgen
          pkgs.python3
        ];
        doCheck = false;
        dontCargoInstall = true;

        buildPhase = ''
          runHook preBuild

          only() {
            local matches
            matches=$(find "$cargoDeps/" -mindepth 1 -maxdepth 3 -type d -name "$1-*")
            if [ "$(printf '%s\n' "$matches" | grep -c .)" != 1 ]; then
              echo "expected exactly one vendored $1 crate, found:" >&2
              printf '%s\n' "$matches" >&2
              exit 1
            fi
            printf '%s\n' "$matches"
          }

          # Tree-sitter grammars compile C for wasm32 with the freestanding
          # headers tree-sitter-language ships; no WASI sysroot.
          headers="$(only tree-sitter-language)/wasm/include"
          export CC_wasm32_unknown_unknown=${pkgs.llvmPackages.clang-unwrapped}/bin/clang
          export AR_wasm32_unknown_unknown=${pkgs.llvmPackages.llvm}/bin/llvm-ar
          export CFLAGS_wasm32_unknown_unknown="--target=wasm32-unknown-unknown -I$headers"
          export RUSTFLAGS="''${RUSTFLAGS-} --remap-path-prefix=$NIX_BUILD_TOP=/build"

          cargo build --frozen --release -p bcode_tui_web \
            --target wasm32-unknown-unknown --features wasm

          bridge="$(only bmux_web_renderer)/browser/interactive-surface.js"
          mkdir -p "$out"
          wasm-bindgen target/wasm32-unknown-unknown/release/bcode_tui_web.wasm \
            --target web --out-dir "$out" --out-name bcode_tui_web --no-typescript
          cp packages/tui-web/browser/index.html packages/tui-web/browser/bootstrap.js "$out/"
          cp packages/tui-web/src/{browser-session,session-list,launch-token}.js "$out/"
          cp "$bridge" "$out/interactive-surface.js"

          # Manifest exactly as scripts/build-tui-web.sh writes it.
          python3 - "$out" ${lib.escapeShellArg bindgenVersion} ${lib.escapeShellArg bmuxSource} "$(command -v wasm-bindgen)" <<'PY'
          import hashlib,json,pathlib,sys
          root=pathlib.Path(sys.argv[1])
          files={p.name:{"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"bytes":p.stat().st_size} for p in sorted(root.iterdir()) if p.is_file()}
          required={"index.html","bootstrap.js","browser-session.js","session-list.js","launch-token.js","interactive-surface.js","bcode_tui_web.js","bcode_tui_web_bg.wasm"}
          assert files.keys()==required, f"unexpected artifact files: {sorted(files)}"
          identity=hashlib.sha256(json.dumps(files,sort_keys=True,separators=(",",":")).encode()).hexdigest()
          manifest={"schema_version":2,"protocol":{"session_view":1,"browser_bridge":1,"canvas":1},"artifact_sha256":identity,"wasm_bindgen_version":sys.argv[2],"bmux_source":sys.argv[3],"wasm_bindgen_cli_sha256":hashlib.sha256(pathlib.Path(sys.argv[4]).read_bytes()).hexdigest(),"files":files}
          (root/"manifest.json").write_text(json.dumps(manifest,sort_keys=True,indent=2)+"\n")
          PY

          runHook postBuild
        '';
        installPhase = "true";
      };
    in
    pkg.overrideAttrs (old: {
      BCODE_TUI_WEB_BUNDLE = bundle;
      passthru = (old.passthru or { }) // {
        tuiWeb = bundle;
        inherit wasmBindgen;
      };
    });
}
