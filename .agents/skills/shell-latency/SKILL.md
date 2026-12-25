---
name: shell-latency
description: Find and remove delay in the Quickshell desktop shell of this repo - menus, launcher, leader menu, sidebar, or any panel or window that a key opens. Comes with two measuring scripts and the traps already met. Use it whenever something in the shell feels slow, late or laggy ("lambat", "delay", "telat muncul", "latensi", "ngelag", "kurang responsif"), when adding or changing a window that a shortcut opens, when touching scripts/shell-key, MenuRequests, WarmWindow, Shadow or Dots, and before trading memory for speed, even if nobody says the word latency.
---

# Latency in the shell

`Super+D` used to take 210-250 ms from the key to the first picture and now takes about 20. No single trick did that. Each part of the path was timed by itself, and the time was not where it seemed to be: the QML that everyone would have optimised first cost almost nothing.

So: measure, change the largest part, measure again. What was decided and why is in `docs/shell-design.md`, section "Kecepatan muncul". Read it first, and keep it true if you change a number.

## 1. Measure

The path, and what each part costs on the user's laptop:

| Part | Where | Before | Now |
|---|---|---|---|
| key to message | niri `spawn` → `scripts/shell-key` → socket | 65 ms, 90 when busy | 6 ms |
| message to request | `services/MenuRequests.qml` | under 1 ms | same |
| request to first picture | `modules/WarmWindow.qml` and what is in it | 90 ms, 150 with `halftone` | 10-15 ms |
| rows made by `fuzzel-utils` | `scripts/fuzzel-utils` | panel waited for them | 75 ms, after the panel |

```sh
S=.agents/skills/shell-latency/scripts
$S/key-latency.py                          # every key, through shell-key
$S/key-latency.py scripts/menus.sh apps    # any other command, to compare
$S/frame-latency.sh warm halftone          # the launcher's window as it is
$S/frame-latency.sh new halftone           # one made for each opening
```

Both are safe on the desktop in use: they have their own runtime folder, and `frame-latency.sh` draws on the real graphics card without being visible or clickable. For another panel, change `Look` and `steps` in `frame-latency.qml`.

What makes a measurement lie:

- **The nested tests** draw in software. Use them for what happens, never for how long it takes.
- **An empty list is fast.** `DesktopEntries` fills up one by one after the start; a harness that did not wait for it reported 3 ms.
- **The first opening** is slower than the rest (shaders, fonts, icons). Report it apart, and use the median of the others.
- **The theme matters.** The user has `halftone`, whose dots cost more than all the rest together.
- **A busy computer.** Compare old and new right after each other, not with a number from an hour ago.
- **A sum of parts is a sum of parts.** Say so when you report it.

## 2. What worked, and when to use it again

**Start one process per key.** The old path was sh, bash and Python: 65 ms before the shell heard anything. `shell-key` is zsh with its built-in socket module. Do not add a process to that path, not even a `$(…)`.

**Keep the window, not just its content.** Making a Wayland window and its first picture was the largest part. `WarmWindow` always exists as one clear pixel and only grows. Its content is drawn beside that pixel at full size, so growing changes nothing in it.

- Give each one a different `turn`, or they are all made at once and the shell is deaf just after it starts.
- Set `keepsContent: false` if most of the content changes anyway, as in the sidebar.
- Reset text, selection, scroll and the remembered pointer position when it closes. A window that stays remembers everything that a new one forgot for free.
- Pass the same request object each time. A new one with equal values still makes every binding on it run again.

**Open before the data is there.** The panel opens at its last height and the rows follow. What was typed is kept. An Enter after typing waits for the rows, but only for those of the same menu (`dueName`); an Enter without typing is ignored, because nothing could be seen yet. This is wrong for whatever has to see the focused window (`rename-*`), since the panel takes the focus.

**Draw small, and only once.** A `Canvas` as large as the panel took 80-100 ms. `Shadow.qml` now has two thin strips that move. Look for any `Canvas`, `layer.enabled` or blur whose size follows the panel.

**Do the rest after the first picture.** `WarmWindow.seen` says when that is. Helper windows, such as the sidebar's key catcher, wait for it.

## 3. What it costs

About 7 MB for each ready window and up to 30 MB for the launcher's content. The limit in the design doc is 200 MB for the whole shell, and it is estimated to be near 190. So a window has to earn this: the calendar and the password window are rare and are made when needed. Idle CPU must not rise; a ready window that repaints is a bug.

## 4. Traps

- **A second shell steals the socket.** Quickshell deletes the socket file that is there and makes its own, and the desktop loses its menus. Never load `MenuRequests` in a test shell without its own `XDG_RUNTIME_DIR`. `WAYLAND_DISPLAY` may be an absolute path, so it still finds the compositor.
- **A callback can outlive its QML.** `grabToImage` crashed the whole shell when the sidebar closed during the capture. The callback now lives in a `.pragma library` file (`finisher` in `utils/Dots.js`). Suspect this wherever content goes while its window stays.
- **Late is not the same as dead.** A shell that was busy for a second answered after the fallback had already asked, so the menu opened and closed again. Messages carry `at`, and old ones are ignored.
- **Focus.** niri gives on-demand keyboard focus only to a window that is newly shown, so the sidebar's key catcher has to be new each time. Content in a `Loader` needs `focus: true`, or the keys die after a click.
- **Screenshots.** A window that shrinks can still be in the picture. `Commands.hidden(name)` really takes it away for a moment.
- **Old shell, new scripts.** `scripts/` is live through symlinks as soon as it is merged, but the shell stays at the installed version. `shell-key` has to work with a shell that does not know its messages.

## 5. Before you call it done

Run `bash tests/run-tests.sh --smoke` and the nested test of everything you touched. The nested tests can run three at a time, `leader-nested.sh` alone. If one fails now and then, count how often on your branch and on `dev` (`git archive dev` into a temporary folder) before you call it flaky. One that failed 3 times in 9 here, and never on `dev`, was a test that clicked before the new sidebar was drawn.

Speed work breaks what happens at an odd moment, so try these as well:

- typing and Enter right after the key, faster than the rows
- the pointer resting where a row will appear
- closing in the middle of opening, many times in a row
- another menu opened while the first still waits
- the screen off and on, and the focus on another screen
- the shell stopped, stuck, or older than the scripts

Then compare a screenshot from before and after: faster must not look different. Merging into `dev` and installing change the desktop in use, and restarting the shell drops the stored notifications, so ask for those separately.

## Not done yet

- The sidebar makes its content each time: about 125 ms.
- The first typed letter takes 35-40 ms, because the rows are made again.
- `fuzzel-utils` needs about 75 ms for its rows. It is a separate, private repo.
- The picture of the leader menu was never timed, only its key.
