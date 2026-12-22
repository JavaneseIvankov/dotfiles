#!/usr/bin/env bash
set -euo pipefail

WM=org.gnome.desktop.wm.keybindings
SHELL=org.gnome.shell.keybindings
MUTTER=org.gnome.mutter.keybindings
MEDIA=org.gnome.settings-daemon.plugins.media-keys
CUSTOM_SCHEMA=$MEDIA.custom-keybinding
CUSTOM_PATH=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/dotfiles-dictation/
CUSTOM="$CUSTOM_SCHEMA:$CUSTOM_PATH"
STATE_DIR="${XDG_STATE_HOME:-${HOME:?HOME is required}/.local/state}/dotfiles-gnome-keybindings"
STATE_FILE=$STATE_DIR/applied.marker

usage() { echo "Usage: $0 {status|apply [--dry-run]|reset [--dry-run]}"; }
need() { command -v "$1" >/dev/null || { echo "Missing command: $1" >&2; exit 1; }; }
require_gnome() {
  [[ ${XDG_CURRENT_DESKTOP:-} == *GNOME* ]] || { echo 'Active session is not GNOME; refusing settings operation.' >&2; exit 1; }
}
validate_key() {
  local schema=$1 key=$2
  gsettings list-keys "$schema" | grep -Fxq "$key" || { echo "Missing key: $schema $key" >&2; return 1; }
}

