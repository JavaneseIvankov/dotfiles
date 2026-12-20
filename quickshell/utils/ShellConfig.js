.pragma library

function emptyLeader() {
  return { root: { kind: "submenu", key: null, label: "Leader", children: [] } };
}

function emptyRoles() {
  return { order: [], tokens: ({}) };
}

function parseLeader(text) {
  try {
    var value = JSON.parse(String(text));
    if (!value || typeof value !== "object" || Array.isArray(value)
      || !value.root || typeof value.root !== "object" || Array.isArray(value.root)
      || value.root.kind !== "submenu" || !Array.isArray(value.root.children)) {
      return emptyLeader();
    }
    return value;
  } catch (error) {
    return emptyLeader();
  }
}

function parseRoles(text) {
  try {
    var value = JSON.parse(String(text));
    if (!value || typeof value !== "object" || Array.isArray(value)
      || !Array.isArray(value.order) || !value.tokens || typeof value.tokens !== "object"
      || Array.isArray(value.tokens)) {
      return emptyRoles();
    }
    return value;
  } catch (error) {
    return emptyRoles();
  }
}
