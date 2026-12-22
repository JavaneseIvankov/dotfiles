# Handoff — fix uppercase/Shift keymap bug in lektra dotfiles

**Status:** investigated, root-caused, proven with runtime tests. **No edits made yet.**
**Owner of next step:** agent working in `~/dotfiles/lektra/`.
**Date of analysis:** 2026-02 (lektra 0.8.1)

---

## 1. Mission

Fix `config.toml` so that:

1. The page-layout chords work at all (currently `L,s` / `L,v` / `L,h` / `L,b` / `L,g` / `L,c` are dead).
2. Every intended uppercase `Shift+<letter>` binding actually carries Shift.
3. `KEYMAPS.md` documents reality, not intent.

Do not redesign the keymap. Preserve the sioyek/vim-parity philosophy and the mnemonic-prefix scheme. Fix only what is broken.

---

## 2. Root cause (settled — do not re-litigate)

**Qt's key-sequence string parser does not treat an uppercase letter as Shift.**

Measured on this machine with a real `QKeySequence`, Qt 6.10.3:

```
QKeySequence("L")        -> key=0x4C (Key_L)  mods=0x0      # NO ShiftModifier
QKeySequence("Shift+L")  -> key=0x4C          mods=0x2000000 # Shift
QKeySequence("L,v")      -> portable "L, V"   # byte-identical to QKeySequence("l,v")
QKeySequence("g,M")      -> portable "G, M"   # byte-identical to QKeySequence("g,m")
```

Consequences, both layers:

1. `"L,v"` is really `l,v`. Uppercase is cosmetic.
2. `l` already has an **exact** single-key binding — lektra's default `{"scroll_right", "l"}` (`src/lektra/Config.cpp:1327`), which this config never overrides. Qt's `QShortcutMap` has **no chord timeout and no ambiguity grace**: an exact single-key match wins immediately and the partial multi-key match is dropped.

Runtime proof, using the same construction lektra uses (`new QShortcut(seq, widget)`, `src/lektra/Config.cpp:1527`), offscreen, with both `scroll_right="l"` and `layout_vertical="L,v"` installed:

```
press Shift+L    -> []             # chord never starts; Shift+L matches nothing
press Shift+L,v  -> []             # dead
press l,v        -> [scroll_right] # exact match eats the prefix
press l,g        -> [scroll_right]
```

This directly contradicts the invariant written in `KEYMAPS.md:22` ("key pertama prefix tidak punya binding tunggal"). `L` violates it because `L` collapses to `l`, which is bound.

`g`, `d`, `c`, `z`, `a` prefixes work only because those letters are unbound standalone.

### Conflict resolution mechanics you must respect

`Lektra::setupKeybinding` (`src/lektra/Config.cpp:1527-1601`):

- Deletes every existing `QShortcut` whose `objectName() == action` (so re-binding an action frees all its old keys).
- Then, for each new key, scans all remaining shortcuts and **deletes any other action whose key normalizes to the same `PortableText`**, removing that key from the victim's `m_config.keybinds` list.
- Load order: `initDefaultKeybinds()` runs first (`Config.cpp:1235-1240`), then the user's `[keybindings]` table is applied in TOML insertion order (`Config.cpp:1244-1264`). **Later entry wins.**

So a case collision is not a startup error. It is a silent takeover.

---

## 3. Files

| File | Lines | Role |
| :--- | :--- | :--- |
| `config.toml` | 368 | Real keymap. `[keybindings]` block = 251-361. `[filetype.*]` = 363-368. |
| `KEYMAPS.md` | 200 | User-facing index. **Indonesian prose** — keep it Indonesian. |

Lektra source (read-only reference, for verifying command names and defaults):
`~/Documents/Workspace/Code_Stuff/lektra` — `src/lektra/Config.cpp` (`initDefaultKeybinds`, `setupKeybinding`), `src/lektra/Commands.cpp` (command registry).

---

## 4. Edits required

### 4.1 Page layout — pick a prefix with no exact binding

Lines 321-326. Recommended: `s` (`s` is unbound in both defaults and this config).

```toml
layout_single        = "s,s"
layout_vertical      = "s,v"
layout_horizontal    = "s,h"
layout_book          = "s,b"
layout_grid          = "s,g"
grid_columns         = "s,c"
```

Alternative if the `L` mnemonic must survive: `Ctrl+L,s` … but `s` is preferable (one keystroke shorter, and `Ctrl+W,*` already occupies the modifier-chord niche for splits).

