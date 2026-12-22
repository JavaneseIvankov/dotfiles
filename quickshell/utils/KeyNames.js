.pragma library

// Key event -> the key names keymaps.md uses ("e", "M", "1", "Escape").
// Modifiers other than Shift are ignored on purpose: after Super+E the thumb is
// often still on Super when the next letter arrives, and that must still count.
var ESCAPE = 0x01000000;
var BACKSPACE = 0x01000003;
var SHIFT = 0x02000000;
var CTRL = 0x04000000;

function fromEvent(key, modifiers) {
  if (key === ESCAPE) return "Escape";
  // Ctrl+Backspace is what kanata sends for Right Alt + p; it is not "go back".
  if (key === BACKSPACE) return modifiers & CTRL ? "" : "Backspace";
  if (key < 0x21 || key > 0x7e) return "";
  var character = String.fromCharCode(key);
  return modifiers & SHIFT ? character : character.toLowerCase();
}
