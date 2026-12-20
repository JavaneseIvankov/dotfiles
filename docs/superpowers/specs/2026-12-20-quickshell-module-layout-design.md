# Quickshell Module Layout Refactor — Design

**Status:** Approved by user intent in handoff; implementation plan awaits review.

## Intent

Reshape the existing Quickshell proof-of-concept into a maintainable, self-authored shell architecture inspired by Caelestia's patterns. Preserve current bar and leader-menu behavior while preparing shared state and clean seams for later shell surfaces. Keep `specs/keymaps.md` as semantic SSOT: generated JSON stays the runtime contract; no keymap/provider change belongs in this refactor.

## Goals

- Organize code into `services/`, `utils/`, `components/`, `modules/`, and `daemons/` with local `qs.*` imports and explicit `qmldir` exports.
- Make services singleton owners of external state/processes; keep helpers pure, components presentational, and surfaces in modules.
- Make `shell.qml` a composition root; preserve existing IPC and per-output bar behavior.
- Preserve the existing test seam: offscreen model/format tests plus nested-Niri smoke.
- Keep deploy migration reversible later; this refactor does not replace Waybar or wlr-which-key in Niri config.

## Non-goals

- Add notification-center, launcher, locker, OSD, or hotkey-overlay surfaces.
- Change SSOT role providers, leader tree, direct bindings, `install.sh`, or `niri/config.kdl`.
- Install Caelestia, adopt its C++ plugin/CMake system, or add compiled dependencies.
- Redesign visible bar/menu styling or change sampling intervals, commands, thresholds, or action behavior.
- Prove tray icons with an SNI host; retain existing wired-but-unverified state.

## Approaches considered

1. **Leave current flat `bar/` and `leader/` layout.** Lowest immediate risk, but keeps duplicated source ownership and blocks shared state; rejected because user asked to examine robust Quickshell patterns before migration.
2. **Caelestia-inspired local QML modules, plugin-free.** `qs.*` imports, singleton services, pure utilities, presentational components, one module per surface, headless IPC daemons, QML tokens, checked-in codegen JSON. Chosen: fits Quickshell 0.3.2 and symlink-based dotfiles while preserving testability and SSOT.
3. **Adopt a complete external shell/runtime or C++ plugin/build stack.** Could deliver more surfaces quickly, but replaces project conventions and adds deployment/build coupling; rejected.

## Chosen architecture

```text
quickshell/
  shell.qml                 # composition only
  qmldir                    # qs
  generated/*.json          # committed SSOT codegen output
  services/                 # singleton owners of external sources/state
  utils/                    # pure JS/QML helpers
  components/               # reusable presentation primitives
  modules/bar/              # bar surface + display-only module parts
  modules/leader/           # leader surface + pure model
  daemons/                  # headless shell/leader IPC handlers
```

`services/Niri.qml` owns exactly one niri event-stream process shared by all bar screens and leader consumers. Service APIs expose the current state/operations needed by UI; surface modules do not create their own external source processes. `services/Config.qml` loads `generated/roles.json` and `generated/leader.json` from config-relative paths and supplies safe empty models if files fail to parse. Leader model remains Quickshell-free and receives parsed model data for offscreen testing. `ScreenState` composes per-output bar state; `shell.qml` only instantiates screen states, leader module, and daemons. Explicit `qmldir` lines export module types and the JS resource. Tests can stage a temporary `QML_IMPORT_PATH` root with `qs -> quickshell` for URI integration checks; pure tests retain relative file imports.

## Constraints

- Preserve 75 baseline QML cases, 7 Node cases, `qs -p` nested smoke behavior, and IPC response/state contracts.
- Respect Quickshell 0.3.2 installed on the target; no hardcoded worktree paths.
- Runtime QML imports use `qs.*`; tests may import source paths directly where that preserves an offscreen seam.
- `.qmllint.ini` and test runner must use local module root without ad-hoc project import flags.
- Generated JSON remains build-time output from `specs/keymaps.md`; QML never parses Markdown.

## Implementation choices left to builder

- Exact small service filenames and read-only property shapes may follow current modules, provided no UI behavior changes and one Niri stream is shared.
- Use explicit `qmldir` declarations for every public QML type and JS resource because verified Qt 6.10 local module lookup did not auto-export undeclared QML files.
- Determine whether components need extraction beyond `BarModule`/`BarSeparator`; do not create wrappers that only forward properties.
- Preserve reducer and formatting functions in JS library; service owns process/event lifecycle only.
