.pragma library
.import "Match.js" as Match

// The rules of the picker's modes: what a prefix means, and rows made from data the
// shell already has. Nothing here runs anything. The modes are in services/Modes.qml.

// What the typed text asks for: { key, filter, query }, key "" for the ordinary list.
//   ".a fix"   mode ".a", looking for "fix"      ".a! fix"   the same, only those waiting
//   "."        the list of modes                 "=2*3"      a mode without a dot
//   ".config"  no mode: more letters follow. Nor is a dot after a space.
// `locked` is a prefix that was taken out of the text ("", ".a", ".a!").
function parse(text, modes, locked) {
  var own = prefix(text, modes);
  if (own) return own;
  var kept = locked ? prefix(locked, modes) : null;
  if (!kept) return { key: "", filter: "", query: text };
  var rest = /^(\S)(?:\s+(.*))?$/.exec(text);
  if (!kept.filter && rest && rest[1] in find(modes, kept.key).filters) return { key: kept.key, filter: rest[1], query: rest[2] || "" };
  return { key: kept.key, filter: kept.filter, query: text };
}

function find(modes, key) {
  return modes.filter(function (mode) { return mode.key === key; })[0] || null;
}

function prefix(text, modes) {
  var parts = /^(\.[^\s]?)([^\s]?)(?:\s+(.*))?$/.exec(text);
  var mode = parts && find(modes, parts[1]);
  if (mode && (!parts[2] || parts[2] in mode.filters)) return { key: mode.key, filter: parts[2], query: parts[3] || "" };
  mode = text && text[0] !== "." ? find(modes, text[0]) : null;
  return mode ? { key: mode.key, filter: "", query: text.slice(1) } : null;
}

// The prefix is finished and can become a label: a space follows it, or it needs none.
function finished(text, modes) {
  var own = prefix(text, modes);
  if (!own || own.key === ".") return "";
  return own.key[0] !== "." || /\s/.test(text) ? own.key + own.filter : "";
}

// ------------------------------------------------------------------ rows

function agentRows(sessions, filter, when) {
  var states = { "!": "needs", ">": "working", "+": "done" };
  return sessions.filter(function (s) { return !filter || s.state === states[filter]; }).map(function (s) {
    return { id: s.id, label: s.name, note: when(s), mark: s.state, fresh: s.state === "done" && !!s.unread,
      others: [s.title, s.agent, s.detail].map(function (text) { return String(text || "").toLowerCase(); }),
      preview: [s.title, s.state === "needs" ? s.detail : ""].filter(Boolean).join("\n\n") };
  });
}

function seconds(window) {
  var at = window.focus_timestamp;
  return at ? at.secs + at.nanos / 1e9 : 0;
}

// The last used first and the one you are in at the end, so Enter alone goes back. That
// one is asked of the workspace: while the launcher has the keyboard no window has it.
function windowRows(windows, workspaces, aliases) {
  var place = workspaces.filter(function (one) { return one.is_focused; })[0];
  var here = place ? place.active_window_id : null;
  return windows.slice().sort(function (a, b) { return (a.id === here ? 1 : 0) - (b.id === here ? 1 : 0) || seconds(b) - seconds(a); }).map(function (w) {
    var on = workspaces.filter(function (one) { return one.id === w.workspace_id; })[0];
    return { id: "window:" + w.id, window: w.id, label: (aliases[w.id] || w.title || w.app_id) + " (" + w.app_id + ")", icon: w.app_id,
      others: [String(w.title || "").toLowerCase()],
      note: w.id === here ? "here" : on ? "workspace " + (on.name || on.idx) : "" };
  });
}

// fuzzel-utils keeps "id|name" lines below the session they belong to; ids of an
// earlier session mean other windows now.
function aliases(text, session) {
  var lines = String(text || "").split("\n"), out = {};
  if (lines[0] !== "!session " + session) return out;
  lines.slice(1).forEach(function (line) {
    var at = line.indexOf("|");
    if (at > 0) out[line.slice(0, at)] = line.slice(at + 1);
  });
  return out;
}

// Every command of the leader menu, with the keys that do the same without searching.
function commandRows(root, trigger) {
  var out = [];
  function walk(node, names, keys, danger) {
    if (node.kind === "action") {
      out.push({ id: "command:" + keys.join(" "), label: names.map(function (name) { return name.replace(/\s*\([^()]*\)$/, ""); }).concat([node.label]).join(" › "), note: keys.join(" "), command: node.command, danger: danger });
      return;
    }
    node.children.forEach(function (child) {
      walk(child, node === root ? [] : names.concat([node.label]), keys.concat([child.key]), danger || /^Danger\b/.test(child.label));
    });
  }
  walk(root, [], [trigger], false);
  return out;
}