Do **not** choose a prefix that is bound anywhere: with defaults active, taken single keys are approximately
`h j k l n N / f o x y v w e ; , r > < i p b m \` =` `0-9` `[ ]` `t` `u` `g`(chord) `G`(=`Shift+g`)`.
Free letters include `s` and `q`.

### 4.2 Uppercase-as-Shift collisions — silent, must be spelled `Shift+`

| config.toml line | current | collides with | fix |
| :--- | :--- | :--- | :--- |
| 279 | `rotate_anticlock = [ "R", "<" ]` | `rotate_clock = [ "r", ">" ]` (278) | `[ "Shift+R", "<" ]` |
| 292 | `files_recent = "O"` | `file_picker = [ "o", ... ]` (290) | `"Shift+O"` |
| 299 | `tabs_close_others = "X"` | `tab_close = "x"` (298) | `"Shift+X"` |
| 311 | `tab_move_right = "g,M"` | `tab_move_left = "g,m"` (310) | `"g,Shift+M"` |
| 337 | `annot_highlight_mode = [ "2", "H" ]` | default `scroll_left = "h"` | `[ "2", "Shift+H" ]` |

Observed damage today (later entry wins, so verify each after fixing):

- `r` rotates counter-clockwise; `rotate_clock` keeps only `>`.
- `o` opens Recent, not the file picker.
- `x` closes all other tabs instead of closing one.
- `g,M` never reaches `tab_move_right` — it is `tab_move_left`.
- `h` no longer scrolls left.

Note the comment on 337 says "‘h’ stays scroll_left (vim nav)" — that intent was defeated by `H`. Keep the intent, spell it `Shift+H`.

### 4.3 Pointless-but-harmless (fix for consistency, optional)

Lines 317-318: `split_to_tabs = "Ctrl+W,T"`, `split_to_windows = "Ctrl+W,W"` — no rival claims these, so they work; the `T`/`W` just do not mean Shift. Either leave with a `# Shift not implied` comment or make them explicit `Ctrl+W,Shift+T` / `Ctrl+W,Shift+W`. **Decide, don't silently leave ambiguous.**

Already correct, leave alone: `page_last = "Shift+g"` (293), `caret_word_prev = "Shift+B"` (356), `page_next/page_prev/location_*` `Shift+` spellings.

### 4.4 KEYMAPS.md updates

- Line 7 and line 18: the prefix table row for layout must match the new prefix (`s` layout), keeping the mnemonic rationale honest.
- Line 22: the invariant claim. Keep it, but add that **uppercase never implies Shift** and that a prefix key must have no exact binding.
- Lines 108-117: "Page layout (prefix `L`)" table → new keys.
- Lines 59, 81, 91, 94, 134: rows for `R`, `O`, `X`, `g,M`, `H` → write `Shift+` forms explicitly.
- Line 185 ("Gap vs sioyek"): `s`/external_search is listed as an unimplemented sioyek key. If `s` becomes the layout prefix, add a note here so the later reader knows why `s` is not external search.
- Keep prose Indonesian; keep the `:---` table style and the "Asal" provenance column.

---

## 5. Verification (follow the repo's own 4-stage protocol, KEYMAPS.md:186-200)

1. TOML parse + upstream JSON Schema `schema/lektra-config.schema.json` → 0 errors.
2. Every action name checked against `lektra --list-commands` (220 commands). A wrong name is **silently ignored** — `setupKeybinding` returns early when `m_command_manager->find(action)` is empty (`Config.cpp:1529-1533`), so typos produce no warning.
3. **Duplicate audit — normalize case first.** The existing audit is the trap: comparing raw config strings does not catch case collapse. Compare `QKeySequence(s).toString(QKeySequence::PortableText)` instead, or at minimum uppercase the whole key and re-scan. Expand every list, then look for any key claimed twice.
4. Runtime probe: temp `XDG_CONFIG_HOME`, `init.lua` calling `lektra.keymap.get()`, compare against `config.toml`.

**Important caveat for stage 4:** `lektra.keymap.get(action)` returns the **strings as configured** (see `src/lua/keymap.cpp:66` reading `m_config.keybinds`), not the normalized `QKeySequence`. So it confirms what was registered but cannot by itself prove two entries are distinct. Stages 3 and 4 must both be done; neither is sufficient alone.

Manual smoke test after install, in a real document: `s,v` switches layout; `Shift+O` opens recent; `x` closes one tab; `Shift+o` opens the picker; `h` scrolls left; `r` rotates clockwise, `Shift+R` anticlockwise; `Shift+H` highlights; `g,m` / `g,Shift+M` move a tab left/right. A debug (`NDEBUG` unset) build prints `Keybinding set: <action> -> <key>` for every registration — useful to see the actual order.

---

## 6. Do not

- Do not try to make uppercase work as Shift by editing lektra source. This is Qt semantics, not a lektra defect; upstream will not accept a parser change for it.
- Do not add an implementation that relies on Qt chord timeouts. `QShortcut` has none.
- Do not pick a multi-key prefix whose first key is bound (that is the whole bug).
- Do not renumber or reorder unrelated `[keybindings]` entries — TOML order decides who wins a collision, so a gratuitous reorder changes behavior.
- Do not convert the config to `load_defaults = false` to dodge collisions; the user wants lektra defaults plus overrides.
- Do not touch `~/Documents/Workspace/Code_Stuff/lektra` (the app repo). This handoff is dotfiles-only.

