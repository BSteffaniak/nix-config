# BMUX's Mermaid renderer embeds a wasm guest that its build.rs would build
# with a nested, networked `cargo build`. Build it from the renderer this
# package vendors and pass it through BMUX_MERMAID_WASM_PATH. Required for
# every package that depends on `bmux_mermaid_render`.
{
  pkgs,
  fetchCargoVendor,
  cargoDeps,
  pname,
  requireHash,
  ...
}:
let
  mermaidGuest = import ../bmux-mermaid-guest.nix { inherit pkgs fetchCargoVendor; };
  name = "${pname}-mermaid-guest";
  guestSource = mermaidGuest.vendoredSource cargoDeps;
in
{
  hashFields.mermaidGuestCargoHash =
    hash:
    mermaidGuest.vendor {
      inherit name hash;
      source = guestSource;
    };

  apply =
    pkg:
    let
      guest = mermaidGuest.build {
        inherit name;
        source = guestSource;
        hash = requireHash "mermaidGuestCargoHash";
        toolchain = pkgs.rustStable;
      };
    in
    pkg.overrideAttrs (old: {
      BMUX_MERMAID_WASM_PATH = "${guest}/lib/mermaid.wasm";
      passthru = (old.passthru or { }) // {
        mermaidGuest = guest;
      };
    });
}
