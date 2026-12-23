import QtQuick

// Sidebar state and rules, without any window. A shortcut opens it with the
// keyboard, a click without. It closes when the focus goes elsewhere; pinned it stays
// until it is closed on purpose.
QtObject {
  id: root

  readonly property var tabs: ["now", "ai", "notif", "system"]
  property string tab: "now"
  property var nowRows: [] // utils/Overview.js
  property var sessions: []
  property var systemIds: []
  property var passive: [] // rows that only show something: the keys pass over them
  property var notifIds: []
  property bool opened: false
  property bool focused: false
  property bool keyboard: false // typing reaches it; follows `focused` a moment later
  property bool pinned: false
  // A click on the bar takes the keyboard too, but then says itself what it is for.
  property real barPressed: 0 // when
  // Always a real one, so the selection stays on it when others come or go.
  property string selectedId: ""
  property int place: 0 // where that is, for when it goes away
  // Set from outside: the row an id is in now, when it has none of its own any more;
  // and scrolling inside a row taller than the list, true when it did.
  property var follow: (id) => ""
  property var scrollInside: (step) => false
  // Whether the two places where a new notification can appear are on screen, while
  // their list is open.
  property bool topInView: true
  property bool restInView: true
  property var noticesInView: [] // on the Now tab
  property var expanded: [] // notifications of which all text is shown
  readonly property var itemIds: tab === "now" ? nowRows.map((row) => row.id) : tab === "ai" ? sessions.map((s) => s.id) : tab === "notif" ? notifIds : systemIds
  readonly property bool inMenu: tab === "system" && itemIds[0] === "back" // of a tray icon
  readonly property int selectedIndex: {
    const at = itemIds.indexOf(selectedId);
    return at >= 0 ? at : itemIds.length ? 0 : -1;
  }

  signal unreadAsked() // scroll to it
  signal moved() // to another row, by the user
  signal chosen(string id) // a session
  signal activated(string id) // anything else
  signal groupAsked(string id) // all notifications of an app, on the Notif tab
  // For a notification:
  signal dismissed(string id)
  signal pressed(string id, int index)
  signal expandAsked(string id)
  signal cleared()
  signal quietToggled()
  // For a control:
  signal adjusted(string id, int direction)
  signal menuRequested(string id)
  signal back()

  onTabChanged: first()
  onItemIdsChanged: settle()
  onSelectedIdChanged: {
    // Not in the list yet when it is chosen for a list that is on its way.
    const at = itemIds.indexOf(selectedId);
    if (at >= 0) place = at;
  }

  function first() {
    place = 0;
    selectedId = "";
    settle();
    moved();
  }

  function select(id) {
    selectedId = id;
    moved();
  }

  // The selected one is gone: go with it into another row, or take what is now there.
  function settle() {
    const at = itemIds.indexOf(selectedId);
    if (at >= 0) place = at;
    else if (itemIds.length) {
      const heir = follow(selectedId);
      selectedId = itemIds.indexOf(heir) >= 0 ? heir : itemIds[Math.min(place, itemIds.length - 1)];
    }
  }

  function toggleByKey(wanted) {
    const same = tab === (wanted || "now");
    if (opened && focused && same) return close();
    if (!opened) first();
    tab = wanted || "now";
    opened = true;
    focused = true;
  }

  function toggleByClick(wanted, unread) {
    if (opened && tab === (wanted || "now")) return unread ? unreadAsked() : close();
    first();
    tab = wanted || "now";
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

  // The focus is somewhere else now.
  function blur() {
    if (opened && !focused && !pinned) close();
  }

  function toggleExpanded(id) {
    expanded = expanded.includes(id) ? expanded.filter((other) => other !== id) : expanded.concat([id]);
  }

  function togglePin() {
    pinned = !pinned;
  }

  function switchTab(step) {
    tab = tabs[(tabs.indexOf(tab) + step + tabs.length) % tabs.length];
  }

  function move(step) {
    if (!itemIds.length) return;
    const last = itemIds.length - 1, way = step < 0 ? -1 : 1;
    let at = Math.max(0, Math.min(last, selectedIndex + step));
    while (passive.includes(itemIds[at]) && at > 0 && at < last) at += way;
    select(itemIds[at]);
  }

  // "session", "notice", "system" or, on the Now tab, "more".
  function kindOf(id) {
    return tab === "now" ? nowRows.find((row) => row.id === id)?.kind ?? "" : { ai: "session", notif: "notice", system: "system" }[tab];
  }

  // Enter or a click.
  function use(id) {
    const kind = kindOf(id);
    if (kind === "session") return choose(id);
    if (kind === "more") {
      const rest = nowRows.find((row) => row.id === id).data;
      tab = rest.tab;
      if (rest.target) select(rest.target);
    } else if (tab === "now" && id.startsWith("app:")) {
      groupAsked(id);
      tab = "notif";
      select(id);
    } else activated(id);
  }

  // The next one takes its place, so holding the key down clears the list.
  function dismissSelected() {
    // On the Now tab one that was not shown yet may come up in its place.
    if (tab === "now") return dismissed(selectedId);
    const at = selectedIndex, id = itemIds[at];
    select(itemIds[at + 1] ?? itemIds[at - 1] ?? "");
    dismissed(id);
  }

  function handleKey(key) {
    const id = selectedIndex >= 0 ? itemIds[selectedIndex] : "";
    if (key === "Escape") leave();
    else if (key === "Tab") switchTab(1);
    else if (key === "BackTab") switchTab(-1);
    else if (key === "p") togglePin();
    else if (key === "Up") { if (!scrollInside(-1)) move(-1); }
    else if (key === "Down") { if (!scrollInside(1)) move(1); }
    else if (key === "PageUp") move(-5);
    else if (key === "PageDown") move(5);
    else if (key === "Home") move(-itemIds.length);
    else if (key === "End") move(itemIds.length);
    else if (key === "D" && tab === "notif") quietToggled();
    else if (!id) return;
    else if (key === "Enter") use(id);
    else if (kindOf(id) === "more") { if (key === "Right") use(id); }
    else if (kindOf(id) === "notice") {
      if (key === "Delete" || key === "Backspace") dismissSelected();
      else if (key === "C" && tab === "notif") cleared();
      else if (key === "Space") expandAsked(id);
      else if (key >= "1" && key <= "9") pressed(id, Number(key) - 1);
    }
    else if (kindOf(id) !== "system") return;
    else if (inMenu && key === "Left") back();
    else if (inMenu && key === "Right") { if (id !== "back") activated(id); }
    else if (key === "Left") adjusted(id, -1);
    else if (key === "Right") adjusted(id, 1);
    else if (key === "m") menuRequested(id);
    else if (key === "Backspace") back();
  }
}
