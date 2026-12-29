# Prefixes in the launcher: what is possible

Branch `explore/picker-modes`, 24 December 2026. Nothing here is on your desktop: it is off by default, not merged and not pushed.

## The short version

**Recommendation: use the "inline" style.** Super+D stays exactly as it is, and a dot starts everything new. `.a` searches your AI sessions, `.w` windows, `.e` every leader command. A dot alone shows the whole list, so there is nothing to memorise first.

![Four steps: Super+D shows apps, a dot shows the list of modes, .a shows AI sessions, .a fix finds one of them](images/typing-inline.png)

*Real screenshots from the test setup, with made-up data. The orange sessions are waiting for you.*

**What already works in the branch**

- 11 modes: agents, windows, tabs, clipboard, commands, system, folders, todo, kill, calculate and a mixed "everything", plus the list of modes.
- Two styles to compare: `inline` (above) and `chips` ([option B](#b-chips-built)).
- `.config` and other ordinary text still search apps. Only a dot plus one known letter is a prefix.
- Tests: all pass except one that fails when the laptop is hot. `dev` already has the fix. Details under [Test results](#test-results).

**Try it safely**, in a terminal on your desktop:

```sh
cd ~/orca/workspaces/dotfiles/picker-modes
docs/explorations/picker-modes/try.sh          # or: try.sh chips
```

This opens one window holding a small separate desktop with made-up data. Press **Alt+D** in it, then a dot. Alt+M switches between the two styles. Commands are only written down, not run. Close the window to stop.

**What you need to decide**

1. Inline or chips? I recommend inline.
2. ~~Are the letters right?~~ Decided on 24 December: `.b` = browser tabs, `.t` = todo, like Super+T. The Super+W list still labels its tabs `[.t]`; that label comes from fuzzel-utils.
3. Should it go to the real desktop, switched on? That means merging and making a shell release, which I did not do.
4. What next? My order: "found elsewhere" ([E](#e-found-elsewhere-mockup)), then notifications and projects. Sending text to an agent ([K](#k-send-text-to-an-agent-mockup)) is the most interesting, but needs your view on risk.

### Contents

[Before and after](#before-and-after) · [How to type a mode](#1-how-to-type-a-mode) · [Mixed or separate](#2-mixed-or-separate) · [Built modes](#3-the-modes-that-are-built) · [Catalogue](#4-catalogue-of-modes) · [Actions, previews, ranking](#5-inside-a-mode-actions-previews-ranking) · [Existing shortcuts](#6-fit-with-your-shortcuts-and-the-fuzzel-fallback) · [What others do](#7-what-others-do) · [Architecture](#8-architecture-and-measurements) · [Plan](#9-staged-plan) · [Risks](#10-risks-and-known-limits) · [What did not work](#11-what-i-tried-that-did-not-work) · [Tests](#test-results)

Labels used below: **built** = works in the branch and is tested. **Mockup** = a drawing in the shell's own look, no working code. **Idea** = text only.

## Before and after

![Left: today, .a in the launcher finds nothing. Right: with modes, .a lists AI sessions. Super+D looks the same in both](images/before-after.png)

## 1. How to type a mode

### Comparison

| | Option | State | Keys to agents | Clash with normal text | Easy to discover | Calm | Effort left |
|---|---|---|---|---|---|---|---|
| **A** | **Inline `.a`** | built | 2 | very low | good: `.` lists all | best | none |
| B | Chips and a strip | built | 2 (3 for the label) | very low | best: always visible | two extra lines | none |
| C | Symbols `>` `@` `#` | idea | 1–2 | medium | poor: must be learnt | good | small |
| D | Word and space, `a ` | idea | 2 | **high** | poor | good | small |
| E | No prefix, found elsewhere | mockup | 0 | none | automatic | good | medium |
| F | Tab cycles modes | idea | 1–5 | none | fair | good | small |
| G | `:agents` | idea | 3–8 | low | good with completion | good | small |
| H | One shortcut per mode | partly built | 1 chord | none | poor | best | tiny |

### A. Inline (built, recommended)

| You type | What happens |
|---|---|
| `.` | The list of modes. Keep typing a letter, or choose with arrows or mouse |
| `.a` | AI sessions at once, without a space |
| `.a fix` | Searches in them |
| `.a!` | Only sessions that need you. `.a>` working, `.a+` finished |
| Backspace | Removes one character, so the mode ends when the prefix is gone |
| `.config` | Ordinary text: a second letter follows directly |
| space, then `.a` | Ordinary text, if you ever need it |
| Esc | Closes at once, as today |

- **For:** what you see is the whole state. The prefix and the mode's name are both visible. It fits "samakan dulu, baru tambah": the opening view is unchanged, apart from a small dot button at the bottom for mouse users.
- **Against:** you must know the dot exists. The prefix stays in the text.

![.config finds no app and offers to run it, as today](images/mode-config.png)

*`.config` stays ordinary text (the test setup has no app of that name).*

### B. Chips (built)

![Four steps in chips style: strip of modes, .a, space turns the prefix into a label, fix searches](images/typing-chips.png)

The strip lists all modes and each can be clicked. A space turns `.a` into a label. Backspace on empty text removes the label.

- **For:** nothing to remember, best with the mouse.
- **Against:** two extra lines on every Super+D, even when you only want an app. The label is hidden state: Backspace does something different on empty text. I built it to compare and find it too busy for this shell.

**Middle way (idea):** inline text, with the strip appearing only after the dot. The list of modes already does nearly this.

### C. One symbol per mode (idea)

`>` commands, `@` agents, `#` tabs, `$` windows, as in walker and VS Code.

- **For:** one key each, familiar from editors.
- **Against:** there is no agreed meaning. `>` is actions in Caelestia, apps in end-4 and a shell command in walker. Most need Shift. Letters after a dot can match your Super shortcuts instead.
- I kept only `=` for sums, which nearly everyone uses.

### D. Word and space (idea)

`a fix` as in Raycast and Ambxst. Fast, but "a" followed by a space is ordinary text, so it surprises you sooner or later. Not recommended.

### E. Found elsewhere (mockup)

![Mockup: typing invoice finds no app, so it shows a window, a todo and a folder](images/mock-elsewhere.png)

*Mockup, not built.*

You type `invoice` without a prefix. No app matches, so the launcher shows what the other modes found instead of "No match".

- **For:** useful without learning anything, and it only appears where the list would be empty.
- **Against:** today Enter on no match runs the text as a command. That would have to move to Shift+Enter, which changes a habit. It also touches the rule "app search shows only apps", so it needs your yes.
- Effort: about a day. This is my first choice for a next step.

### F. Tab changes the mode (idea)

Super+D, then Tab: apps → agents → windows. rofi does this with Ctrl+Tab. Simple, but slow with 11 modes, and Tab already moves the selection in the picker. Shift+Left/Right would be free.

### G. `:mode` with completion (idea)

`:ag` + Enter. Clear names, but more keys. The dot list already gives this: `.` then a word such as `clip` finds Clipboard.

### H. A shortcut straight into a mode (partly built)

The shell command `menus search ".a "` opens the launcher in a mode, and the try-out window uses it for Alt+A. On your desktop it would need one line in the niri config, for example Super+Shift+A. No key is claimed yet.

### Smaller variations (ideas)

| Variation | Sketch | Opinion |
|---|---|---|
| Hold Super to see the letters | hold → letters appear on the strip | Nice for learning, more code |
| `?` as well as `.` for the list | `?` → same list | Harmless, but two ways for one thing |
| Prefix at the end | `fix .a` | Useful when you notice too late. Small effort |
| Lock a mode | `.a` then Ctrl+L, next Super+D starts there | Hidden state, avoid |
| Reopen the last search | Super+D, Up → `.a fix` again | Good, small effort |

### Chaining (mockup)

![Mockup: labels Windows and Tabs together, results from both](images/mock-chain.png)

*Mockup, not built.* `.w .b rel` searches windows and tabs together. It is powerful, but `..` covers most of the need, so I would wait until you miss it.

## 2. Mixed or separate

| Option | State | In use | Verdict |
|---|---|---|---|
| Separate modes | built | `.a` shows only agents | Predictable. The base |
| Mixed on request | built | `..` or `.. cal` shows four of each kind, in groups | Good when you do not know where it is |
| Mixed always | idea | Super+D searches everything | Breaks "only apps", and Enter can hit the wrong thing |
| Mixed only on no match | mockup | see [E](#e-found-elsewhere-mockup) | Best next step |

![Everything mode for cal: Calendar and Calculator under Apps, then matching commands](images/mode-everything-cal.png)

*`.. cal` (built). Scores of different kinds are not comparable, so groups keep a fixed order: agents, windows, apps, commands. When a group has an exact match, its loose ones are dropped.*

![Everything mode with nothing typed](images/mode-everything.png)

*`..` alone (built). It is long. A shorter start may be better, for example only waiting agents and recent windows.*

`..` leaves out dangerous commands, and also the modes that must be fetched first (clipboard, tabs, todo, kill).

## 3. The modes that are built

All pictures are real screenshots with made-up data.

**`.` List of modes.** Also searchable by word.

![The list of 11 modes with prefix, name and explanation](images/mode-list.png)

**`.a` Agents.** Waiting sessions come first. The question they ask is shown beside the list. Enter goes there, Alt+1 copies the name.

![Agents: two waiting sessions in orange, two working, one finished, with the question beside it](images/mode-agents.png)

**`.a!` Only those waiting for you.**

![Agents filtered to the two that need you](images/mode-waiting.png)

**`.w` Windows.** Last used first and the current one at the end, so `.w` Enter goes back. Alt+1 brings the window here, Alt+2 closes it and keeps the list open.

![Windows with app name and workspace](images/mode-windows.png)

**`.b` Tabs.** From the same source as Super+W.

![Browser tabs with site names](images/mode-tabs.png)

**`.v` Clipboard.** Enter copies again, Alt+1 deletes.

![Clipboard with three entries](images/mode-clipboard.png)

**`.e` Commands.** The whole leader menu, flat and searchable. The right side shows the direct keys, so searching also teaches them.

![Leader commands for the letter s with their keys](images/mode-commands.png)

Dangerous commands need Enter twice:

![Reboot row asking for enter again](images/mode-danger.png)

**`.s` System.** A number sets the value: `.s bright 40`.

![Brightness 50% to 40%](images/mode-system.png)

**`.f` Folders** from zoxide. Terminal, file manager or copy the path.

![Folders with three actions](images/mode-folders.png)

**`.t` Todo.** Enter finishes, Ctrl+S adds what you typed.

![Two todo items](images/mode-todo.png)

**`.x` Kill.** Asks first, as today.

![Processes with made-up numbers](images/mode-kill.png)

**`=` Calculate.** `=80+10%` gives 88. Enter copies. It has its own small parser and never runs the text as code. No units or currency.

![Calculator showing 88](images/mode-sum.png)

## 4. Catalogue of modes

"Effort" is what remains, in my estimate.

| Prefix | Mode | Data from | Actions | Effort | Value |
|---|---|---|---|---|---|
| `.a` | Agents, with `!` `>` `+` | AI session service in the shell | go, copy name | **built** | high |
| `.w` | Windows | niri | go, bring here, close | **built** | high |
| `.e` | Commands | leader menu data | run | **built** | high |
| `.b` | Tabs | fuzzel-utils | go, rename | **built** | high |
| `.v` | Clipboard | fuzzel-utils | copy, delete | **built** | medium |
| `.s` | System controls, power | system service in the shell | switch, set | **built** | medium |
| `.f` | Folders | zoxide | terminal, yazi, copy | **built** | medium |
| `.t` | Todo | fuzzel-utils | finish, add | **built** | medium |
| `.x` | Processes | fuzzel-utils | kill, asks | **built** | low |
| `=` | Calculator | own parser | copy | **built** | medium |
| `..` | Everything | the above, no fetching | that of each row | **built** | medium |
| `.n` | Notifications | notification service in the shell | open, close, close all | half a day | high |
| `.p` | Projects and worktrees | git worktrees, zoxide | open, terminal, new session | 1–2 days | high |
| `.a … >` | Send text to an agent | agent terminal | send | 2+ days, risk | high |
| `.m` | Emoji and symbols | Unicode list | copy, type | half a day | medium |
| `.d` | Dictation | dictation service | start, stop, last texts | half a day | medium |
| `.k` | All keyboard shortcuts | `specs/keymaps.md` | show only | half a day | medium |
| `.h` | SSH hosts | names in ssh config | open terminal | 2 hours | depends |
| `.c` | Themes | theme service | preview, use | half a day | low |
| `.g` | Web search | text | open browser | 2 hours | medium |
| `.j` | Media | media service | play, next, choose player | 2 hours | low |
| `.r` | Files by name | `fd` | open, folder, copy | 1 day | medium |
| `.i` | Workspaces | niri | go, rename, move window | half a day | medium |
| – | Units, currency | `qalc` (not checked) | copy | half a day | low |
| – | Notes, bookmarks, git branches, containers, services | various | various | each about a day | on demand |

More modes also make the list of modes longer. I would add one only when you miss it.

### Notifications (mockup)

![Mockup: three notifications with full text beside the list](images/mock-notifications.png)

*Mockup, not built.*

### Projects and worktrees (mockup)

![Mockup: projects and branches, one with a waiting session](images/mock-projects.png)

*Mockup, not built.* It would show in one place which worktree has a waiting session.

### Symbols (mockup)

![Mockup: arrows found by name](images/mock-emoji.png)

*Mockup, not built.*

## 5. Inside a mode: actions, previews, ranking

**Actions.** Built: every mode shows its keys at the bottom, Enter plus Alt+1, Alt+2. They can be clicked too.

**I. Action panel (mockup).** Ctrl+O shows all actions of one row, like ⌘K in Raycast. Worth it once a mode has more than three. Today none has.

![Mockup: a small menu of five actions on a window row](images/mock-actions.png)

*Mockup, not built.*

**Previews.** Built for agents (the question) and clipboard pictures (existing). Ideas: window thumbnail, start of a file, full notification.

**J. Learn the direct key (mockup).** After you search the same command several times, the row suggests its shortcut.

![Mockup: row saying searched 6 times, try super+e s a](images/mock-nudge.png)

*Mockup, not built.* In one study, people used hotkeys 28.9% of the time when menus only showed them, and 66.6% when the menu also spoke them ([Grossman 2007](https://www.dgp.toronto.edu/~ravin/papers/chi2007_learninghotkeys.pdf)). So merely showing keys, which `.e` does, may teach only slowly.

**Ranking.** Built: apps by use (as today), windows by last use, agents by urgency, folders by zoxide's score.

| Idea | Effect | Opinion |
|---|---|---|
| Frecency per mode (often and recent) | favourite commands rise | Good for `.e`, one small state file |
| Remember what you chose for a text | `ca` → Calendar next time | Good, but only after two or three equal choices |
| Learn across modes | order of groups changes | Avoid: positions should stay stable |

**Empty states.** Built per mode, for example "Not a sum yet" and "zoxide knows no folders". When fuzzel-utils does not reply for 3 seconds, the list says so.

### K. Send text to an agent (mockup)

![Mockup: .a docs > also check the links, with a preview of what will be sent](images/mock-send.png)

*Mockup, not built.* `.a docs > also check the links`, then Ctrl+Enter.

- **For:** answer a waiting session without leaving your window. Dictation could fill in the text.
- **Risk:** text could reach the wrong session, or answer a permission question by accident. I would require the preview, a separate key (not Enter), and refuse sessions that wait for a permission.
- I did not find out whether your agent tool offers a safe way to send text. That is the first thing to check. Typing keys into a window would be too fragile.

## 6. Fit with your shortcuts and the fuzzel fallback

| Today | With modes | Later, if you like it |
|---|---|---|
| Super+D apps | same, plus prefixes | – |
| Super+W windows and tabs | same | could open `.w`, but has renaming and tabs that `.w` lacks |
| Super+V, Super+T | same | could open `.v`, `.t` |
| Super+E leader | same; `.e` finds what you forgot | stays: faster by heart |
| Super+A sidebar | same; `.a` is the quick way in | stays |

The same thing in two places goes against "one tool, one place". I see the prefix as a second door to the same tool, not a second tool. If that bothers you, drop `.v`, `.t` and `.x` first.

**Fallback.** If the shell is not running, the real fuzzel opens with apps only. `.a` then finds nothing, but Super+W, Super+V and the rest still work. Nothing depends on prefixes alone.

## 7. What others do

I read the linked source or page myself where marked ✓. The rest comes from the research helpers and is not double-checked.

| Tool | How | Take | Avoid |
|---|---|---|---|
| [walker](https://raw.githubusercontent.com/abenz1267/walker/master/resources/config.toml) ✓ | `;` list, `>` run, `/` files, `=` sum, `@` web, `:` clipboard, `$` windows | a prefix that lists the prefixes | symbols to memorise |
| [rofi](https://github.com/davatorium/rofi/blob/next/doc/rofi.1.markdown) ✓ | combined mode, `!w` limits it to windows | mixed list with a way to narrow | – |
| [end-4](https://github.com/end-4/dots-hyprland/blob/main/dots/.config/quickshell/ii/modules/common/Config.qml) ✓ (Quickshell) | `/` actions, `>` apps, `;` clipboard, `:` emoji, `=`, `$`, `?` web | configurable prefixes, which users asked for ([#1795](https://github.com/end-4/dots-hyprland/issues/1795) ✓) | – |
| Caelestia (Quickshell) | `>` actions, `>calc ` | – | slow results: Enter soon after typing ran the wrong entry ([#1149](https://github.com/caelestia-dots/shell/issues/1149) ✓) |
| Noctalia (Quickshell) | `>` lists commands, tab bar | one provider interface | calculator with `eval`, a reported security hole ([#2115](https://github.com/noctalia-dev/noctalia/issues/2115) ✓) |
| [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) (Quickshell) | row of mode chips, action panel | chips for the mouse | prefixes without a separator |
| [sherlock](https://github.com/Skxxtz/sherlock/blob/main/docs/launchers.md) | alias and space, name shown with a back arrow | visible mode name | – |
| [PowerToys Run](https://learn.microsoft.com/en-us/windows/powertoys/run) ✓ | one symbol per plugin | – | warns that `.` `/` `~` `(` clash with sums and paths |
| [Emacs consult](https://github.com/minad/consult#narrowing-and-grouping) ✓ | letter and space narrows, Delete widens | groups plus narrowing | – |
| [Raycast](https://manual.raycast.com/action-panel) | alias and space, action panel, fallbacks | fallbacks on no match (E) | – |
| VS Code | `>` `@` `#` `:`, `?` lists them | slow results never move the selection | – |
| [GitHub palette](https://docs.github.com/en/get-started/accessibility/github-command-palette) | shows the scope at the left | scope always visible | – |

The PowerToys warning applies here too. A dot can start a sum (`.5+1`) or a hidden file. That is why a prefix is only a dot plus one *letter* with nothing directly after it, and sums start with `=`.

On modes in general, [Nielsen Norman Group](https://www.nngroup.com/articles/modes/) ✓ advises at least two visible signs of the active mode. Inline has the name, the prefix and a hint. I found no study that compares prefixes, Tab and chips directly, so that choice is judgement.

## 8. Architecture and measurements

| Option | Speed | Works without the shell | Work per mode | Opinion |
|---|---|---|---|---|
| 1. All in the shell (QML) | best | no | rewrite clipboard, tabs, todo | duplicates working Go code |
| 2. All in fuzzel-utils (Go) | a process per opening | yes | agents, system and commands must leave the shell | live data gets stale |
| **3. Both (built)** | best for live data, about 30–50 ms once for lists from Go | partly, as today | 10–25 lines | **recommended** |
| 4. General provider protocol over the socket | like 3 | no | any language | only if you want modes outside this repo |

**How it is built.** Each mode is one object with rows, a hint and actions, in `quickshell/services/Modes.qml`. Pure logic is in `quickshell/utils/Modes.js`. For clipboard, tabs, todo and kill, the shell starts the existing fuzzel-utils menu and shows its list inside the launcher. **No Go code changed.** A list that arrives after you moved on is refused, so Enter cannot act on an old list.

**Measured** from key press to finished picture. An instrumented copy ran in the nested test desktop, drawn without the graphics card, on battery. Data: about 99 apps, 30 sessions, 750 clipboard entries, 400 folders. Three runs each, so treat these as rough ranges.

| Search | Milliseconds |
|---|---|
| plain apps | 5–23 |
| `.a` | 12–17 |
| `.w` | 6–14 |
| `.e` | 6–21 |
| `.s` | 3–11 |
| `.f` | 8–17 |
| `..` | 12–16 |
| `.v 512` in 750 entries | 14–19 |

| Fetching a list from fuzzel-utils, once per opening | Milliseconds |
|---|---|
| clipboard, 750 entries | 37–44 |
| windows and tabs, no browser replying | 38–50 |
| todo | 28–36 |

| Shell | Modes off | Inline |
|---|---|---|
| start to first reply | 160–220 ms | 159–187 ms |
| private memory, idle | 59 MB | 59–62 MB |
| private memory, after use | 91–94 MB | 107–114 MB |
| resident memory (RSS), after use | 214–218 MB | 226–233 MB |

- Start time does not change noticeably.
- The memory after use is **not a fair comparison**: the inline run did 14 × 3 searches, the other 9.
- Your design limit is 200 MB. In this test RSS is above it even with modes off. Measure again on the real desktop before relying on this.
- Not measured: your real clipboard, real browser and real screen.

## 9. Staged plan

| Step | What | Effort |
|---|---|---|
| 0 | You try `try.sh` and choose style and letters | 10 minutes of yours |
| 1 | Remove the style you did not choose, review, merge | half a day |
| 2 | Release, switch on with `scripts/menus.sh modes inline`, use for a week. `modes off` undoes it at once | – |
| 3 | Drop modes you did not use | an hour |
| 4 | Found elsewhere (E), if you allow the change to Enter | 1 day |
| 5 | Notifications, then projects | 2 days |
| 6 | Reopen the last search, frecency for commands | 1 day |
| 7 | Decide on sending text to agents | look into it first |

**Open questions:** Should Super+W, V and T become modes one day? Which web search engine? Do you want `.a` on its own shortcut?

## 10. Risks and known limits

- **Version mismatch.** A shell release contains only `quickshell/`, while `menus.sh` comes from your checkout. An old script with a new shell would break clipboard, tabs, todo and kill in the launcher; after 3 seconds it says there is no answer. Merge and release together.
- **Pasting.** Pasted text that starts with `.a ` enters the mode. Nothing runs without Enter.
- **Windows** can be renamed only through Super+W. `.w` shows those names.
- **Close window** (Alt+2) does not ask. The app itself may.
- **Clipboard search** in Super+V can put a loose match above an exact one. `.v` puts exact ones first. I left Super+V unchanged.
- **Themes.** I took pictures only in the default theme. Colours come from the shared tokens.
- **Not tried on real hardware:** real data, several monitors and a real browser.

## 11. What I tried that did not work

- **Selection by position.** When a session changed state, the highlight jumped to another row and Enter would have opened the wrong one. It now follows the item itself.
- **Sorting windows by the "focused" flag.** niri reports no focused window while the launcher has the keyboard. I use the workspace's active window instead.
- **Dangerous command stayed ready** after typing more. Typing now resets it.
- **Mixing by score.** Loose matches from one kind crowded out exact ones from another. Fixed groups solved it.
- **Showing the strip in a single line.** Eleven modes do not fit, which is the main reason chips look busy.

## Test results

Full run of `tests/run-tests.sh --smoke` in this branch, last code version: **one nested test fails, everything else passes.**

| Part | Result |
|---|---|
| Node tests | 39 passed, 0 failed |
| AI session helper | OK |
| QML tests | 157 passed, 0 failed (143 before this work) |
| Nested desktop tests | 8 of 9 pass: bar, leader, menus, **modes (new)**, sidebar, smoke, system, theme |
| `notifications` (nested) | **fails in the full run** (twice), passes when run alone |

**Why `notifications` fails.** The tests heat the laptop. Above 80 °C the bar shows one more button, so a click meant for the bell hits its neighbour. This is not caused by the modes, and `dev` already has the fix (commit 3d8b8e7, made after this branch began). I checked it in a scratch copy of this branch with that fix added. At a pretended 95 °C the same error appears; at 45 °C `notifications` passes, also with the other tests running beside it. (`theme` could not run in that copy because I had not copied the themes folder. It passes in the branch itself.) **Bring in 3d8b8e7 when you merge or rebase.** I did not add it here, because merging was not mine to do.

The first full run also found a mistake of mine, an example home path in a comment, which a repo rule forbids. It is fixed.

`try.sh` was tested on a hidden virtual screen, not on your real one: it opened, `.a` and Enter worked, and closing the window ended everything.

To repeat, from the branch folder:

```sh
tests/run-tests.sh --smoke       # everything
tests/modes-nested.sh            # only the modes, with real key presses
```

The pictures come from `shots.sh` (real), `mockups.sh` (drawings) and `figures.sh` (cropping), all beside this report.
