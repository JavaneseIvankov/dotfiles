#!/usr/bin/env bash
# Build the niri-taskbar Waybar CFFI module (cffi/niri-taskbar) from source.
#
#   build-niri-taskbar.sh          build (if needed) and install the .so
#   build-niri-taskbar.sh --force  rebuild even if the pinned build is installed
#
# Upstream: https://github.com/LawnGnome/niri-taskbar
# PR #7 plus the per-output activation fix. This revision targets Niri 26.04.
set -euo pipefail

repo=https://github.com/JavaneseIvankov/niri-taskbar.git
REV=7b86a2b92ac768a92de4f3bb856e3724aeb5b915

src="${XDG_DATA_HOME:-$HOME/.local/share}/src/niri-taskbar"
dest="$HOME/.local/lib/waybar/libniri_taskbar.so"
stamp="$dest.build"
want="$REV"

if [[ "${1:-}" != "--force" && -f "$dest" && "$(cat "$stamp" 2>/dev/null)" == "$want" ]]; then
  echo "niri-taskbar up to date ($want)"
  exit 0
fi

command -v cargo >/dev/null || { echo "cargo not found" >&2; exit 1; }
pkg-config --exists gtk+-3.0 || { echo "gtk3 development files missing (gtk3-devel)" >&2; exit 1; }

if [[ ! -d "$src/.git" ]]; then
  mkdir -p "$(dirname "$src")"
  git clone --quiet "$repo" "$src"
fi
git -C "$src" rev-parse --verify --quiet "$REV^{commit}" >/dev/null ||
  git -C "$src" fetch --quiet "$repo" "$REV"

# Build a disposable copy without discarding local changes in the clone.
export CARGO_TARGET_DIR="$src/target"
build_dir=$(mktemp -d)
trap 'rm -rf -- "$build_dir"' EXIT
git -C "$src" archive "$REV" | tar -x -C "$build_dir"
cargo build --release --manifest-path "$build_dir/Cargo.toml"

mkdir -p "$(dirname "$dest")"
# Install to a temp name and rename: Waybar keeps the old .so mapped, and
# overwriting a mapped library in place can crash the running bar.
install -m 0755 "$CARGO_TARGET_DIR/release/libniri_taskbar.so" "$dest.new"
mv -f "$dest.new" "$dest"
printf '%s\n' "$want" >"$stamp"
echo "installed $dest ($want); restart Waybar to load it"
