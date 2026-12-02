# Bcode's bundled OCR (`bcode_tesseract_sys`) downloads Leptonica, Tesseract
# and tessdata from its build.rs. Every artifact is pinned by URL and sha256 in
# the catalog shipped with the source, so fetch them all here (no extra hashes
# to maintain) and serve them as the content-addressed artifact cache the build
# script reads: <sha256><extension>.
{
  pkgs,
  source,
  pname,
  ...
}:
let
  inherit (pkgs) lib;
  catalog = builtins.fromTOML (
    builtins.readFile (source.src + "/packages/tesseract-sys/bundled/catalog.generated.toml")
  );

  # Mirrors artifact_extension in packages/tesseract-sys/build.rs.
  extension =
    url:
    if lib.hasSuffix ".zip" url then
      ".zip"
    else if lib.hasSuffix ".traineddata" url then
      ".traineddata"
    else
      ".bin";

  artifacts = lib.unique (
    lib.attrValues catalog.leptonica
    ++ map (entry: removeAttrs entry [ "leptonica" ]) (lib.attrValues catalog.tesseract)
    ++ lib.attrValues catalog.tessdata.best.languages
  );

  cache = pkgs.linkFarm "${pname}-tesseract-artifacts" (
    map (artifact: {
      name = "${artifact.sha256}${extension artifact.url}";
      path = pkgs.fetchurl { inherit (artifact) url sha256; };
    }) artifacts
  );
in
{
  apply =
    pkg:
    pkg.overrideAttrs (old: {
      BCODE_TESSERACT_ARTIFACT_CACHE = cache;
      # Extracted sources are copied here; must be writable, so keep it in the build tree.
      BCODE_TESSERACT_SOURCE_CACHE = ".cache/bcode-tesseract-sources";
      BCODE_TESSERACT_OFFLINE = "1";
      passthru = (old.passthru or { }) // {
        tesseractArtifacts = cache;
      };
    });
}
