import QtQuick
import QtTest
import qs.modules.sidebar
import qs.components
import "../../quickshell/utils/Sessions.js" as Sessions
import "../../quickshell/utils/Overview.js" as Overview

TestCase {
  id: test
  name: "Sidebar"
  width: 380
  height: 600
  visible: true
  when: windowShown

  property var chosen: []
  property var did: []

  SidebarModel {
    id: model
    systemIds: ["volume", "cpu"]
    onChosen: (id) => test.chosen.push(id)
    onActivated: (id) => test.did.push("activate " + id)
    onAdjusted: (id, direction) => test.did.push(id + " " + direction)
    onMenuRequested: (id) => test.did.push("menu " + id)
    onBacked: (id) => test.did.push("back " + id)
    onCleared: test.did.push("clear")
    onQuietToggled: test.did.push("quiet")
    onGroupAsked: (id) => test.did.push("group " + id)
    onPressed: (id, index) => test.did.push("button " + id + " " + index)
    onDismissed: (id) => test.did.push("close " + id)
  }

  SidebarView {
    id: view
    anchors.fill: parent
    model: model
    now: 600000
    notifications: ({ rows: model.notifIds.map((id) => ({ id: id })), doNotDisturb: false, unread: 2 })
    notificationRows: []
    controls: ({
      heading: (id) => id === "volume" ? "Controls" : "",
      row: (id) => ({ label: id, value: "50%", fraction: id === "volume" ? 0.5 : -1, alert: false, icon: "", enabled: true, action: id === "volume", verb: id === "volume" ? "mute" : "", more: id === "volume" ? "mixer" : "" }),
      set: (id, percent) => test.did.push(id + "=" + percent)
    })
  }

  SidebarKeys { id: keys; model: model }

  SignalSpy { id: jumps; target: notice; signalName: "chosen" }
  SignalSpy { id: dismissals; target: notice; signalName: "dismissed" }

  NoticeView {
    id: notice
    y: 500
    session: test.session("n", "needs", 0, { name: "a-very-long-workspace-name-that-does-not-fit-here" })
  }

  function session(id, state, since, more) {
    return Object.assign({ id: id, name: id, title: "title", agent: "claude", state: state, detail: "", since: since,
      unread: false, app: "", active: false, pids: [] }, more || {});
  }

  function init() {
    chosen = [];
    did = [];
    model.close();
    model.tab = "ai";
    model.sessions = Sessions.parse(JSON.stringify([session("d", "done", 1), session("w", "working", 1),
      session("n2", "needs", 300000), session("n1", "needs", 60000)]));
    keys.forceActiveFocus();
  }

  function item(name) {
    var found = findChild(view, name);
    verify(found, "missing " + name);
    return found;
  }

  function test_orderCountsAndBadInput() {
    compare(model.sessions.map((s) => s.id), ["n1", "n2", "w", "d"]);
    compare(Sessions.counts(model.sessions), { needs: 2, working: 1, finished: 1, fresh: 0 });
    compare(Sessions.counts([session("a", "done", 1, { unread: true })]).fresh, 1);
    compare(Sessions.parse("{half"), null);
    compare(Sessions.parse('[{"id":"x","state":"new-state"}, null]'), []);
    compare([Sessions.age(0, 5), Sessions.age(600000, 600000), Sessions.age(60000, 600000), Sessions.age(1, 7200001), Sessions.age(1, 172800001)],
      ["now", "now", "9m", "2h", "2d"]);
  }

  // The bar said "0 finished" above a list full of finished ones.
  function test_barAndListAgree() {
    model.sessions = [session("w", "working", 1), session("new", "done", 3, { unread: true }), session("old", "done", 2)];
    model.toggleByClick("ai");
    const shown = model.sessions.map((s) => findChild(item("card-" + s.id), "status").text);
    compare(shown, ["9m", "new 9m", "9m"]);
    const marks = model.sessions.map((s) => findChild(item("card-" + s.id), "mark"));
    compare(marks.map((mark) => mark.state + mark.fresh), ["workingfalse", "donetrue", "donefalse"]);
    compare(Sessions.summary(model.sessions), "0 need you, 1 working, 2 finished (1 new)");
    compare(marks.filter((mark) => mark.state === "done").length, Sessions.counts(model.sessions).finished);
    compare(Sessions.marks(model.sessions), [{ state: "working", count: 1 }, { state: "done", count: marks.filter((mark) => mark.fresh).length }]);
    compare(Sessions.when(session("n", "needs", 60000), 420000), "needs you 6m");
    compare(Sessions.when(session("n", "needs", 60000), 420000, true), "6m");
    compare(Sessions.summary([]), "0 need you, 0 working, 0 finished");
  }

  function test_vimKeys() {
    model.sessions = Array.from({ length: 12 }, (_, i) => session("s" + i, "working", i + 1));
    model.toggleByKey("ai");
    const at = [];
    const press = (key, modifiers) => { keyClick(key, modifiers || Qt.NoModifier); at.push(model.selectedIndex); };
    press(Qt.Key_J);
    press(Qt.Key_K);
    press(Qt.Key_D, Qt.ControlModifier);
    press(Qt.Key_U, Qt.ControlModifier);
    press(Qt.Key_G, Qt.ShiftModifier);
    press(Qt.Key_G);
    press(Qt.Key_G);
    press(Qt.Key_PageDown);
    compare(at, [1, 0, 5, 0, 11, 0, 0, 5]);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_H);
    keyClick(Qt.Key_L);
    compare([model.tab, model.selectedIndex, chosen.length], ["ai", 5, 0], "nothing to change or close here");
    keyClick(Qt.Key_H, Qt.ShiftModifier);
    compare(model.tab, "updates");
    keyClick(Qt.Key_H, Qt.ShiftModifier);
    compare(model.tab, "system");
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_H);
    compare(did, ["volume 1", "volume -1"]);
    keyClick(Qt.Key_L, Qt.ShiftModifier);
    keyClick(Qt.Key_L, Qt.ShiftModifier);
    compare(model.tab, "ai");
  }

  function test_oneKeyFurtherIsOneGroupFurther() {
    model.toggleByKey("ai"); // n1 n2, w, d
    const at = [];
    ["J", "J", "J", "K", "K", "K"].forEach((key) => { keyClick(key, Qt.ShiftModifier); at.push(model.selectedId); });
    compare(at, ["w", "d", "d", "w", "n1", "n1"]);
    model.systemHeads = ["volume", "cpu"];
    model.tab = "system";
    keyClick(Qt.Key_J, Qt.ShiftModifier);
    compare(model.selectedId, "cpu");
    now([session("n", "needs", 1), session("w", "working", 1)], 2);
    model.tab = "updates";
    at.length = 0;
    for (let i = 0; i < 3; i++) { at.push(model.selectedId); keyClick(Qt.Key_J, Qt.ShiftModifier); }
    compare(at, ["n", "n:0", "volume"]);
    model.systemHeads = [];
  }

  function test_leavingWhatWasOpened() {
    openSystem();
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_Backspace);
    compare(did, ["back cpu"]);
  }

  function test_vimClosesANotification() {
    model.notifIds = ["n:1", "n:2"];
    model.toggleByKey("notif");
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_X);
    compare(did, ["close n:2"]);
    model.notifIds = [];
  }

  function test_messageOnlyForNewUnwatchedWaits() {
    var waiting = [session("a", "needs", 1, { app: "orca-ide", active: true })];
    var working = [session("a", "working", 1)];
    compare(Sessions.newlyWaiting(null, waiting, null), null, "already waiting when the shell starts");
    compare(Sessions.newlyWaiting(working, waiting, null).id, "a");
    compare(Sessions.newlyWaiting(waiting, waiting, null), null, "said once");
    compare(Sessions.newlyWaiting(working, waiting, { app_id: "orca-ide", pid: 1 }), null, "being looked at");
    compare(Sessions.newlyWaiting(working, waiting, { app_id: "kitty", pid: 1 }).id, "a");
    var terminal = [session("a", "needs", 1, { pids: [40, 41] })];
    compare(Sessions.newlyWaiting(working, terminal, { app_id: "kitty", pid: 41 }), null);
    compare(Sessions.newlyWaiting(working, terminal, { app_id: "kitty", pid: 42 }).id, "a");
  }

  function test_shortcutTakesTheKeyboardAndClickDoesNot() {
    model.toggleByClick("ai");
    verify(model.opened && !model.focused);
    model.toggleByKey("ai");
    verify(model.opened && model.focused, "the shortcut then moves the keyboard there");
    model.toggleByKey("ai");
    verify(!model.opened);
  }

  function test_keyboardOnly() {
    model.toggleByKey("ai");
    keyClick(Qt.Key_Down, Qt.MetaModifier);
    keyClick(Qt.Key_Down);
    compare(model.selectedIndex, 2);
    keyClick(Qt.Key_Up);
    keyClick(Qt.Key_Return);
    compare(chosen, ["n2"]);
    verify(!model.opened);
    model.toggleByKey("ai");
    compare(model.selectedIndex, 0, "starts at the longest wait again");
    keyClick(Qt.Key_P);
    keyClick(Qt.Key_Escape);
    verify(model.opened && model.pinned && !model.focused, "pinned: Esc only gives the keyboard back");
  }

  function test_closesWhenTheFocusGoesElsewhere() {
    model.toggleByKey("ai");
    model.blur();
    verify(model.opened, "it has the focus");
    model.focused = false;
    model.blur();
    verify(!model.opened);
    model.toggleByClick("ai");
    model.togglePin();
    model.blur();
    verify(model.opened, "pinned");
    model.togglePin();
    model.blur();
    verify(!model.opened);
  }

  function test_selectionFollowsTheSession() {
    model.toggleByKey("ai");
    model.move(1);
    compare(model.selectedId, "n2");
    model.sessions = [session("new", "needs", 1), session("n1", "needs", 2), session("n2", "needs", 3)];
    compare(model.selectedIndex, 2);
    model.sessions = [];
    compare(model.selectedIndex, -1);
    keyClick(Qt.Key_Return);
    compare(chosen, []);
  }

  function test_selectionStaysWhenOthersArrive() {
    model.toggleByKey("ai");
    compare(model.selectedId, "n1", "a real one from the start");
    model.sessions = [session("new", "needs", 1), session("n1", "needs", 2), session("w", "working", 3)];
    compare(model.selectedId, "n1");
    model.sessions = [session("new", "needs", 1), session("w", "working", 3)];
    compare(model.selectedId, "w", "what took its place");
    model.sessions = [];
    model.sessions = [session("later", "needs", 1)];
    compare(model.selectedId, "later");
  }

  function test_newRowsLeaveTheListWhereItIs() {
    const many = (count) => Array.from({ length: count }, (_, i) => session("s" + (100 - count + i), "working", i + 1));
    rows.clear();
    many(30).forEach((one) => rows.append({ modelData: one }));
    model.sessions = many(30);
    view.sessionRows = rows;
    model.toggleByKey("ai");
    const list = item("list");
    tryVerify(() => list.count === 30);
    keyClick(Qt.Key_End);
    tryVerify(() => list.atYEnd);
    keyClick(Qt.Key_Home);
    tryVerify(() => list.atYBeginning);
    list.contentY += 700;
    wait(50);
    // A session that is done goes to the end: the model then moves up all others.
    const top = () => { const at = list.indexAt(10, list.contentY + 5); return [model.sessions[at].id, list.itemAtIndex(at).y - list.contentY].join(); };
    const before = top(), moved = model.sessions.slice(1).concat([Object.assign({}, model.sessions[0], { state: "done" })]);
    model.sessions = moved;
    rows.move(1, 0, 29);
    wait(50);
    compare(top(), before);
    const seen = list.indexAt(10, list.contentY + 100), y = list.itemAtIndex(seen).mapToItem(view, 0, 0).y;
    model.sessions = [many(31)[0]].concat(moved);
    rows.insert(0, { modelData: many(31)[0] });
    wait(50);
    compare(list.itemAtIndex(seen + 1).mapToItem(view, 0, 0).y, y);
    view.sessionRows = Qt.binding(() => model.sessions);
  }

  ListModel { id: rows; dynamicRoles: true }

  function test_keysOnAnotherTabLeaveTheSessionsAlone() {
    model.sessions = Array.from({ length: 30 }, (_, i) => session("s" + i, "working", i + 1));
    model.notifIds = Array.from({ length: 30 }, (_, i) => "n:" + i);
    model.toggleByKey("notif");
    for (let i = 0; i < 25; i++) keyClick(Qt.Key_Down);
    wait(50);
    model.focused = false;
    model.tab = "ai";
    wait(50);
    verify(item("list").atYBeginning);
    model.notifIds = [];
  }

  function test_saysWhenItCannotRead() {
    model.sessions = [];
    model.toggleByClick("ai");
    compare(item("empty").text, "No AI sessions");
    view.aiStatus = "failed";
    verify(/cannot be read/.test(item("empty").text));
    view.aiStatus = "ok";
  }

  function test_mouseOnly() {
    model.toggleByClick("ai");
    mouseClick(item("pin"));
    verify(model.pinned);
    mouseClick(item("card-w"));
    compare(chosen, ["w"]);
    verify(model.opened, "a pinned sidebar stays");
    mouseClick(item("close"));
    verify(!model.opened);
  }

  function test_noticeClicks() {
    verify(notice.implicitWidth <= 380);
    mouseClick(notice, 30, 10);
    compare(jumps.count, 1);
    mouseClick(findChild(notice, "dismiss"));
    compare(dismissals.count, 1);
    compare(jumps.count, 1);
  }

  function test_tabsSayWhatWaitsThere() {
    model.toggleByClick("updates");
    compare([item("tab-ai").note, item("tab-notif").note], ["2!", "2"]);
    model.sessions = [session("c", "done", 1, { unread: true })];
    compare(item("tab-ai").note, "✓1");
    model.sessions = [];
    compare(item("tab-ai").note, "");
  }

  function test_keysThatCanBeClicked() {
    model.notifIds = ["n:1"];
    model.toggleByClick("notif");
    waitForRendering(view);
    mouseClick(item("clear"));
    mouseClick(item("quiet"));
    compare(did, ["clear", "quiet"]);
    verify(!findChild(view, "hint"), "keys for a selected row only while the keyboard is here");
    model.toggleByKey("notif");
    tryVerify(() => findChild(view, "hint") !== null);
    model.notifIds = [];
  }

  function test_keysPassOverWhatOnlyShows() {
    model.systemIds = ["volume", "load", "cpu"];
    model.passive = ["load"];
    openSystem();
    keyClick(Qt.Key_J);
    compare(model.selectedId, "cpu");
    keyClick(Qt.Key_K);
    compare(model.selectedId, "volume");
    model.passive = [];
    model.systemIds = ["volume", "cpu"];
  }

  function message(id, app, count, more) {
    const item = Object.assign({ key: "n:" + id, app: app, summary: "About " + app, body: "one two three four five ".repeat(20), picture: "", icon: "", code: "",
      urgency: 1, progress: -1, buttons: [{ text: "Later" }], opens: false, stays: false, time: 0 }, more || {});
    return { id: count > 1 ? "app:" + app : item.key, app: app, item: item, count: count, urgent: false };
  }

  // What the shell gives the Updates tab. `count` notifications from as many apps.
  function now(sessions, count, more) {
    const notices = Array.from({ length: count }, (_, i) => message(i, "App " + i, 1)).concat(more || []);
    model.updateRows = Overview.rows({ sessions: Sessions.order(sessions), status: "ok", notices: notices, system: ["volume", "cpu"] });
  }

  function test_nowListsOnlyWhatMatters() {
    const ids = (from) => Overview.rows(from).map((row) => row.id);
    const old = [1, 2, 3].map((i) => session("old" + i, "done", i));
    const from = { sessions: Sessions.order(old.concat([session("w", "working", 1), session("new", "done", 9, { unread: true }), session("n", "needs", 5)])),
      status: "ok", notices: [], system: ["volume"] };
    compare(ids(from), ["n", "w", "new", "more:ai", "more:notif", "volume"]);
    const label = (from, id) => Overview.rows(from).find((row) => row.id === id).data.label;
    compare([label(from, "more:ai"), label(from, "more:notif")], ["3 finished", "No notifications"]);
    compare(Overview.rows(from).map((row) => row.section), ["AI", "", "", "", "Notifications", ""]);
    from.sessions = Array.from({ length: 6 }, (_, i) => session("s" + i, "working", i + 1));
    from.notices = [0, 1, 2, 3, 4].map((i) => message(i, "App " + i, 1));
    compare(ids(from), ["s0", "s1", "s2", "s3", "more:ai", "n:0", "n:1", "n:2", "more:notif", "volume"]);
    compare([label(from, "more:ai"), label(from, "more:notif")], ["2 more", "2 more"]);
    from.sessions = [];
    from.status = "failed";
    from.notices = null;
    compare(ids(from), ["more:ai", "volume"], "swaync has the notifications");
    verify(/cannot be read/.test(label(from, "more:ai")));
  }

  function test_nowByKeyboard() {
    now([session("n", "needs", 1), session("w", "working", 1), session("old1", "done", 9), session("old2", "done", 5)], 2, [message(7, "Chat", 3)]);
    model.toggleByKey();
    compare([model.tab, model.selectedId], ["updates", "n"]);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_C, Qt.ShiftModifier);
    compare(did, [], "nothing of the kind for a session");
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_1);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_Return);
    compare(did, ["button n:0 0", "close n:0", "activate n:0"]);
    did = [];
    keyClick(Qt.Key_G, Qt.ShiftModifier);
    keyClick(Qt.Key_K);
    compare(model.selectedId, "volume", "from the list into what stays at the bottom");
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_H);
    keyClick(Qt.Key_M);
    keyClick(Qt.Key_Return);
    compare(did, ["volume 1", "volume -1", "menu volume", "activate volume"]);
    did = [];
    model.select("app:Chat");
    model.notifIds = ["n:0", "app:Chat"];
    keyClick(Qt.Key_Return);
    compare([model.tab, model.selectedId, did.join()], ["notif", "app:Chat", "group app:Chat"]);
    model.notifIds = [];
    model.toggleByKey();
    model.sessions = Sessions.order([session("n", "needs", 1), session("w", "working", 1), session("old1", "done", 9), session("old2", "done", 5)]);
    model.select("more:ai");
    keyClick(Qt.Key_Return);
    compare([model.tab, model.selectedId], ["ai", "old1"], "at the first one that was not shown");
    model.toggleByKey();
    keyClick(Qt.Key_Return);
    compare([chosen.join(), model.opened], ["n", false]);
  }

  function test_nowByMouse() {
    now([session("n", "needs", 1), session("old", "done", 1)], 1);
    model.toggleByClick("updates");
    verify(!model.focused);
    const row = (id) => { let found; tryVerify(() => (found = findChild(view, "update-" + id)) !== null); return found; };
    const last = (id, button) => mouseClick(row(id), 60, row(id).height - 6, button || Qt.LeftButton);
    last("n:0", Qt.RightButton);
    mouseClick(row("volume"), 10, 10);
    const slider = findChild(row("volume"), "slider");
    mouseClick(slider, slider.width / 2, 6);
    compare(did, ["close n:0", "activate volume", "volume=50"]);
    verify(findChild(row("n:0"), "body").lineCount <= 2, "only the start");
    last("n");
    compare(chosen, ["n"]);
  }

  function test_nowKnowsWhatWasSeen() {
    now([1, 2, 3, 4].map((i) => session("s" + i, "needs", i, { detail: "a long question ".repeat(20) })), 3);
    model.toggleByKey();
    const list = item("updates");
    tryVerify(() => list.count === model.updateRows.filter((row) => row.kind !== "system").length);
    verify(list.contentHeight > list.height);
    tryVerify(() => model.noticesInView.length < 3);
    verify(!model.noticesInView.includes("n:2"), "below the edge");
    model.select("n:2");
    tryVerify(() => model.noticesInView.includes("n:2"));
    model.tab = "ai";
    tryVerify(() => model.noticesInView.length === 0);
  }

  function openSystem(shown) {
    model.toggleByKey("ai");
    keyClick(Qt.Key_Tab);
    compare(model.tab, "notif");
    keyClick(Qt.Key_Tab);
    compare(model.tab, "system");
    tryVerify(shown || (() => findChild(view, "row-cpu") !== null));
  }

  function test_systemByKeyboard() {
    openSystem();
    keyClick(Qt.Key_Right);
    keyClick(Qt.Key_Left);
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_M);
    keyClick(Qt.Key_Backspace);
    compare(did, ["volume 1", "volume -1", "activate cpu", "menu cpu", "back cpu"]);
    verify(model.opened, "stays open to change more");
    keyClick(Qt.Key_Tab);
    compare(model.tab, "updates");
    keyClick(Qt.Key_Backtab);
    compare(model.tab, "system");
    model.tab = "ai";
    compare(model.selectedIndex, 0);
  }

  function test_shortcutOfAnotherTabSwitches() {
    openSystem();
    model.toggleByKey("ai");
    verify(model.opened && model.tab === "ai");
    model.toggleByKey("ai");
    verify(!model.opened);
    model.toggleByClick("system");
    model.toggleByClick("ai");
    verify(model.opened && model.tab === "ai");
  }

  function test_systemByMouse() {
    model.toggleByClick("ai");
    mouseClick(item("tab-system"));
    tryVerify(() => findChild(view, "row-cpu") !== null);
    var volume = item("row-volume"), slider = findChild(volume, "slider");
    mouseClick(slider, slider.width / 4, 6);
    mousePress(slider, slider.width / 2, 6);
    mouseMove(slider, slider.width * 2, 6);
    mouseRelease(slider, slider.width * 2, 6);
    compare(did, ["volume=25", "volume=50", "volume=100"]);
    did = [];
    const more = findChild(volume, "more");
    mouseMove(volume, 20, 10);
    tryCompare(more, "visible", true);
    mouseClick(more, 10, more.height - 1);
    mouseClick(item("row-cpu"), 20, 10);
    compare(did, ["menu volume", "activate cpu"]);
    did = [];
    mouseClick(volume, 20, 10);
    mouseClick(volume, 20, 10, Qt.RightButton);
    mouseWheel(volume, 20, 10, 0, 60);
    compare(did, ["activate volume", "menu volume"], "half a notch does nothing yet");
    mouseWheel(volume, 20, 10, 0, 60);
    compare(did[2], "volume 1");
  }

  BarButton {
    id: button
    x: 0
    y: 560
    width: 60
    height: 30
    text: "1"
    tip: "name"
    scrollable: true
    onClicked: (which) => test.did.push("click " + which)
    onScrolled: (direction) => test.did.push("scroll " + direction)
  }

  function test_barButton() {
    mouseMove(button, 6, 6);
    tryCompare(button, "tipShown", true);
    mouseClick(button, 5, 5, Qt.MiddleButton);
    mouseWheel(button, 5, 5, 0, -240);
    compare(did, ["click " + Qt.MiddleButton, "scroll -1", "scroll -1"]);
    wait(700);
    verify(!button.tipShown, "a click hides the name, for as long as the pointer stays");
    const full = button.implicitWidth;
    button.text = "a long title that does not fit";
    tryVerify(() => button.implicitWidth > full);
    button.maximumTextWidth = 20;
    tryVerify(() => button.implicitWidth <= 20 + Tokens.gap * 2);
    verify(button.textWidth > 100, "it knows how much there is");
    button.maximumTextWidth = Infinity;
    button.text = "1";
    button.reserve = 3;
    const widths = ["7", "42", "100"].map((text) => { button.text = text; waitForRendering(button); return button.implicitWidth; });
    compare(widths, [widths[2], widths[2], widths[2]], "a longer number moves nothing beside it");
    button.reserve = 0;
    button.alert = true;
    verify(findChild(button, "alert").visible, "not only by colour");
    button.alert = false;
  }
}
