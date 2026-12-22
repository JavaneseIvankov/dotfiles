.pragma library

function emptyLeader() {
  return { root: { kind: "submenu", key: null, label: "Leader", children: [] } };
}

function emptyRoles() {
  return { order: [], tokens: ({}) };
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
