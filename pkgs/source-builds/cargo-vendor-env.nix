# Environment for the network-facing Cargo vendor fetch, shared by
# overlays/source-builds.nix and scripts/source-build.sh.
{
  PYTHONPATH = "${./cargo-vendor-sitecustomize}";
  # gitlab.xiph.org is unreliable; fetch the same commits from GitHub.
  GIT_CONFIG_COUNT = "1";
  GIT_CONFIG_KEY_0 = "url.https://github.com/xiph/.insteadOf";
  GIT_CONFIG_VALUE_0 = "https://gitlab.xiph.org/xiph/";
}
