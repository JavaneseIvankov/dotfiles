.pragma library

// fuzzel's keys, and ctrl+j / ctrl+k to move. Unlike there Tab only moves, also when one row is
// left, and ctrl+s saves where something is written: neither runs anything.
// Whatever is not here is ordinary typing and goes to the text field.
var SHIFT = 0x02000000;
var CTRL = 0x04000000;
var ALT = 0x08000000;
var BACKTAB = 0x01000002; // shift+tab, whatever the modifiers say

var NAMES = {
  0x01000000: "esc", 0x01000001: "tab", 0x01000002: "tab", 0x01000003: "backspace", 0x01000004: "enter", 0x01000005: "enter",
  0x01000007: "delete", 0x01000010: "home", 0x01000011: "end", 0x01000012: "left", 0x01000013: "up", 0x01000014: "right",
  0x01000015: "down", 0x01000016: "pageup", 0x01000017: "pagedown", 0x5b: "["
};

var ACTIONS = {
  "esc": "cancel", "ctrl+g": "cancel", "ctrl+c": "cancel", "ctrl+[": "cancel",
  "enter": "execute", "ctrl+y": "execute",
  "tab": "next-wrap",
  "shift+enter": "execute-input", "ctrl+s": "save",
  "ctrl+tab": "insert-selected", "shift+delete": "forget",
  "up": "previous", "ctrl+p": "previous", "down": "next", "ctrl+n": "next", "ctrl+j": "next",
  "pageup": "previous-page", "pagedown": "next-page", "ctrl+home": "first", "ctrl+end": "last",
  "ctrl+b": "left", "ctrl+f": "right", "alt+b": "left-word", "alt+f": "right-word",
  "ctrl+left": "left-word", "ctrl+right": "right-word", "ctrl+a": "home", "ctrl+e": "end",
  "ctrl+u": "delete-before", "ctrl+k": "delete-after", "ctrl+shift+backspace": "delete-all",
  "ctrl+h": "delete-left", "alt+backspace": "delete-left-word", "ctrl+backspace": "delete-left-word", "ctrl+w": "delete-left-word",
  "alt+d": "delete-right-word", "ctrl+delete": "delete-right-word"
};

// `atEnd`: nothing after the cursor. There fuzzel's ctrl+k has nothing to delete, so it
// can be the partner of ctrl+j. `taken`: the keys of what can be done with the row; they come
// before editing, but an arrow only where it has no further to go in the text (`atStart` for the
// left one). Those with Super are for PanelKeys.js.
function action(key, modifiers, atEnd, taken, atStart) {
  var name = NAMES[key] || (key > 0x20 && key < 0x7f ? String.fromCharCode(key).toLowerCase() : "");
  if (!name) return "";
  if (key === BACKTAB) return "previous-wrap";
  var held = (modifiers & CTRL ? "ctrl+" : "") + (modifiers & ALT ? "alt+" : "") + (modifiers & SHIFT ? "shift+" : "");
  if (taken && taken.indexOf(held + name) >= 0 && (held || (name === "right" ? atEnd : name !== "left" || atStart))) return "press:" + held + name;
  if (taken && name === "+" && held === "shift+" && taken.indexOf(name) >= 0) return "press:" + name; // where that is a key of its own
  if (atEnd && held + name === "ctrl+k") return "previous";
  return ACTIONS[held + name] || (modifiers & ALT ? "nothing" : ""); // alt+q is not a q
}

function wordLeft(text, cursor) {
  return text.slice(0, cursor).replace(/\S*\s*$/, "").length;
}

function wordRight(text, cursor) {
  return cursor + /^\s*\S*/.exec(text.slice(cursor))[0].length;
}

// What an editing action makes of the text; null when it is not one.
function edit(text, cursor, name) {
  function cut(from, to) { return { text: text.slice(0, from) + text.slice(to), cursor: from }; }
  function go(to) { return { text: text, cursor: Math.max(0, Math.min(text.length, to)) }; }
  switch (name) {
  case "left": return go(cursor - 1);
  case "right": return go(cursor + 1);
  case "left-word": return go(wordLeft(text, cursor));
  case "right-word": return go(wordRight(text, cursor));
  case "home": return go(0);
  case "end": return go(text.length);
  case "delete-before": return cut(0, cursor);
  case "delete-after": return cut(cursor, text.length);
  case "delete-all": return cut(0, text.length);
  case "delete-left": return cut(Math.max(0, cursor - 1), cursor);
  case "delete-left-word": return cut(wordLeft(text, cursor), cursor);
  case "delete-right-word": return cut(cursor, wordRight(text, cursor));
  }
  return null;
}

// Whether holding the key does it again and again: moving and typing, but nothing that is
// done to a row, because the next one takes its place.
function repeats(action) {
  return !/^(press:|custom-|cancel$|execute$|execute-input$|save$|insert-selected$|forget$)/.test(action);
}

// What the list is about, from the prompt it was made with: "SWITCH:" or only ">".
var TITLES = { apps: "Apps", switch: "Windows", cliphist: "Clipboard", todo: "Todo" };

function title(request) {
  if (!request) return "";
  if (!request.prompt && /\?\s*$/.test(request.placeholder || "")) return request.placeholder;
  var given = (request.prompt || "").replace(/[\s:>]+$/, "").trim();
  if (/[?!.]$/.test(given)) return given;
  if (TITLES[request.name] && request.lines !== 0 && (!given || given === given.toUpperCase())) return TITLES[request.name];
  return given === given.toUpperCase() ? given.slice(0, 1) + given.slice(1).toLowerCase() : given;
}

// Buttons for what has a key of its own, so the mouse can do it too. `keys`: ShellConfig.KEYS.
function buttons(request, keys) {
  if (!request) return [];
  if (request.lines === 0) return [{ key: "enter", label: request.name === "park" ? "keep for later" : "ok", action: "execute" }];
  if (request.name === "apps") {
    return [{ key: "shift+del", label: "forget", action: "forget" }, { key: "shift+enter", label: "run as command", action: "execute-input" }];
  }
  if (request.name === "todo") return [{ key: "ctrl+s", label: "add", action: "execute-input" }];
  // custom-1 leaves with exit code 10, as in fuzzel. Only their main list has row numbers; the questions
  // after it do not.
  if (request.index && request.name === "switch") return [{ key: keys.edit, label: "rename", action: "custom-2" }];
  if (request.index && request.name === "cliphist") {
    return [{ key: keys.remove, label: "delete", action: "custom-1" }, { key: keys.clear, label: "clear all", action: "custom-10" }];
  }
  return [];
}