---

## 7. Open questions to ask before editing

1. Layout prefix: `s` (recommended) or `Ctrl+L` (keeps mnemonic) — or free some other key?
2. `s` vs sioyek's `external_search` on `s`: is losing that slot acceptable, and should `external_search` get a new key when it lands?
3. `split_to_tabs`/`split_to_windows`: leave implicit or make `Shift+` explicit?
4. Should `KEYMAPS.md` gain a short "Shift must be explicit" rule in the Prefix section so this class of bug does not return?

---

## 8. Reproduce the evidence yourself (optional)

Minimal check, no lektra build needed — proves the parser behavior in isolation:

```cpp
// g++ -fPIC t.cpp -o t $(pkg-config --cflags --libs Qt6Core Qt6Gui)
#include <QKeySequence>
#include <cstdio>
int main(){
  for (auto s : {"L","Shift+L","L,v","l,v","g,M","g,m"}) {
    QKeySequence q(QString::fromLatin1(s));
    printf("%-8s -> %s\n", s, qUtf8Printable(q.toString(QKeySequence::PortableText)));
  }
}
```

Expected: `L,v` and `l,v` both print `L, V`; `g,M` and `g,m` both print `G, M`.

---

## 9. Smanda: `init.lua` + smart close (applied)

`lektra/init.lua` now exists and registers `close_smart`:

```lua
lektra.cmd.register("close_smart", function()
    local view      = lektra.view.current()
    local container = view and view:container() or nil

    if container and container:view_count() > 1 then
        if container:close_view(view) then
            return
        end
    end

    lektra.cmd.execute("tab_close")
end, "Close the split, or the tab when it is the only split")

lektra.keymap.set("close_smart", { "x" })
```

Behaviour: >1 split → close the split; 1 split → close the tab; no document → close the tab.

### Loading model (asked and verified)

`config.toml` and `init.lua` are **not** mutually exclusive — a normal launch loads
both, from the same config dir:

- `Lektra::Lektra()` sets `m_config_file_path = <config_dir>/config.toml`; `m_init_file_path`
  stays empty, so `loadLuaConfig()` falls back to `<config_dir>/init.lua`
  (`src/Lektra.cpp:1009-1011`).
- `Lektra::construct()` order: `initCommands()` → `initConfig()` → `initLua()` → `initGui()`
  (`src/Lektra.cpp:114-124`). **Lua runs last**, so `lektra.keymap.set` and
  `lektra.cmd.register` win over `[keybindings]`.
- Exclusivity only comes from `-c/--config` (`src/lektra/Commands.cpp:84-98`):
  `-c file.toml` → `m_skip_lua_config = true` (no init.lua);
  `-c file.lua` → `m_skip_toml_config = true` (no config.toml).

`~/dotfiles/lektra` is symlinked to `~/.config/lektra` by `install.sh:58`, so the new
`init.lua` is live without extra setup.

### Why `cmd.execute("tab_close")` and not `Tab:close()`

`Tab:close()` binds to `QTabWidget::removeTab(index)` directly (`src/lua/tabs.cpp:48-54`),
skipping the current-view update, `updateUiEnabledState()` and
`behavior.close_on_last_tab` (startup widget vs. quit). `tab_close` runs
`Lektra::Tab_close()` (`src/lektra/Tabs.cpp:835`) which does all of it.

`Container:close_view()` refuses to close the last remaining split and returns `false`
(`src/lua/container.cpp:126-146`), hence the explicit `view_count() > 1` guard plus the
`if ... then return end` on its return value.

### Verification state

- `luajit -bl init.lua /dev/null` → syntax OK.
- Logic unit-tested against a stubbed `lektra` API, 4 cases, all pass:
  2 splits → only `close_view`; 1 split → only `tab_close`; `close_view` returning
  `false` with 3 splits → falls back to `tab_close`; no view → `tab_close`.
- App-side smoke test **still pending**: `lektra --foreground` under
  `QT_QPA_PLATFORM=offscreen` and `minimal` exits 1 with no output in a headless
  shell, so `init.lua` never executes there. Needs a real session. Check:
  `lektra --list-commands` will not show `close_smart` (that path exits before Lua
  init), so verify in-app via the command palette or `lektra.cmd.list()`.

### Still open from section 4

Nothing from the keymap fix list — a separate pass already applied it
(`s,*` layout prefix, `Shift+R`/`Shift+O`/`Shift+X`/`g,Shift+M`/`Shift+H`,
`Ctrl+W,Shift+_`, `Ctrl+W,Shift+T`, `Ctrl+W,Shift+W`) in `config.toml`, and
`KEYMAPS.md` was updated to match. `tab_close = "x"` stays in `config.toml` as the
fallback for a toml-only launch (`lektra -c config.toml`), which is why it is now
annotated as overridden by `init.lua`.

