import QtQuick

// Sidebar state and rules, without any window. A shortcut opens it with the
// keyboard, a click without. It closes when the focus goes elsewhere; pinned it stays
// until it is closed on purpose.
QtObject {
  id: root

  readonly property var tabs: ["waiting", "system"]
  property string tab: "waiting"
  property var waitingRows: [] // utils/Waiting.js
  property var unfolded: [] // parts of them that show everything: "notices", "sessions"
  property var systemIds: []
  property var passive: [] // rows that only show something: the keys pass over them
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
  // Also from outside: the row somebody calls from just now, which is where the shortcut goes.
  property var caller: () => ""
  property var scrollInside: (step) => false
  property var noticesInView: []
  property var expanded: [] // notifications of which all text is shown
  property var expandable: [] // those that have more than they show, or show it all
  readonly property var itemIds: idsOn(tab)
  // Rows a group begins with, for going from one to the next.
  property var systemHeads: []
  property var letters: ({}) // straight to a row of System: { w: "network" }
  readonly property var heads: tab === "system" ? systemHeads : waitingRows.filter((row) => row.section).map((row) => row.id)
  readonly property int selectedIndex: {
    const at = itemIds.indexOf(selectedId);
    return at >= 0 ? at : itemIds.length ? 0 : -1;
  }

  signal moved() // to another row, by the user
  signal gathered(string from, string to) // rows that were opened, to be seen together
  signal chosen(string id) // a session
  signal left(string does, string what) // for something else: "open", "start" or "go" (utils/PanelKeys.js)
  signal activated(string id) // anything else
  // For a notification:
  signal dismissed(string id)
  signal pressed(string id, int index)
  signal cleared()
  signal quietToggled()
  // For a control:
  signal adjusted(string id, int direction)
  signal menuRequested(string id)
  signal backed(string id) // out of what the row is in

  onTabChanged: first()
  onItemIdsChanged: settle()
  onSelectedIdChanged: {
    // Not in the list yet when it is chosen for a list that is on its way.
    const at = itemIds.indexOf(selectedId);
    if (at >= 0) place = at;
  }

  function idsOn(name) {
    return name === "system" ? systemIds : waitingRows.map((row) => row.id);
  }

  // Not by `itemIds`: right after another tab was chosen that is still about the last one.
  function first() {
    const ids = idsOn(tab), calls = caller();
    place = 0;
    selectedId = ids.includes(calls) ? calls : ids[0] ?? "";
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

  function toggleByKey(wanted = "waiting") {
    if (opened && focused && tab === wanted) return close();
    tab = wanted;
    if (!opened || itemIds.includes(caller())) first();
    opened = true;
    focused = true;
  }

  function toggleByClick(wanted) {
    if (opened && tab === wanted) return close();
    first();
    tab = wanted;
    opened = true;
  }

  function close() {
    opened = false;
    focused = false;
    pinned = false;
    unfolded = expanded = [];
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

  function setExpandable(id, able) {
    if (expandable.includes(id) !== able) expandable = able ? expandable.concat([id]) : expandable.filter((other) => other !== id);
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

  // To the beginning of the next group, or of this one and then the one before.
  function moveGroup(way) {
    const places = heads.map((id) => itemIds.indexOf(id)).filter((at) => at >= 0);
    const found = way > 0 ? places.find((at) => at > selectedIndex) : places.filter((at) => at < selectedIndex).pop();
    if (found === undefined) return move(way * itemIds.length);
    move(found - selectedIndex);
  }

  // "system", or what utils/Waiting.js calls it: "session", "notice", "more", "note".
  function kindOf(id) {
    return tab === "system" ? tab : waitingRows.find((row) => row.id === id)?.kind ?? "";
  }

  function toggleMore(id) {
    const part = waitingRows.find((row) => row.id === id).data.part, at = itemIds.indexOf(id);
    const closing = unfolded.includes(part);
    unfolded = closing ? unfolded.filter((other) => other !== part) : unfolded.concat([part]);
    if (closing) return;
    const next = waitingRows.slice(at + 1).findIndex((row) => row.section);
    select(itemIds[at + 1] ?? id); // the first one that was not shown
    gathered(id, itemIds[next < 0 ? itemIds.length - 1 : at + next]);
  }

  // Enter or a click.
  function use(id) {
    const kind = kindOf(id);
    if (kind === "session") choose(id);
    else if (kind === "more") toggleMore(id);
    else if (kind !== "note") activated(id);
  }

  // Super and a key, which niri does not get while the keyboard is here.
  function handleSuper(meaning) {
    if (meaning.does === "close") close();
    else if (meaning.does === "next") handleKey("Down");
    else if (meaning.does === "previous") handleKey("Up");
    else if (meaning.what === "sidebar") toggleByKey("waiting");
    else if (meaning.what === "system") toggleByKey("system");
    else if (meaning.what) {
      leave();
      left(meaning.does, meaning.what);
    }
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
    else if (key === "NextGroup") moveGroup(1);
    else if (key === "PreviousGroup") moveGroup(-1);
    else if (key === "Home") move(-itemIds.length);
    else if (key === "End") move(itemIds.length);
    else if (key === "D" && tab === "waiting") quietToggled();
    else if (tab === "system" && itemIds.includes(letters[key])) select(letters[key]);
    else if (!id) return;
    else if (key === "Enter") use(id);
    else if (kindOf(id) === "more") { if (key === "Right") use(id); }
    else if (kindOf(id) === "notice") {
      if (key === "Delete" || key === "Backspace") dismissed(id); // the next one takes its place
      else if (key === "C") cleared();
      else if (key === "Space" && expandable.includes(id)) toggleExpanded(id);
      else if (key >= "1" && key <= "9") pressed(id, Number(key) - 1);
    }
    else if (kindOf(id) !== "system") return;
    else if (key === "Left") adjusted(id, -1);
    else if (key === "Right") adjusted(id, 1);
    else if (key === "m") menuRequested(id);
    else if (key === "Backspace") backed(id);
  }
}
