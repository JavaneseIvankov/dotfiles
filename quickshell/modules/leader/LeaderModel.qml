import QtQuick

// Pure model over the generated SSOT trees (quickshell/generated/leader.json +
// roles.json). Deliberately Quickshell-free so it can be exercised offscreen by
// qmltestrunner: the parsed trees are injected, nothing here touches the disk.
QtObject {
  id: root

  // Parsed JSON models. LeaderMenu feeds these from FileView + JSON.parse.
  property var leader: null
  property var roles: null
  property bool opened: false
  // Keys pressed so far, e.g. ["p", "o"] for Power & Session > Danger Layer.
  property var path: []

  readonly property var rootNode: leader ? leader.root : null
  readonly property var current: nodeFor(path)
  readonly property var children: current && current.children ? current.children : []
  readonly property bool atRoot: path.length === 0

  function setModels(leaderData, rolesData) {
    leader = leaderData;
    roles = rolesData;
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
    var action = child.action ? child.action : null;
    return { action: action, command: action ? resolveCommand(action) : "" };
  }

  function open() {
    opened = true;
  }

  function close() {
    opened = false;
    path = [];
  }

  function toggle() {
    if (opened) close();
    else open();
  }

  // Escape at any depth returns to the default state.
  function reset() {
    path = [];
  }

  // Menu-level key handling: Escape closes at any depth, keys are ignored
  // while closed, leaves resolve to { action, command } for the executor.
  function handleKey(key) {
    if (key === "Escape") {
      close();
      return null;
    }
    if (!opened) return null;
    var hit = pressKey(key);
    if (hit) close();
    return hit;
  }

  // Current submenu as JSON: path plus the children the menu renders.
  function stateJson() {
    return JSON.stringify({
      open: opened,
      path: path,
      keys: childKeys(),
      labels: childLabels()
    });
  }

  function resolveRole(token) {
    if (!roles || !roles.tokens || !token) return "";
    var entry = roles.tokens[token];
    return entry && entry.provider ? entry.provider : "";
  }

  // Leaf action -> command string. Role leaves resolve through roles.json;
  // arg leaves map onto the compositor's own verbs.
  function resolveCommand(action) {
    if (!action) return "";
    if (action.role) return resolveRole(action.role);
    var arg = action.arg === undefined || action.arg === null ? "" : String(action.arg);
    switch (action.kind) {
    case "screenshot":
      if (arg === "area") return "grim -g \"$(slurp)\" - | wl-copy";
      if (arg === "window") return "niri msg action screenshot-window";
      return "niri msg action screenshot-screen";
    case "layout":
      return "niri msg action " + arg.replace(/_/g, "-");
    case "system":
      if (arg === "lock") return resolveRole("$SCREEN_LOCKER");
      if (arg === "suspend") return "systemctl suspend";
      if (arg === "power_off_monitors") return "niri msg action power-off-monitors";
      if (arg === "reboot") return "systemctl reboot";
      if (arg === "poweroff") return "systemctl poweroff";
      return "";
    case "scale":
      return "niri msg output eDP-1 scale " + arg;
    default:
      return "";
    }
  }
}
