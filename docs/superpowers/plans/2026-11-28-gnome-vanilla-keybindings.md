# GNOME Vanilla Keybindings Implementation Plan

> **For agentic workers:** Follow this plan task-by-task. Keep changes scoped to GNOME module.

**Goal:** Add tracked GNOME vanilla keybinding mapping with read-only status and explicit apply/reset operations.

**Architecture:** Declarative desired state lives in script; docs explain mapping. Script snapshots old settings outside repo before apply. No autostart or install.sh integration.

**Tech Stack:** Bash, gsettings, dconf.

---

## Files
- Create: `gnome/README.md` — usage and safety.
- Create: `gnome/keybindings.md` — mapping and unsupported actions.
- Create: `gnome/apply-keybindings.sh` — status/apply/reset.
- Create: `gnome/.gitignore` — local state safeguard.
- Do not modify: `install.sh`, `specs/keymaps.md`, Kanata or compositor configs.

### Task 1: Document mapping

**Files:** Create `gnome/keybindings.md`

- [ ] Record `Super+q` close, `Super+d` show desktop, `Super+h` unbound minimize, `Super+Space` dictation via `hyprwhspr-id record toggle`, `Super+n/p` next/previous window switcher, retain `Super+Tab` and `Shift+Super+Tab` app switcher.
- [ ] Record that `Super+p` is removed from Mutter switch-monitor binding; replacement remains unset pending choice.
- [ ] Record unsupported Niri actions: directional focus/move, sizing, grouping, floating, workspace reorder, Niri overview, custom launcher/leader actions.
- [ ] State workspace-number mappings are out of current scope.

### Task 2: Write tests first

**Files:** Create `gnome/tests/test-keybindings.sh`

- [ ] Use fake `gsettings` and `dconf` commands with temporary `HOME` and `PATH`.
- [ ] Test status performs no writes; dry-run performs no writes; invalid key/schema fails before writes; reset requires a snapshot; snapshot permissions are private; apply without GNOME session fails.
- [ ] Run `bash gnome/tests/test-keybindings.sh`; confirm expected failure because implementation is absent.

### Task 3: Implement script

**Files:** Create `gnome/apply-keybindings.sh`

- [ ] Implement `status`, `apply [--dry-run]`, `reset [--dry-run]`; no implicit apply.
- [ ] Validate GNOME session, schemas/keys, and `hyprwhspr-id` executable before any mutation.
- [ ] Desired keys: WM `close=<Super>q`, `show-desktop=<Super>d`, `minimize=[]`, `switch-windows=<Super>n`, `switch-windows-backward=<Super>p`; Mutter `switch-monitor` removes `<Super>p` but preserves other values; move input-source from `<Super>space` while preserving `XF86Keyboard`; custom binding `<Super>space` runs `hyprwhspr-id record toggle`; preserve app switcher bindings.
- [ ] Preserve unrelated custom-keybinding entries and avoid duplicate dictation entries on repeated apply.
- [ ] Snapshot exact prior values before first write to `${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-gnome-keybindings/`; directory mode 700, file mode 600. State stays outside repo.
- [ ] Validate all planned writes before changing any setting. Apply in deterministic order. Status displays drift without writes.
- [ ] Reset restores exact snapshot; remove snapshot only after full successful restore.

### Task 4: Verify

- [ ] Run script tests; all pass.
- [ ] Run `bash -n` for script and tests; run shellcheck if installed.
- [ ] Run `status` on current session and `apply --dry-run`; confirm no changes.
- [ ] Compare affected `gsettings` values before/after dry-run.
- [ ] Never run real apply without separate explicit authorization.

### Task 5: README and final review

**Files:** Create `gnome/README.md`, `gnome/.gitignore`

- [ ] Document commands, state path, explicit apply semantics, rollback, and vanilla GNOME limitations.
- [ ] Keep `.gitignore` limited to accidental local state/backups; canonical state is outside repo.
- [ ] Confirm no SSOT or install integration changes.
- [ ] Report tests and runtime checks accurately; do not claim settings were applied.