status() {
  local path key current
  for path in \
    "$WM close|['<Super>q']" \
    "$WM show-desktop|['<Super>d']" \
    "$WM minimize|@as []" \
    "$WM switch-windows|['<Super>n']" \
    "$WM switch-windows-backward|['<Super>p']" \
    "$MUTTER switch-monitor|without-super-p" \
    "$WM switch-input-source|without-super-space" \
    "$WM switch-input-source-backward|without-super-space"; do
    local schema=${path%% *} remainder=${path#* }
    key=${remainder%%|*}; local desired=${remainder#*|}
    current=$(gsettings get "$schema" "$key")
    if [[ $desired == without-* ]]; then
      local chord="'<Super>p'"
      [[ $key == switch-input-source* ]] && chord="'<Super>space'"
      [[ $current == *"$chord"* ]] || desired='OK (conflict released)'
    fi
    printf '%-72s desired=%-30s current=%s\n' "$schema $key" "$desired" "$current"
  done
  printf 'Dictation binding entry: %s\n' "$(gsettings get "$MEDIA" custom-keybindings)"
  if gsettings list-relocatable-schemas | grep -Fxq "$CUSTOM_SCHEMA"; then
    for key in name command binding; do
      printf 'custom %s: %s\n' "$key" "$(gsettings get "$CUSTOM" "$key")"
    done
  else
    echo "Custom binding schema unavailable: $CUSTOM_SCHEMA"
  fi
}

validate_apply() {
  require_gnome
  need gsettings; need dconf; need hyprwhspr-id
  gsettings list-schemas | grep -Fxq "$WM" || { echo "Missing schema: $WM" >&2; exit 1; }
  gsettings list-schemas | grep -Fxq "$MUTTER" || { echo "Missing schema: $MUTTER" >&2; exit 1; }
  gsettings list-schemas | grep -Fxq "$MEDIA" || { echo "Missing schema: $MEDIA" >&2; exit 1; }
  for pair in "$WM close" "$WM show-desktop" "$WM minimize" "$WM switch-windows" "$WM switch-windows-backward" "$WM switch-input-source" "$WM switch-input-source-backward" "$MUTTER switch-monitor" "$MEDIA custom-keybindings"; do
    validate_key "${pair%% *}" "${pair#* }" || exit 1
  done
  gsettings list-relocatable-schemas | grep -Fxq "$CUSTOM_SCHEMA" || { echo "Missing relocatable schema: $CUSTOM_SCHEMA" >&2; exit 1; }
  for key in name command binding; do validate_key "$CUSTOM_SCHEMA" "$key" || exit 1; done
  local current_custom
  current_custom=$(gsettings get "$MEDIA" custom-keybindings)
  if [[ $current_custom == *"$CUSTOM_PATH"* ]]; then
    local command binding
    command=$(gsettings get "$CUSTOM" command)
    binding=$(gsettings get "$CUSTOM" binding)
    [[ $command == "'hyprwhspr-id record toggle'" && $binding == "'<Super>space'" ]] || {
      echo "Custom path already occupied by a different binding: $CUSTOM_PATH" >&2; exit 1;
    }
  fi
}

snapshot() {
  [[ ! -e $STATE_DIR ]] || { echo "Backup already exists: $STATE_DIR; reset or inspect it first." >&2; exit 1; }
  install -d -m 700 "$STATE_DIR"
  dconf dump /org/gnome/desktop/wm/keybindings/ > "$STATE_DIR/wm.dconf"
  dconf dump /org/gnome/mutter/keybindings/ > "$STATE_DIR/mutter.dconf"
  dconf dump /org/gnome/settings-daemon/plugins/media-keys/ > "$STATE_DIR/media-keys.dconf"
  : > "$STATE_FILE"
  chmod 600 "$STATE_DIR"/*
}

apply() {
  local dry=${1:-} old_custom new_custom input_next input_prev monitor
  validate_apply
  old_custom=$(gsettings get "$MEDIA" custom-keybindings)
  if [[ $old_custom == *"$CUSTOM_PATH"* ]]; then new_custom=$old_custom
  else
    new_custom=${old_custom%]}
    [[ $new_custom == '[' ]] && new_custom="['$CUSTOM_PATH']" || new_custom="$new_custom, '$CUSTOM_PATH']"
  fi
  input_next=$(gsettings get "$WM" switch-input-source | sed "s/, *'<Super>space'//;s/'<Super>space', *//;s/'<Super>space'//")
  input_prev=$(gsettings get "$WM" switch-input-source-backward | sed "s/, *'<Shift><Super>space'//;s/'<Shift><Super>space', *//;s/'<Shift><Super>space'//")
  monitor=$(gsettings get "$MUTTER" switch-monitor | sed "s/, *'<Super>p'//;s/'<Super>p', *//;s/'<Super>p'//")
  if [[ $dry == --dry-run ]]; then
    printf 'DRY RUN: set close/show-desktop, clear minimize, set Super+n/p switcher; release Super+p monitor and Super+Space input-source bindings; add dictation custom binding.\n'
    printf 'Input-source next: %s; previous: %s; switch-monitor: %s\n' "$input_next" "$input_prev" "$monitor"
    return
  fi
  snapshot
  gsettings set "$WM" close "['<Super>q']"
  gsettings set "$WM" show-desktop "['<Super>d']"
  gsettings set "$WM" minimize "@as []"
  gsettings set "$WM" switch-windows "['<Super>n']"
  gsettings set "$WM" switch-windows-backward "['<Super>p']"
  gsettings set "$WM" switch-input-source "$input_next"
  gsettings set "$WM" switch-input-source-backward "$input_prev"
  gsettings set "$MUTTER" switch-monitor "$monitor"
  gsettings set "$MEDIA" custom-keybindings "$new_custom"
  gsettings set "$CUSTOM" name "'Dictation (hyprwhspr-id)'"
  gsettings set "$CUSTOM" command "'hyprwhspr-id record toggle'"
  gsettings set "$CUSTOM" binding "'<Super>space'"
  echo "Applied. Snapshot: $STATE_FILE. Restore with '$0 reset'."
}

reset_settings() {
  local dry=${1:-}
  require_gnome; need dconf
  [[ -f $STATE_FILE ]] || { echo "No snapshot found: $STATE_FILE" >&2; exit 1; }
  if [[ $dry == --dry-run ]]; then echo "DRY RUN: restore dconf snapshot $STATE_FILE"; return; fi
  dconf reset -f /org/gnome/desktop/wm/keybindings/
  dconf load /org/gnome/desktop/wm/keybindings/ < "$STATE_DIR/wm.dconf"
  dconf reset -f /org/gnome/mutter/keybindings/
  dconf load /org/gnome/mutter/keybindings/ < "$STATE_DIR/mutter.dconf"
  dconf reset -f /org/gnome/settings-daemon/plugins/media-keys/
  dconf load /org/gnome/settings-daemon/plugins/media-keys/ < "$STATE_DIR/media-keys.dconf"
  rm -rf -- "$STATE_DIR"
  echo 'Restored prior GNOME keybindings.'
}

need gsettings; need dconf
case ${1:-} in
  status) status ;;
  apply) shift; [[ $# -le 1 && ( $# -eq 0 || $1 == --dry-run ) ]] || { usage >&2; exit 2; }; apply "${1:-}" ;;
  reset) shift; [[ $# -le 1 && ( $# -eq 0 || $1 == --dry-run ) ]] || { usage >&2; exit 2; }; reset_settings "${1:-}" ;;
  *) usage >&2; exit 2 ;;
esac
