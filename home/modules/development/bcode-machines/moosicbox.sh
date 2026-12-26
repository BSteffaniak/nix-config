#!/usr/bin/env bash
# What the checkout this runs in needs to be built and tested. Needs Bcode's layer rust.sh.
set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:/usr/local/cargo/bin:$PATH"

sudo apt-get update -q
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q \
    build-essential clang cmake curl ffmpeg jq libclang-dev pkg-config python3 unzip xz-utils \
    libasound2-dev libjack-jackd2-dev libpulse-dev \
    liblua5.4-dev libsqlite3-dev libssl-dev libvips-dev \
    libayatana-appindicator3-dev libgtk-3-dev librsvg2-dev libsoup-3.0-dev libwebkit2gtk-4.1-dev \
    libgl1-mesa-dev libglu1-mesa-dev libpango1.0-dev libwayland-dev libx11-dev libxcursor-dev \
    libxext-dev libxfixes-dev libxft-dev libxinerama-dev libxkbcommon-dev libxrender-dev

# In the system's directories, so that no build needs a variable to find it.
if [ ! -e /usr/local/lib/libduckdb.so ]; then
    work=$(mktemp -d)
    case $(uname -m) in aarch64) arch=arm64 ;; *) arch=amd64 ;; esac
    curl -fsSL -o "$work/duckdb.zip" "https://github.com/duckdb/duckdb/releases/download/v1.5.0/libduckdb-linux-$arch.zip"
    unzip -q "$work/duckdb.zip" -d "$work"
    sudo install -m 644 "$work"/duckdb.h "$work"/duckdb.hpp /usr/local/include/
    sudo install -m 755 "$work/libduckdb.so" /usr/local/lib/
    sudo ldconfig
    rm -rf "$work"
fi

rustup component add clippy rustfmt llvm-tools-preview
if command -v npm >/dev/null && ! command -v pnpm >/dev/null; then sudo npm install --global --no-fund --no-audit pnpm; fi

# The Tauri app includes this directory when it is compiled.
mkdir -p packages/app/tauri/hyperchad_gen
trim-target
cargo fetch --locked
df -h "$HOME" | tail -1
