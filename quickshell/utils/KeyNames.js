.pragma library

// Key event -> the key names keymaps.md uses ("e", "M", "1", "Escape").
// Modifiers other than Shift are ignored on purpose: after Super+E the thumb is
// often still on Super when the next letter arrives, and that must still count.
var ESCAPE = 0x01000000;
var BACKSPACE = 0x01000003;
var NAMED = {
  0x01000004: "Enter", 0x01000005: "Enter", // main and keypad
  0x01000013: "Up", 0x01000015: "Down", 0x01000012: "Left", 0x01000014: "Right",
  0x01000001: "Tab", 0x01000002: "BackTab",
  0x01000007: "Delete", 0x20: "Space", 0x01000010: "Home", 0x01000011: "End",
  0x01000016: "PageUp", 0x01000017: "PageDown"
};
var SHIFT = 0x02000000;
var CTRL = 0x04000000;

function fromEvent(key, modifiers) {
  if (key === ESCAPE) return "Escape";
  // Ctrl+Backspace is what kanata sends for Right Alt + p; it is not "go back".
  if (key === BACKSPACE) return modifiers & CTRL ? "" : "Backspace";
  if (NAMED[key]) return NAMED[key];
  if (key < 0x21 || key > 0x7e) return "";
  var character = String.fromCharCode(key);
  return modifiers & SHIFT ? character : character.toLowerCase();
}

// Vim's keys, for surfaces where letters are not typed and not a choice of their own.
// Large letters go further in the same direction: J and K by group, H and L by tab.
// "gg" needs no memory: the second "g" goes to the same place.
var VIM = { j: "Down", k: "Up", h: "Left", l: "Right", g: "Home", G: "End", H: "BackTab", L: "Tab", J: "NextGroup", K: "PreviousGroup", x: "Delete" };

function vim(key, modifiers) {
  var name = fromEvent(key, modifiers);
  if (modifiers & CTRL && name === "d") return "PageDown";
  if (modifiers & CTRL && name === "u") return "PageUp";
  return VIM[name] || name;
}
