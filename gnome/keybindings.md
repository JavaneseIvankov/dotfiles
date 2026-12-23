# GNOME vanilla keybinding mapping

Status: proposed mapping for explicit application through `./apply-keybindings.sh`.

## Desired bindings

| Shortcut | Action | Mapping detail |
|---|---|---|
| `Super+q` | Close active window | GNOME WM `close`; replaces `Alt+q` binding. |
| `Super+d` | Show desktop | GNOME WM `show-desktop`. |
| `Super+h` | No GNOME minimize action | Clears GNOME minimize binding, leaving compositor/SSOT use unshadowed. GNOME vanilla does not provide directional focus. |
| `Super+Space` | Dictation toggle | Custom GNOME binding runs `hyprwhspr-id record toggle`. |
| `Super+n` | Recent window, next | GNOME WM `switch-windows`. |
| `Super+p` | Recent window, previous | GNOME WM `switch-windows-backward`; remove `Super+p` from Mutter `switch-monitor`. |
| `Super+Tab`, `Shift+Super+Tab` | Application switcher | Preserve GNOME `switch-applications` bindings. |

The current `XF86Display` switch-monitor key stays bound. No replacement for `Super+p` is assigned.

## Keep GNOME defaults

Keep unrelated GNOME Shell, media, workspace, screenshot, accessibility, and hardware-key bindings. `Super+f` remains GNOME fullscreen; this is not Niri maximize-column. Input-source switching retains `XF86Keyboard` while releasing `Super+Space`.

## Unsupported without another provider

GNOME vanilla has no directional focus/move, Niri-style tiling, width/height adjustment, grouping, floating-layer focus, workspace reorder, Niri canvas overview, or custom launcher/leader actions. This module does not bind those shortcuts to no-op commands. Workspace-number remapping is outside current scope.
