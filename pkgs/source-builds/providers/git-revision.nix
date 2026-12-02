# Builds from a flake input have no .git, so build scripts that stamp the
# commit fall back to "unknown". Pass the locked revision through an
# environment variable the package reads instead.
#
#   { "name": "git-revision", "env": "BCODE_BUILD_GIT_REVISION" }
{
  source,
  package,
  options,
  ...
}:
let
  env = options.env or (throw "${package}: the git-revision provider needs an \"env\" option");
in
{
  apply =
    pkg:
    pkg.overrideAttrs {
      ${env} = source.rev;
    };
}
