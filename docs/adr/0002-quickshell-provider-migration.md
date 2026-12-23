# ADR-0002: Quickshell adoption is a reversible provider migration

Status: accepted
Date: 2026-12-20

## Context

The desktop currently runs waybar (bar) and wlr-which-key (leader menu) as providers for `$BAR_TOGGLER` and `$CHORD_HELPER`. Replacing them with quickshell touches `niri/config.kdl` startup and keybindings, which is the highest-risk part of the port: a broken bar or leader menu removes access to core UI at session start.

The SSOT (Law 1) separates capability (`$CHORD_HELPER`) from provider, so the swap is a provider change, not a keymap change. The migration must be reversible without editing niri config again.

## Decision

1. **One provider switch, one state file.** `scripts/shell-provider.sh {quickshell|waybar|status}` writes `~/.config/dotfiles/shell-provider` and starts/stops the matching bar process. Rollback is one command; no config edit, no session restart.
2. **niri dispatches through wrappers, not binaries.** Startup calls `~/scripts/shell-provider.sh start`; `Super+E` calls `~/scripts/leader-menu.sh`, which routes to `qs ipc call leader toggle` or `wlr-which-key` based on the state file. This is the only niri change, made once.
3. **SSOT records the alternate provider additively.** `specs/keymaps.md` Section 2 gains quickshell as a documented provider for `$CHORD_HELPER` and `$BAR_TOGGLER`; Section 3/4 keymaps are untouched.
4. **Deploy order:** refactor (ADR-0001) → wrapper scripts + tests → SSOT note → `install.sh` symlink → niri wrapper swap → live verify → keep waybar config intact for rollback.
5. **Rollback is tested, not just documented.** The smoke harness asserts both provider modes start the expected surface, and `shell-provider.sh status` reports the active mode.

## Consequences

- `install.sh` gains the quickshell symlink plus the two scripts (already covered by the `scripts/` symlink).
- `niri/config.kdl` diff is two lines, both wrapper calls; `niri validate` still gates it.
- `waybar/` and `wlr-which-key/` stay in the repo as the fallback provider.
- The live session can be reverted in one command if the shell misbehaves.

## Amendment (2026-12-22)

The bar and the leader menu move at different times, so they do not share one switch. `scripts/leader-menu.sh {on|off|status}` replaces `shell-provider.sh` for the leader menu, and the `dotfiles-shell.service` user unit replaces the state file: enabled means Quickshell. When the shell is off, broken or stuck, `Super+E` opens `wlr-which-key` by itself. The bar gets its own switch when it is ready; until then it shows only with `SHELL_BAR=1`.

## Amendment (2026-12-23)

The bar has its own switch: `scripts/bar.sh use {quickshell|waybar}`. It replaces the planned `shell-provider.sh` and the `SHELL_BAR=1` preview. niri calls `bar.sh sync` at startup and the shell's unit calls it after every start, so exactly one bar is on screen even when the shell is missing, broken or rolled back to a version without a bar.
