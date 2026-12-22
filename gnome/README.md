# GNOME Keybindings

Tracked GNOME vanilla keybinding mapping with explicit apply and restore. No settings change automatically.

## Commands

```sh
./gnome/apply-keybindings.sh status
./gnome/apply-keybindings.sh apply --dry-run
./gnome/apply-keybindings.sh apply
./gnome/apply-keybindings.sh reset --dry-run
./gnome/apply-keybindings.sh reset
```

`status` is read-only. `apply --dry-run` validates prerequisites and reports intended changes without writes. `apply` changes GNOME settings and saves a dconf snapshot first. `reset` restores snapshot. Run only after reviewing mapping in [`keybindings.md`](keybindings.md).

## Backup

State stored outside repository at `${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-gnome-keybindings/`, mode 0700; snapshot files mode 0600. Snapshot covers affected GNOME keybinding subtrees. Keep it until restore succeeds. Do not delete it if apply or reset reports an error.

## Scope and limitations

Applies `Super+q` close, `Super+d` show desktop, `Super+n/p` recent-window cycling, clears minimize on `Super+h`, gives `Super+Space` to `hyprwhspr-id record toggle`, preserves GNOME app switcher and unrelated bindings. `Super+p` is removed from switch-monitor; `XF86Display` remains. Review `keybindings.md` for unsupported Niri actions.

No autostart, install hook, compositor/Kanata edits, or SSOT changes. Script requires active GNOME session, `gsettings`, `dconf`, and `hyprwhspr-id` on PATH for apply.
