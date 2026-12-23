# Quickshell Module Layout Refactor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restructure the current bar and leader shell into Caelestia-inspired QML modules while preserving runtime behavior and SSOT semantics.

**Architecture:** Keep `shell.qml` as composition root. Export local `qs.*` modules with `qmldir`; put external state/process ownership in `services/`, pure transformations in `utils/`, presentation primitives in `components/`, surfaces under `modules/`, and IPC handlers in `daemons/`. Keep generated JSON as sole keymap contract; do not add C++, CMake, packages, or SSOT edits.

**Tech Stack:** Quickshell 0.3.2, Qt 6 QML, QML `qmldir`, JavaScript `.pragma library`, Node `node:test`, `qmltestrunner`, `qmllint`, nested Niri smoke.

**Spec:** `docs/adr/0001-quickshell-module-layout.md`; scope/acceptance: `.scratch/quickshell-shell/issues/05-module-layout-refactor.md`.

## Global Constraints

- Preserve observable behavior of existing bar and leader APIs; existing 75 QML cases and 7 Node tests remain green.
- Generated `quickshell/generated/*.json` remains committed output of SSOT codegen; QML never parses Markdown.
- No compiled dependency, CMake, external QML module, or absolute checkout path.
- Deploy wiring remains deferred to ticket 04; do not edit `install.sh`, `niri/config.kdl`, `specs/keymaps.md`, Waybar, or wlr-which-key.
- Preserve offscreen test seam: pure helpers and model tests must not require a live Quickshell instance.
- Use relative imports only inside tests; runtime shell QML uses `qs.*` modules.

## Review Focus

- Multiple outputs must share exactly one Niri event-stream process — add a structural assertion that `services/Niri.qml` owns stream and `modules/` contains no `Process`/polling timers.
- Broken/missing generated JSON must not crash shell startup — test Config fallback to empty model objects and verify leader state remains callable.
- Niri malformed lines, unknown events, and disconnect/restart must preserve current reducer behavior — retain and run existing reducer tests; smoke shell IPC while nested Niri is live.
- Module URI resolution differs between `qs -p` and `qmltestrunner` — smoke with `qs -p quickshell`; keep offscreen tests importing test subjects by relative paths.
- Per-screen bar composition must retain screen association — smoke with the nested output and keep workspace filtering tests for output names.

---

### Task 1: Establish QML module tree and move pure/presentational files

**Files:**
- Create: `tests/quickshell-layout.test.mjs`
- Create: `quickshell/qmldir`, `quickshell/{utils,components,modules,modules/bar,modules/leader,services,daemons}/qmldir`
- Move: `quickshell/bar/Format.js` → `quickshell/utils/Format.js`
- Move: `quickshell/bar/Bar.qml` and bar module QML files → `quickshell/modules/bar/`
- Move: `quickshell/bar/Module.qml` → `quickshell/components/BarModule.qml`
- Move: `quickshell/bar/ModuleSeparator.qml` → `quickshell/components/BarSeparator.qml`
- Move: `quickshell/leader/*.qml` → `quickshell/modules/leader/`
- Modify: all moved runtime QML imports; `tests/qml/tst_bar_format.qml`, `tests/qml/tst_bar_niri.qml`, `tests/qml/tst_bar_modules.qml`, `tests/qml/tst_leader.qml`
- Remove: empty legacy `quickshell/bar/`, `quickshell/leader/`, and unused `quickshell/common/Format.qml` after reference check

**Interfaces:**
- Produces module URIs `qs`, `qs.utils`, `qs.components`, `qs.modules`, `qs.modules.bar`, `qs.modules.leader`, `qs.services`, `qs.daemons`.
- Exports public QML types explicitly in qmldir and pure JavaScript resource `Format 1.0 Format.js` from `qs.utils`.
- Tests continue importing pure QML/JS files by relative path; runtime imports use `qs.*` only. Tests for the module URI use a temporary `QML_IMPORT_PATH` root containing a `qs` symlink to `quickshell/`.

- [ ] **Step 1: Write failing layout contract test** in `tests/quickshell-layout.test.mjs`. Assert required module directories exist, each `qmldir` declares the matching module URI and explicitly exports public QML types, `qs.utils` exports `Format.js`, and runtime source files contain no quoted directory imports. Keep assertions scoped to layout/import contract, not implementation details.
- [ ] **Step 2: Run `node --test tests/quickshell-layout.test.mjs`**. Expected: FAIL because module directories and qmldir files do not exist.
- [ ] **Step 3: Move pure/presentational and surface files into target directories; add matching qmldir declarations with explicit QML type/resource exports and update runtime imports to `qs.*`.** Add `pragma ComponentBehavior: Bound` to QML files that use required delegate properties or bound delegates. Keep `shell.qml` temporarily loading new `qs.modules.*` types so the module boundary is exercised.
- [ ] **Step 4: Update test relative paths and run `node --test tests/quickshell-layout.test.mjs tests/*.test.mjs` plus offscreen QML tests.** Expected: layout contract passes; prior generator/QML behavior tests remain green. For tests that exercise `qs.*` imports, stage a temporary `QML_IMPORT_PATH` directory containing `qs -> <repo>/quickshell`; retain path imports for pure logic tests.
- [ ] **Step 5: Commit** as `refactor(quickshell): introduce local QML module tree`.

### Task 2: Move external state ownership into services

**Files:**
- Create: `quickshell/services/{Niri,Audio,Power,Mpd,Cpu,Memory,Temperature,Battery,Idle,Time,Tray,Screens,ShellState}.qml`
- Modify: `quickshell/modules/bar/*.qml`, `quickshell/utils/Format.js`, `tests/quickshell-layout.test.mjs`, QML bar tests
- Remove: old `NiriState.qml` and module-owned process/timer/service objects

