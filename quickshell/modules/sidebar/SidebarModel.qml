import QtQuick

// Sidebar state and rules, without any window. A shortcut opens it with the
// keyboard, a click without; pinned it stays until it is closed on purpose.
QtObject {
  id: root

  property var sessions: []
  property bool opened: false
  property bool focused: false
  property bool pinned: false
  property string selectedId: ""
  readonly property int selectedIndex: {
    const at = sessions.findIndex((s) => s.id === selectedId);
    return at >= 0 ? at : sessions.length ? 0 : -1;
  }

  signal chosen(string id)

  function toggleByKey() {
    if (opened && focused) return close();
    if (!opened) selectedId = "";
    opened = true;
    focused = true;
  }

  function toggleByClick() {
    if (opened) return close();
    selectedId = "";
    opened = true;
  }

  function close() {
    opened = false;
    focused = false;
    pinned = false;
  }

  function choose(id) {
    leave();
    chosen(id);
  }

  // Give the keyboard back; only a pinned sidebar stays visible.
  function leave() {
    if (pinned) focused = false;
    else close();
  }

  function togglePin() {
    pinned = !pinned;
  }

  function move(step) {
    if (!sessions.length) return;
    selectedId = sessions[Math.max(0, Math.min(sessions.length - 1, selectedIndex + step))].id;
  }

  function handleKey(key) {
    if (key === "Escape") leave();
    else if (key === "p") togglePin();
    else if (key === "Up") move(-1);
    else if (key === "Down") move(1);
    else if (key === "Enter" && selectedIndex >= 0) choose(sessions[selectedIndex].id);
  }
}
