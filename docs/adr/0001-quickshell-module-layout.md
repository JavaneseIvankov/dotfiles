# ADR-0001: Quickshell module layout (Caelestia-inspired, plugin-free)

Status: accepted
Date: 2026-12-20

## Context

The first iteration of the quickshell shell (tickets 01–03) grew organically: surfaces live under `quickshell/leader/` and `quickshell/bar/`, sharing state through relative imports and a `NiriState` component owned by the bar. Formatting logic sits in `quickshell/bar/Format.js`. This works, but it does not scale to the remaining semantic roles (`$NOTIFICATION_CENTER`, `$APP_LAUNCHER`, `$SCREEN_LOCKER`, hotkey overlay), and cross-surface state (workspaces, focused window, audio, power) would end up duplicated per surface.

Caelestia (caelestia-dots/shell) demonstrates a layout that scales for a quickshell desktop shell. We adopt its **patterns**, not its code, plugin, or build system.

## Decision

Adopt this layer structure under `quickshell/`:

```
quickshell/
├── shell.qml              # ShellRoot: env pragmas, module composition only
├── qmldir                 # module qs
├── services/              # stateful singletons: Niri, Audio, Power, Mpd, Time, Screens, ShellState, Paths
│   └── qmldir             # module qs.services
├── utils/                 # pure helpers: Format.js, Strings, Icons, Paths math
│   └── qmldir             # module qs.utils
├── components/            # reusable UI primitives: BarModule, Menu, StyledRect, Anim
│   └── qmldir             # module qs.components
├── modules/               # one directory per surface
│   ├── bar/
│   ├── leader/
│   └── qmldir             # module qs.modules
├── daemons/               # non-visual behaviors: IPC handlers, battery monitor, idle inhibit
│   └── qmldir             # module qs.daemons
└── generated/             # SSOT codegen output (roles, leader, hotkeys) — committed
```

Rules:

1. **`qs.*` imports, not relative paths.** Every module directory declares a `qmldir` with `module qs.<name>`. Files import `qs.services`, `qs.components`, etc. Verified working on quickshell 0.3.2 without any plugin.
2. **Services are `pragma Singleton` + Quickshell's `Singleton` base.** One service owns one external source (niri IPC, wpctl, /proc, /sys, MPD socket) and exposes typed `readonly property` values. No surface reads the source directly.
3. **Utils are pure.** No Process, no FileView, no compositor access. Safe for `qmltestrunner` offscreen.
4. **Components are presentation only.** They take `required property` inputs and emit signals; they never own external state.
5. **Modules are surfaces.** Each composes components and services; per-screen state goes through `ShellState`/`ScreenState`, not module globals.
6. **Daemons are headless.** IPC handlers, timers, and monitors live here so `shell.qml` stays a composition root.
7. **`pragma ComponentBehavior: Bound`** on every component that binds delegates or uses `required property`.
8. **Generated models stay the only SSOT contract.** QML never parses `specs/keymaps.md`; it reads `generated/*.json` through a `Config`-style singleton.
9. **No C++ plugin, no CMake, no external QML module.** Caelestia's `Caelestia`/`Caelestia.Config` plugin and system-wide CMake install are deliberately not adopted: this repo is dotfiles deployed by symlink, and adding a compiled dependency would break reproducibility (Law 2).
10. **Config is ours, not theirs.** Caelestia's `GlobalConfig`/`Tokens` theming singleton has no equivalent; styling tokens live in `quickshell/components/Tokens.qml` (or equivalent) as plain QML properties.

## Consequences

- Bar's `NiriState.qml` moves to `services/Niri.qml`; bar and leader both consume it.
- `bar/Format.js` moves to `utils/Format.js`.
- Surface files move under `modules/`; `shell.qml` keeps only composition.
- `qmllint` gains a repo `.qmllint.ini` (Caelestia pattern) rather than ad-hoc flags.
- Tests keep importing by path for pure modules; offscreen `qmltestrunner` remains the QML test seam.
- Deploy wiring (ticket 04) waits until this refactor lands, so the symlinked config path and `qs` module resolution are settled before the live swap.

## Amendment (2026-12-26)

What was built since then differs from the text above in three points, and this is how it stays:

- **A service may also hold state that surfaces share**, not only an external source: `MenuRequests` (which list is open), `BarState`, `Modes`, `Focus`. The names `ShellState`, `Mpd`, `Screens` and `BarModule` were never needed.
- **Services use each other in one direction only**, and neither services nor daemons import `qs.modules`. `tests/quickshell-layout.test.mjs` fails when they go round in a circle.
- **A service that grows a panel hands it over.** The rules of tracked time are in `utils/Focus.js`, what the panel lists in `utils/FocusPanel.js`, and what its keys do in `services/FocusMode.qml`.
