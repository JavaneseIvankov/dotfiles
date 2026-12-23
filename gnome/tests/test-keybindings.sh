#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SCRIPT="$SCRIPT_DIR/apply-keybindings.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home"
export HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" MOCK_LOG="$TMP/log"
: > "$MOCK_LOG"
cat > "$TMP/bin/gsettings" <<'MOCK'
#!/usr/bin/env bash
printf 'gsettings %s\n' "$*" >> "$MOCK_LOG"
case "$1" in
  list-schemas) printf '%s\n' org.gnome.desktop.wm.keybindings org.gnome.shell.keybindings org.gnome.settings-daemon.plugins.media-keys org.gnome.mutter.keybindings; exit 0 ;;
  list-relocatable-schemas) printf '%s\n' org.gnome.settings-daemon.plugins.media-keys.custom-keybinding; exit 0 ;;
  list-keys) case "$2" in
    org.gnome.desktop.wm.keybindings) printf '%s\n' close minimize show-desktop switch-windows switch-windows-backward switch-applications switch-applications-backward switch-input-source switch-input-source-backward ;;
    org.gnome.mutter.keybindings) printf '%s\n' switch-monitor ;;
    org.gnome.shell.keybindings) printf '%s\n' switch-input-source switch-input-source-backward ;;
    org.gnome.settings-daemon.plugins.media-keys|org.gnome.settings-daemon.plugins.media-keys.custom-keybinding) printf '%s\n' custom-keybindings name command binding ;;
    *) exit 1 ;;
  esac; exit 0 ;;
  get) printf "['<Alt>q']\n"; exit 0 ;;
  set) printf 'WRITE gsettings %s\n' "$*" >> "$MOCK_LOG"; exit 0 ;;
  *) exit 2 ;;
esac
MOCK
cat > "$TMP/bin/dconf" <<'MOCK'
#!/usr/bin/env bash
printf 'dconf %s\n' "$*" >> "$MOCK_LOG"
case "$1" in read) printf "['<Alt>d']\n" ;; write) printf 'WRITE dconf %s\n' "$*" >> "$MOCK_LOG" ;; *) exit 2 ;; esac
MOCK
cat > "$TMP/bin/hyprwhspr-id" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$SCRIPT" ]] || fail 'script missing'

# Status reads settings only.
: > "$MOCK_LOG"
XDG_CURRENT_DESKTOP=GNOME bash "$SCRIPT" status >/dev/null
! grep -q '^WRITE ' "$MOCK_LOG" || fail 'status wrote a setting'

# Dry-run must not write settings or create backup.
: > "$MOCK_LOG"
XDG_CURRENT_DESKTOP=GNOME bash "$SCRIPT" apply --dry-run >/dev/null
! grep -q '^WRITE ' "$MOCK_LOG" || fail 'dry-run wrote a setting'
[[ ! -e "$XDG_STATE_HOME/dotfiles-gnome-keybindings" ]] || fail 'dry-run created backup state'

# Apply without GNOME must fail before writes.
: > "$MOCK_LOG"
if env -u XDG_CURRENT_DESKTOP bash "$SCRIPT" apply --dry-run >/dev/null 2>&1; then fail 'apply accepted non-GNOME session'; fi
! grep -q '^WRITE ' "$MOCK_LOG" || fail 'failed apply wrote a setting'

# Reset without a snapshot must fail.
if XDG_CURRENT_DESKTOP=GNOME bash "$SCRIPT" reset --dry-run >/dev/null 2>&1; then fail 'reset accepted missing snapshot'; fi

printf 'PASS: keybinding script read-only and dry-run checks\n'
