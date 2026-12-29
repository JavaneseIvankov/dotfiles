.pragma library
.import "KeyNames.js" as KeyNames

// What Super means while the shell has the keyboard: specs/keymaps.md 5.2.2. The same
// shortcuts are in niri/config.kdl, which does not get them then; tests/modes.test.mjs
// compares the two.
var SHIFT = 0x02000000;
var CTRL = 0x04000000;
var ALT = 0x08000000;
var SUPER = 0x10000000;

// Opened with scripts/shell-key.
var OPENS = { "t": "focus", "shift+t": "park", "d": "apps", "w": "switch", "v": "cliphist", "e": "leader", "a": "sidebar", "shift+a": "system", "ctrl+alt+a": "system" };
// Roles of specs/keymaps.md, only from the sidebar.
var STARTS = { "enter": "$TERMINAL", "shift+s": "$TERMINAL", "s": "$DROPDOWN_TERMINAL" };
// Actions of niri, only from the sidebar.
var GOES = {
  "h": "focus-column-left", "left": "focus-column-left", "l": "focus-column-right", "right": "focus-column-right",
  "home": "focus-column-first", "end": "focus-column-last",
  "u": "focus-workspace-down", "pagedown": "focus-workspace-down", "i": "focus-workspace-up", "pageup": "focus-workspace-up",
  "1": "focus-workspace 1", "2": "focus-workspace 2", "3": "focus-workspace 3", "4": "focus-workspace 4", "5": "focus-workspace 5",
  "6": "focus-workspace 6", "7": "focus-workspace 7", "8": "focus-workspace 8", "9": "focus-workspace 9",
  "tab": "focus-window-previous", "n": "focus-window-previous" // its list of recent windows only opens from niri itself
};
var MOVES = { "j": "next", "down": "next", "k": "previous", "up": "previous" };
// Into a row and out of it again. In the sidebar those are the columns of niri.
var TURNS = { "l": "in", "right": "in", "h": "out", "left": "out" };

function isSuper(key) {
  return key === 0x01000022 || key === 0x01000053 || key === 0x01000054; // Meta, Super_L, Super_R
}

// "shift+a" for Super+Shift+A; "" without Super.
function chord(key, modifiers) {
  if (!(modifiers & SUPER)) return "";
  return (modifiers & CTRL ? "ctrl+" : "") + (modifiers & ALT ? "alt+" : "") + (modifiers & SHIFT ? "shift+" : "")
    + (KeyNames.fromEvent(key, 0).toLowerCase() || "?");
}

// { does: "close" | "next" | "previous" | "in" | "out" | "press" | "open" | "start" | "go" | "nothing", what },
// or null when it is not about Super. `sidebar`: it is not a panel but the sidebar. `taken`:
// the keys of what can be done there now ("super+f"); they come before opening something.
function meaning(key, modifiers, sidebar, taken) {
  var pressed = chord(key, modifiers);
  if (!pressed) return null;
  if (pressed === "q") return { does: "close" };
  if (MOVES[pressed]) return { does: MOVES[pressed] };
  if (!sidebar && TURNS[pressed]) return { does: TURNS[pressed] };
  if (taken && taken.indexOf("super+" + pressed) >= 0) return { does: "press", what: "super+" + pressed };
  if (OPENS[pressed]) return { does: "open", what: OPENS[pressed] };
  if (sidebar && STARTS[pressed]) return { does: "start", what: STARTS[pressed] };
  if (sidebar && GOES[pressed]) return { does: "go", what: GOES[pressed] };
  return { does: "nothing" };
}

// Goes somewhere in the panel, and does nothing to what is there.
function moves(does) {
  return repeats(does) || does === "in" || does === "out";
}

// Holding the key does only this again and again.
function repeats(does) {
  return does === "next" || does === "previous";
}
