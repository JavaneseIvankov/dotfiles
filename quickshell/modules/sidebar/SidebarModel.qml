import QtQuick

// Sidebar state and rules, without any window. A shortcut opens it with the
// keyboard, a click without; pinned it stays until it is closed on purpose.
QtObject {
  id: root

  readonly property var tabs: ["ai", "system"]
  property string tab: "ai"
  property var sessions: []
  property var systemIds: []
  property bool opened: false
  property bool focused: false
  property bool pinned: false
  property string selectedId: ""
  readonly property var itemIds: tab === "ai" ? sessions.map((s) => s.id) : systemIds
  readonly property int selectedIndex: {
    const at = itemIds.indexOf(selectedId);
    return at >= 0 ? at : itemIds.length ? 0 : -1;
  }

  signal chosen(string id) // a session
  // On the System tab:
  signal activated(string id)
  signal adjusted(string id, int direction)
  signal menuRequested(string id)
  signal back()

  onTabChanged: selectedId = ""

  function toggleByKey(wanted) {
    const same = tab === (wanted || "ai");
    if (opened && focused && same) return close();
    if (!opened) selectedId = "";
    tab = wanted || "ai";
    opened = true;
    focused = true;
  }

  function toggleByClick(wanted) {
    if (opened && tab === (wanted || "ai")) return close();
    selectedId = "";
    tab = wanted || "ai";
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

  function switchTab(step) {
    tab = tabs[(tabs.indexOf(tab) + step + tabs.length) % tabs.length];
  }

  function move(step) {
    if (!itemIds.length) return;
    selectedId = itemIds[Math.max(0, Math.min(itemIds.length - 1, selectedIndex + step))];
  }

  function handleKey(key) {
    const id = selectedIndex >= 0 ? itemIds[selectedIndex] : "";
    if (key === "Escape") leave();
    else if (key === "Tab") switchTab(1);
    else if (key === "BackTab") switchTab(-1);
    else if (key === "p") togglePin();
    else if (key === "Up") move(-1);
    else if (key === "Down") move(1);
    else if (key === "Enter" && tab === "ai") { if (id) choose(id); }
    else if (tab !== "system" || !id) return;
    else if (key === "Enter") activated(id);
    else if (key === "Left") adjusted(id, -1);
    else if (key === "Right") adjusted(id, 1);
    else if (key === "m") menuRequested(id);
    else if (key === "Backspace") back();
  }
}
