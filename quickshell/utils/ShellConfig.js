.pragma library

function emptyLeader() {
  return { root: { kind: "submenu", key: null, label: "Leader", children: [] } };
}

function emptyRoles() {
  return { order: [], tokens: ({}) };
}

// What can be done with a row of a list besides Enter. A name means the same in every list,
// so it has one key everywhere: "remove" cancels a task, closes a window and deletes what was
// copied. Super and the first letter of the word, but not a letter that opens a panel
// (PanelKeys.js); only "edit" shares one. The table for people is in specs/keymaps.md 5.2.1.
var KEYS = {
  finish: "super+f", break: "super+b", edit: "super+e", reset: "super+r", remove: "super+x", clear: "super+shift+x",
  go: "super+g", since: "super+s", no: "super+n", undo: "super+z",
  copy: "super+c", move: "super+m"
};

// "Shift+Alt+D" -> "alt+shift+d", as utils/PickerKeys.js writes it. Without super, ctrl or alt it
// would be typing, and then this is "".
function chord(given) {
  var parts = /^((?:(?:super|ctrl|alt|shift)\+)+)([!-~])$/.exec(typeof given === "string" ? given.replace(/\s/g, "").toLowerCase() : "");
  if (!parts || !/super|ctrl|alt/.test(parts[1])) return "";
  return ["super+", "ctrl+", "alt+", "shift+"].filter(function(one) { return parts[1].indexOf(one) >= 0; }).join("") + parts[2];
}

// The keys with what someone has changed: { "finish": "ctrl+d" }. What cannot be used is
// reported and left as it was.
function parseKeys(text, report) {
  var keys = Object.assign({}, KEYS), given = {};
  if (!String(text).trim()) return keys;
  try {
    given = JSON.parse(String(text));
    if (!given || typeof given !== "object" || Array.isArray(given)) throw new Error("not a list of names and keys");
  } catch (error) {
    if (report) report(String(error));
    return keys;
  }
  Object.keys(given).forEach(function(name) {
    if (name === "held") {
      if (HELD.indexOf(given.held) < 0 && report) report("held is " + HELD.join(" or "));
      return;
    }
    var key = chord(given[name]);
    if (!KEYS.hasOwnProperty(name)) { if (report) report(name + " is not one of " + Object.keys(KEYS).join(", ")); }
    else if (!key) { if (report) report(name + " needs a key with super, ctrl or alt, like super+f"); }
    else keys[name] = key;
  });
  var names = Object.keys(keys), twice = names.filter(function(name) { return names.some(function(other) { return other !== name && keys[other] === keys[name]; }); });
  if (!twice.length) return keys;
  if (report) report(twice.join(" and ") + " have the same key, so none is changed");
  return Object.assign({}, KEYS);
}

// What Super means in a list while it is still held from opening it: { "held": "super" } in
// the same file. "typing": nothing until it is let go, and letters are letters.
var HELD = ["typing", "super"];

function parseHeld(text) {
  try {
    var held = JSON.parse(String(text)).held;
    return HELD.indexOf(held) >= 0 ? held : HELD[0];
  } catch (error) {
    return HELD[0]; // parseKeys says why
  }
}

function validLeaderNode(node, isRoot) {
  if (!node || typeof node !== "object" || Array.isArray(node)) return false;
  if (isRoot ? node.kind !== "submenu" : node.kind !== "submenu" && node.kind !== "action") return false;
  if (!isRoot && (typeof node.key !== "string" || !node.key)) return false;
  if (!isRoot && typeof node.label !== "string") return false;
  if (node.kind === "submenu") {
    if (!Array.isArray(node.children)) return false;
    return node.children.every(function(child) { return validLeaderNode(child, false); });
  }
  return typeof node.command === "string" && node.command !== ""
    && node.action && typeof node.action === "object" && !Array.isArray(node.action);
}

// `report` hears why a file could not be used.
function parseLeader(text, report) {
  try {
    var value = JSON.parse(String(text));
    if (!value || typeof value !== "object" || Array.isArray(value)
      || !value.root || typeof value.root !== "object" || Array.isArray(value.root)
      || !validLeaderNode(value.root, true)) {
      throw new Error("not a menu tree");
    }
    return value;
  } catch (error) {
    if (report) report(String(error));
    return emptyLeader();
  }
}

function parseRoles(text, report) {
  try {
    var value = JSON.parse(String(text));
    if (!value || typeof value !== "object" || Array.isArray(value)
      || !Array.isArray(value.order) || !value.order.every(function(token) { return typeof token === "string"; })
      || !value.tokens || typeof value.tokens !== "object" || Array.isArray(value.tokens)
      || Object.keys(value.tokens).some(function(token) {
        var entry = value.tokens[token];
        return !entry || typeof entry !== "object" || Array.isArray(entry)
          || typeof entry.token !== "string" || typeof entry.provider !== "string";
      })) {
      throw new Error("not a table of roles");
    }
    return value;
  } catch (error) {
    if (report) report(String(error));
    return emptyRoles();
  }
}