**Interfaces:**
- `Niri` exposes `state`, `connected`, `workspaces`, `windows`, `workspacesOnOutput(output)`, and `focusedWindow()`; owns the one Niri IPC `Process` and reconnect timer.
- `Audio`, `Power`, `Mpd`, `Cpu`, `Memory`, `Temperature`, `Battery`, `Idle`, `Time`, and `Tray` expose the state/operations currently consumed by matching bar modules; each owns its respective external source or Quickshell service.
- `Screens.screens` exposes available screens. `ShellState.screens` exposes shell-enabled screens for the root composition.
- Bar modules consume services and present values; they no longer create `Process`, `Timer`, `FileView`, `SystemClock`, `PowerProfiles`, `IdleInhibitor`, or `SystemTray` objects.

- [ ] **Step 1: Extend the layout contract test** to require the Niri singleton declaration, require source-owning services to be declared singleton, and reject external source objects/process/timers from `modules/`. Run the test. Expected: FAIL because sources still live in bar modules.
- [ ] **Step 2: Extract Niri event stream into `services/Niri.qml`.** Keep reducer/parser functions in pure `utils/Format.js`; preserve reconnect behavior and public state methods.
- [ ] **Step 3: Extract audio, profile, MPD, CPU, memory, temperature, battery, idle-inhibitor, clock, tray, and screen state ownership into their service singletons.** Keep visual text/colors/click targets in bar modules; use existing public text/format helpers. Do not alter sampling intervals, commands, thresholds, ordering, or click effects.
- [ ] **Step 4: Run reducer/format/module tests and the expanded layout contract test.** Expected: all existing bar behavior assertions pass and source ownership assertions pass.
- [ ] **Step 5: Commit** as `refactor(quickshell): centralize shell state services`.

### Task 3: Make shell root composition-only; isolate generated config and IPC daemons

**Files:**
- Create: `quickshell/services/Config.qml`
- Create: `quickshell/daemons/ShellIpc.qml`, `quickshell/daemons/LeaderIpc.qml`
- Create: `quickshell/modules/ScreenState.qml`
- Modify: `quickshell/shell.qml`, `quickshell/modules/leader/LeaderMenu.qml`, QML tests, `tests/smoke-nested.sh`, `tests/quickshell-layout.test.mjs`

**Interfaces:**
- `Config.leader` and `Config.roles` load generated JSON using paths relative to shell config; parse failure yields safe empty models.
- `ShellIpc` preserves `shell.ping()` → `pong` and `shell.status()` → `ok`.
- `LeaderIpc` preserves existing `leader.open/close/toggle/state/press` IPC operations and delegates to the leader module.
- `ScreenState` receives one `ShellScreen`, composes its bar, and exposes its output identity. `shell.qml` composes `ShellState.screens`, `ScreenState`, leader module, and daemon scopes only.

- [ ] **Step 1: Add smoke assertions for shell ping/status and leader initial state/toggle/close IPC.** Run the smoke script. Expected: FAIL on new `leader` daemon IPC calls.
- [ ] **Step 2: Move generated JSON loading to `services/Config.qml`; keep `LeaderModel` pure and injected for offscreen unit tests.** Missing or invalid JSON must yield empty models without throwing from startup.
- [ ] **Step 3: Move shell and leader IpcHandlers into headless daemons; make LeaderMenu a surface/model composition without embedded IPC.** Preserve response strings and state shape.
- [ ] **Step 4: Add `ScreenState` per output and compose bar/leader/daemons in `shell.qml`.** Use `ShellState.screens` for the Variants model; do not create a second Niri stream per screen.
- [ ] **Step 5: Run QML tests and nested-Niri smoke.** Expected: IPC assertions pass, one shell layer namespace remains present, screenshot succeeds, and all existing behavior tests pass.
- [ ] **Step 6: Commit** as `refactor(quickshell): isolate shell composition and IPC`.

### Task 4: Add lint policy and run complete regression gate

**Files:**
- Create: `quickshell/.qmllint.ini`
- Modify: `tests/run-tests.sh`, `tests/quickshell-layout.test.mjs`

- [ ] **Step 1: Add a layout assertion** that `.qmllint.ini` exists and the test runner invokes qmllint from the Quickshell module root without ad-hoc `-I` flags.
- [ ] **Step 2: Run `node --test tests/quickshell-layout.test.mjs`.** Expected: FAIL until lint policy and runner update exist.
- [ ] **Step 3: Add minimal `.qmllint.ini` enabling strict import/type failures, and run qmllint from `quickshell/` so local `qs.*` modules resolve from the module root.** Keep the system Qt import path at its default.
- [ ] **Step 4: Run `bash tests/run-tests.sh --smoke`.** Expected: 7+ Node tests pass, existing 75 QML cases pass (plus any explicitly added cases), qmllint exits 0, and nested Niri smoke reports PASS.
- [ ] **Step 5: Review `git diff --check`, confirm generated JSON, SSOT, deployment files, Waybar, and wlr-which-key are untouched, then commit** as `chore(quickshell): enforce module lint and smoke gate`.

---

## Completion Criteria

- `shell.qml` only composes modules, screens, and daemons.
- Runtime QML imports use `qs.*`; each directory has the correct `qmldir` declaration.
- External state/source ownership resides in singleton services; modules/components remain presentational.
- Bar and leader IPC behavior remains unchanged; smoke confirms startup, IPC, layer, and screenshot.
- Existing QML and Node behavior tests remain green; qmllint runs without project-specific import flags.
- No SSOT, deploy, compositor, fallback-provider, generated-model, or compiled-build changes.
