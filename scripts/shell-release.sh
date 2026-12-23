#!/usr/bin/env bash
# Keep the Quickshell shell used every day apart from the one being developed.
#
#   shell-release.sh promote [commit]  test, then make a committed version the daily one
#   shell-release.sh rollback          go back to the version used before
#   shell-release.sh status            show the daily and previous versions
#   shell-release.sh path              print the path to run with `qs -p`
#
# A release is a read-only export of quickshell/ from one commit, so editing the
# repository never changes the running shell.
set -euo pipefail

repo="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
base="${SHELL_RELEASE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles-shell}"
current="$base/current"
previous="$base/previous"

tmp="" # global: the EXIT trap runs after promote() returns

die() { echo "shell-release: $*" >&2; exit 1; }
name_of() { if [[ -L "$1" ]]; then basename "$(readlink "$1")"; else echo none; fi; }
# Replace a symlink in one step, so there is never a moment without a valid shell.
point() { ln -sfn "$2" "$1.new"; mv -Tf "$1.new" "$1"; }
# Load the new version if the shell is in use. Never for a test directory.
restart_shell() {
  [[ -z "${SHELL_RELEASE_DIR:-}" ]] || return 0
  # Not running, or not installed yet: nothing to restart.
  systemctl --user --quiet is-active dotfiles-shell.service || return 0
  systemctl --user restart dotfiles-shell.service
}

promote() {
  local commit release
  commit="$(git -C "$repo" rev-parse --verify --short=12 "${1:-HEAD}^{commit}")" || die "unknown commit: ${1:-HEAD}"
  release="$base/releases/$commit"
  [[ "$(name_of "$current")" != "$commit" ]] || { echo "already the daily version: $commit"; return; }

  if [[ ! -d "$release" ]]; then
    # Test the exact commit, not whatever is in the working tree.
    # Staged beside the releases so the final move is a rename, not a copy.
    mkdir -p "$base/releases"
    tmp="$(mktemp -d "$base/.staging-XXXXXX")"
    trap 'chmod -R u+w "$tmp" 2>/dev/null; rm -rf -- "$tmp"' EXIT
    git -C "$repo" archive "$commit" | tar -x -C "$tmp"
    "${SHELL_RELEASE_TEST:-$tmp/tests/run-tests.sh}" --smoke >"$tmp/test.log" 2>&1 || {
      tail -n 25 "$tmp/test.log" >&2
      die "tests failed for $commit; the daily version is unchanged"
    }
    chmod -R a-w "$tmp/quickshell"
    chmod u+w "$tmp/quickshell"
    mv -T "$tmp/quickshell" "$release"
    chmod a-w "$release"
  fi

  if [[ -L "$current" ]]; then point "$previous" "$(readlink "$current")"; fi
  point "$current" "releases/$commit"
  restart_shell
  echo "daily version: $commit (previous: $(name_of "$previous"))"
}

rollback() {
  local now back
  [[ -L "$previous" ]] || die "no previous version to go back to"
  [[ -d "$previous/" ]] || die "previous version is missing: $(name_of "$previous")"
  now="$(readlink "$current")"
  back="$(readlink "$previous")"
  point "$current" "$back"
  point "$previous" "$now"
  restart_shell
  echo "daily version: $(name_of "$current") (previous: $(name_of "$previous"))"
}

case "${1:-status}" in
  promote) promote "${2:-HEAD}" ;;
  rollback) rollback ;;
  status) echo "daily: $(name_of "$current")"; echo "previous: $(name_of "$previous")" ;;
  path) [[ -d "$current/" ]] || die "nothing promoted yet"; echo "$current" ;;
  *) sed -n '2,8p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
