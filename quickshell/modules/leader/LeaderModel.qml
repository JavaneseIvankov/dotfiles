import QtQuick

// Pure model over the generated SSOT tree (quickshell/generated/leader.json).
// Commands come from the model; nothing here maps an action to a binary.
// Deliberately Quickshell-free so it can be exercised offscreen by
// qmltestrunner: the parsed trees are injected, nothing here touches the disk.
QtObject {
  id: root

  // Parsed JSON model, injected by LeaderMenu.
  property var leader: null
  property bool opened: false
  // Keys pressed so far, e.g. ["p", "o"] for Power & Session > Danger Layer.
  property var path: []
  // A letter that is not in the menu. What comes after it is most likely the rest of a word,
  // and one of its letters could be "Power Off": so nothing more is chosen by letters until
  // Backspace.
  property string wrong: ""
  onPathChanged: wrong = ""

  readonly property var rootNode: leader ? leader.root : null
  readonly property var current: nodeFor(path)
  readonly property var children: current && current.children ? current.children : []
  readonly property bool atRoot: path.length === 0
  // Names of the levels passed through, without their notes: ["Leader", "Launch"].
  readonly property var titles: {
    var out = [rootNode ? rootNode.label : ""];
    for (var i = 1; i <= path.length; i++) {
      var node = nodeFor(path.slice(0, i));
      if (node) out.push(node.label.replace(/\s*\(.*\)$/, ""));
    }
    return out;
  }

  function setModel(leaderData) {
    leader = leaderData;
    opened = false;
    path = [];
  }

  function nodeFor(keys) {
    var node = rootNode;
    for (var i = 0; node && i < keys.length; i++) {
      var kids = node.children || [];
      var next = null;
      for (var j = 0; j < kids.length; j++) {
        if (kids[j].key === keys[i]) { next = kids[j]; break; }
      }
      node = next;
    }
    return node;
  }

  function childFor(key) {
    var kids = children;
    for (var i = 0; i < kids.length; i++) {
      if (kids[i].key === key) return kids[i];
    }
    return null;
  }

  function childKeys() {
    var out = [];
    for (var i = 0; i < children.length; i++) out.push(children[i].key);
    return out;
  }

  function childLabels() {
    var out = [];
    for (var i = 0; i < children.length; i++) out.push(children[i].label);
    return out;
  }

  // Resolve one key press against the current level. Submenus descend and
  // return null; leaves return { action, command } for the executor seam.
  function pressKey(key) {
    var child = childFor(key);
    if (!child) return null;
    if (child.kind === "submenu") {
      path = path.concat([key]);
      return null;
    }
    return { action: child.action || null, command: child.command || "" };
  }

  function open() {
    if (!opened) path = [];
    wrong = "";
    opened = true;
  }

  function close() {
    opened = false;
    path = [];
    wrong = "";
  }

  function toggle() {
    if (opened) close();
    else open();
  }

  // One level up; stays put at the top level.
  function back() {
    if (!atRoot) path = path.slice(0, -1);
  }

  // Escape at any depth returns to the default state.
  function reset() {
    path = [];
  }

  // Menu-level key handling: Escape closes at any depth, Backspace goes up one
  // level, or on after a wrong letter, keys are ignored
  // while closed, leaves resolve to { action, command } for the executor.
  function handleKey(key) {
    if (key === "Escape") {
      close();
      return null;
    }
    if (!opened) return null;
    if (key === "Backspace") {
      if (wrong) wrong = "";
      else back();
      return null;
    }
    if (!wrong && key.length === 1 && !childFor(key)) wrong = key;
    if (wrong) return null;
    var hit = pressKey(key);
    if (hit) close();
    return hit;
  }

  // Whether typing reaches the menu; its window tells.
  property bool keyboard: false

  // Current submenu as JSON: path plus the children the menu renders.
  function stateJson() {
    return JSON.stringify({
      open: opened,
      keyboard: keyboard,
      path: path,
      wrong: wrong,
      keys: childKeys(),
      labels: childLabels()
    });
  }
}