// "  12.5 /srv/code" as `zoxide query -ls` writes it, the best first.
function folderRows(text, home) {
  return String(text || "").split("\n").map(function (line) { return /^\s*([\d.]+)\s+(\/.*)$/.exec(line); }).filter(Boolean).map(function (found) {
    var path = found[2];
    return { id: "folder:" + path, path: path, count: Number(found[1]), label: path === home ? "~" : path.indexOf(home + "/") === 0 ? "~" + path.slice(home.length) : path };
  });
}

// The parked thoughts as `tasks.sh parked` writes them, those that have what was typed.
function parkedRows(text, typed, today) {
  var list = [];
  try { list = JSON.parse(text || "[]"); } catch (error) {}
  var rows = list.map(function (one) {
    var days = Math.round((Date.parse(today) - Date.parse(one.day)) / 86400000);
    return { id: "parked:" + one.path, label: one.title, path: one.path, note: isNaN(days) ? "" : days < 1 ? "today" : days === 1 ? "yesterday" : days + " days" };
  });
  return typed ? Match.filter(rows, typed, true).map(function (found) { return rows[found.index]; }) : rows;
}

// "volume 40" -> { words: "volume", number: 40 }
function amount(query) {
  var found = /^(.*?)\s*\b(\d{1,3})%?\s*$/.exec(query);
  return found && Number(found[2]) <= 100 ? { words: found[1], number: Number(found[2]) } : { words: query, number: -1 };
}

// A list in its own order, but what was typed correctly before what only comes close:
// "old" is one mistake away from "build". (Super+V does it as fuzzel does, without this.)
function exactFirst(matches) {
  return matches.filter(function (match) { return match.exact; }).concat(matches.filter(function (match) { return !match.exact; }));
}

// At most `most` of each group, the group with the best match first. A group's first
// row carries its name. What only comes close is noise as soon as something is right.
function grouped(matches, items, most) {
  var groups = [];
  var right = matches.filter(function (match) { return match.exact; });
  (right.length ? right : matches).forEach(function (match) {
    var name = items[match.index].group;
    var group = groups.filter(function (one) { return one.name === name; })[0];
    if (!group) groups.push(group = { name: name, list: [] });
    if (group.list.length < most) group.list.push(match);
  });
  return groups.reduce(function (all, group) {
    return all.concat(group.list.map(function (match, i) { return Object.assign({ heading: i ? "" : group.name }, match); }));
  }, []);
}

// ------------------------------------------------------------- calculator

// + - * / ^ ( ) and percent, where "80+10%" is 88. null while it is not finished.
function calculate(text) {
  var parts = String(text).replace(/\s+/g, "").replace(/×/g, "*").replace(/÷/g, "/").match(/\d+\.?\d*|\.\d+|[-+*\/^()%]|./g) || [];
  var at = 0;
  var wrong = false;

  function sum() {
    var value = product().value;
    while (parts[at] === "+" || parts[at] === "-") {
      var sign = parts[at++] === "+" ? 1 : -1;
      var right = product();
      value += sign * (right.percent ? value * right.value : right.value);
    }
    return value;
  }
  function product() {
    var left = power();
    while (parts[at] === "*" || parts[at] === "/") {
      var times = parts[at++] === "*";
      var right = power().value;
      left = { value: times ? left.value * right : left.value / right, percent: false };
    }
    return left;
  }
  function power() {
    if (parts[at] === "-") {
      at++;
      var under = power();
      return { value: -under.value, percent: under.percent };
    }
    var base = single();
    if (parts[at] !== "^") return base;
    at++;
    return { value: Math.pow(base.value, power().value), percent: false };
  }
  function single() {
    var part = parts[at++], value = NaN;
    if (part === "(") {
      value = sum();
      if (parts[at++] !== ")") wrong = true;
    } else if (/^[\d.]/.test(part || "")) value = Number(part);
    else wrong = true;
    var percent = parts[at] === "%";
    if (percent) at++;
    return { value: percent ? value / 100 : value, percent: percent };
  }

  if (!parts.length) return null;
  var result = sum();
  return wrong || at < parts.length || !isFinite(result) ? null : String(Number(result.toPrecision(12)));
}
