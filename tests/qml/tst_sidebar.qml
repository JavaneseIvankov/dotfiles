import QtQuick
import QtTest
import qs.modules.sidebar
import qs.components
import "../../quickshell/utils/Sessions.js" as Sessions
import "../../quickshell/utils/Waiting.js" as Waiting

TestCase {
  id: test
  name: "Sidebar"
  width: 380
  height: 600
  visible: true
  when: windowShown

  property var sessions: []
  property var notices: []
  property string status: "ok"
  property var chosen: []
  property var did: []
  property string calls: ""

  SidebarModel {
    id: model
    waitingRows: Waiting.rows({ sessions: test.sessions, status: test.status, notices: test.notices, unfolded: unfolded })
    systemIds: ["volume", "cpu"]
    caller: () => test.calls
    onChosen: (id) => test.chosen.push(id)
    onActivated: (id) => test.did.push("activate " + id)
    onAdjusted: (id, direction) => test.did.push(id + " " + direction)
    onMenuRequested: (id) => test.did.push("menu " + id)
    onBacked: (id) => test.did.push("back " + id)
    onCleared: test.did.push("clear")
    onQuietToggled: test.did.push("quiet")
    onPressed: (id, index) => test.did.push("button " + id + " " + index)
    onDismissed: (id) => test.did.push("close " + id)
    onLeft: (does, what) => test.did.push(does + " " + what)
  }

  SidebarView {
    id: view
    anchors.fill: parent
    model: model
    now: 600000
    notifications: ({ enabled: true, doNotDisturb: false })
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
    visible: false
    session: test.session("n", "needs", 0, { name: "a-very-long-workspace-name-that-does-not-fit-here" })
  }

  function session(id, state, since, more) {
    return Object.assign({ id: id, name: id, title: "title", agent: "claude", state: state, detail: "", since: since,
      unread: false, app: "", active: false, pids: [] }, more || {});
  }

  function init() {
    chosen = [];
    did = [];
    calls = "";
    model.close();
    model.tab = "waiting";
    notices = [];
    status = "ok";
    sessions = Sessions.parse(JSON.stringify([session("d", "done", 1), session("w", "working", 1),
      session("n2", "needs", 300000), session("n1", "needs", 60000)]));
    keys.forceActiveFocus();
  }

  function item(name) {
    var found = findChild(view, name);
    verify(found, "missing " + name);
    return found;
  }

  function test_orderCountsAndBadInput() {
    compare(sessions.map((s) => s.id), ["n1", "n2", "w", "d"]);
    compare(Sessions.counts(sessions), { needs: 2, working: 1, finished: 1, fresh: 0 });
    compare(Sessions.counts([session("a", "done", 1, { unread: true })]).fresh, 1);
    compare(Sessions.parse("{half"), null);
    compare(Sessions.parse('[{"id":"x","state":"new-state"}, null]'), []);
    compare([Sessions.age(0, 5), Sessions.age(600000, 600000), Sessions.age(60000, 600000), Sessions.age(1, 7200001), Sessions.age(1, 172800001)],
      ["now", "now", "9m", "2h", "2d"]);
  }

  // The bar said "0 finished" above a list full of finished ones.
  function test_aCardSaysHowItStands() {
    sessions = [session("w", "working", 1), session("new", "done", 3, { unread: true }), session("old", "done", 2)];
    model.unfolded = ["sessions"];
    model.toggleByClick("waiting");
    const ids = ["new", "w", "old"];
    compare(ids.map((id) => findChild(item("row-" + id), "status").text), ["new 9m", "9m", "9m"]);
    compare(ids.map((id) => findChild(item("row-" + id), "mark")).map((mark) => mark.state + mark.fresh), ["donetrue", "workingfalse", "donefalse"]);
    compare(Sessions.summary(sessions), "0 need you, 1 working, 2 finished (1 new)");
    compare(Sessions.when(session("n", "needs", 60000), 420000), "needs you 6m");
    compare(Sessions.when(session("n", "needs", 60000), 420000, true), "6m");
    compare(Sessions.summary([]), "0 need you, 0 working, 0 finished");
  }

  function test_vimKeys() {
    sessions = Array.from({ length: 12 }, (_, i) => session("s" + i, "working", i + 1));
    model.toggleByKey();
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
    compare([model.tab, model.selectedIndex, chosen.length, did.length], ["waiting", 5, 0, 0], "nothing to change or close here");
    keyClick(Qt.Key_H, Qt.ShiftModifier);
    compare(model.tab, "system");
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_H);
    compare(did, ["volume 1", "volume -1"]);
    keyClick(Qt.Key_L, Qt.ShiftModifier);
    compare(model.tab, "waiting");
  }

  function test_oneKeyFurtherIsOneGroupFurther() {
    notices = [message(0, "App 0", 1), message(1, "App 1", 1)];
    model.toggleByKey(); // n1 n2, two notifications, w and "1 finished"
    const at = [];
    ["J", "J", "J", "K", "K", "K"].forEach((key) => { keyClick(key, Qt.ShiftModifier); at.push(model.selectedId); });
    compare(at, ["n:0", "w", "more:sessions", "w", "n:0", "n1"]);
    model.systemHeads = ["volume", "cpu"];
    model.tab = "system";
    keyClick(Qt.Key_J, Qt.ShiftModifier);
    compare(model.selectedId, "cpu");
    model.systemHeads = [];
  }

  function test_leavingWhatWasOpened() {
    openSystem();
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_Backspace);
    compare(did, ["back cpu"]);
  }

  function test_vimClosesANotification() {
    sessions = [];
    notices = [message(1, "A", 1), message(2, "B", 1), message(3, "C", 1)];
    model.toggleByKey();
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_X);
    compare(did, ["close n:2"]);
    notices = [notices[0], notices[2]];
    compare(model.selectedId, "n:3", "the next one takes its place, so holding x clears the list");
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
    model.toggleByClick("waiting");
    verify(model.opened && !model.focused);
    model.toggleByKey();
    verify(model.opened && model.focused, "the shortcut then moves the keyboard there");
    model.toggleByKey();
    verify(!model.opened);
  }

  function test_whoCalledIsWhereYouLand() {
    calls = "n2";
    model.toggleByKey();
    compare(model.selectedId, "n2", "not the longest wait, which is n1");
    compare(model.selectedIndex, 1, "and nobody changes places");
    keyClick(Qt.Key_Return);
    compare(chosen, ["n2"]);
    calls = "";
    model.toggleByKey();
    compare(model.selectedId, "n1", "without a message it is the longest wait");
    keyClick(Qt.Key_P);
    keyClick(Qt.Key_Escape);
    calls = "n2";
    model.toggleByKey();
    compare([model.focused, model.selectedId], [true, "n2"], "also when it is pinned");
    model.toggleByKey();
    verify(!model.opened, "the same key still closes it");
    model.toggleByClick("waiting");
    compare(model.selectedId, "n2");
    model.close();
    model.toggleByKey("system");
    compare(model.selectedId, "volume", "System is about something else");
    model.toggleByKey();
    compare(model.selectedId, "n2");
    calls = "gone";
    model.close();
    model.toggleByKey();
    compare(model.selectedId, "n1", "it was answered meanwhile");
  }

  function test_oneNumberOfWhoWaits() {
    const said = (needs, fresh, unread) => Waiting.said(Waiting.count({ needs: needs, working: 2, finished: 5, fresh: fresh }, unread));
    compare(said(0, 0, 0), "", "who works or was seen does not wait");
    compare(said(0, 1, 3), "4 waiting for you");
    compare(said(1, 0, 0), "1 needs you");
    compare(said(2, 1, 1), "2 need you, 2 waiting", "in the two parts of the bar");
  }

  function test_super() {
    const press = (key, modifiers) => keyClick(key, Qt.MetaModifier | (modifiers || 0));
    model.toggleByKey();
    press(Qt.Key_J);
    compare(model.selectedIndex, 1);
    press(Qt.Key_K);
    for (const key of [Qt.Key_R, Qt.Key_P, Qt.Key_X]) press(key);
    compare([model.selectedIndex, model.focused, model.pinned].join(" "), "0 true false", "nothing");
    press(Qt.Key_A, Qt.ShiftModifier);
    compare(model.tab, "system");
    press(Qt.Key_A);
    compare(model.tab, "waiting");
    press(Qt.Key_A);
    verify(!model.opened);
    compare(did, []);

    // Away: it goes, or pinned only gives the keyboard back.
    model.toggleByKey();
    press(Qt.Key_H);
    verify(!model.opened);
    model.toggleByKey();
    model.togglePin();
    press(Qt.Key_T);
    verify(model.opened && model.pinned && !model.focused);
    compare(did, ["go focus-column-left", "open focus"]);

    model.toggleByKey();
    verify(model.focused, "back to the pinned one");
    compare(item("close").key, "super+q");
    press(Qt.Key_Q);
    verify(!model.opened && !model.pinned);
    compare(item("close").key, "esc");
  }

  function test_keyboardOnly() {
    model.toggleByKey();
    keyClick(Qt.Key_Down, Qt.MetaModifier);
    keyClick(Qt.Key_Down);
    compare(model.selectedIndex, 2);
    keyClick(Qt.Key_Up);
    keyClick(Qt.Key_Return);
    compare(chosen, ["n2"]);
    verify(!model.opened);
    model.toggleByKey();
    compare(model.selectedIndex, 0, "starts at the longest wait again");
    keyClick(Qt.Key_P);
    keyClick(Qt.Key_Escape);
    verify(model.opened && model.pinned && !model.focused, "pinned: Esc only gives the keyboard back");
  }

  function test_closesWhenTheFocusGoesElsewhere() {
    model.toggleByKey();
    model.blur();
    verify(model.opened, "it has the focus");
    model.focused = false;
    model.blur();
    verify(!model.opened);
    model.toggleByClick("waiting");
    model.togglePin();
    model.blur();
    verify(model.opened, "pinned");
    model.togglePin();
    model.blur();
    verify(!model.opened);
  }

  function test_selectionFollowsTheSession() {
    model.toggleByKey();
    model.move(1);
    compare(model.selectedId, "n2");
    sessions = [session("new", "needs", 1), session("n1", "needs", 2), session("n2", "needs", 3)];
    compare(model.selectedIndex, 2);
    sessions = [];
    compare(model.selectedIndex, -1);
    keyClick(Qt.Key_Return);
    compare(chosen, []);
  }

  function test_selectionStaysWhenOthersArrive() {
    model.toggleByKey();
    compare(model.selectedId, "n1", "a real one from the start");
    sessions = [session("new", "needs", 1), session("n1", "needs", 2), session("w", "working", 3)];
    compare(model.selectedId, "n1");
    sessions = [session("new", "needs", 1), session("w", "working", 3)];
    compare(model.selectedId, "w", "what took its place");
    sessions = [];
    sessions = [session("later", "needs", 1)];
    compare(model.selectedId, "later");
  }

  function test_newRowsLeaveTheListWhereItIs() {
    const many = (count) => Array.from({ length: count }, (_, i) => session("s" + (100 - count + i), "working", i + 1));
    const fill = () => { rows.clear(); model.waitingRows.forEach((row) => rows.append({ modelData: row })); };
    sessions = many(30);
    fill();
    view.waitingRows = rows;
    model.toggleByKey();
    const list = item("waiting");
    tryVerify(() => list.count === 30);
    keyClick(Qt.Key_End);
    tryVerify(() => list.atYEnd);
    keyClick(Qt.Key_Home);
    tryVerify(() => list.atYBeginning);
    list.contentY += 700;
    wait(50);
    const seen = list.indexAt(10, list.contentY + 100), y = list.itemAtIndex(seen).mapToItem(view, 0, 0).y;
    sessions = [many(31)[0]].concat(sessions);
    rows.insert(0, { modelData: model.waitingRows[0] });
    wait(50);
    compare(list.itemAtIndex(seen + 1).mapToItem(view, 0, 0).y, y);
    view.waitingRows = Qt.binding(() => model.waitingRows);
  }

  ListModel { id: rows; dynamicRoles: true }

  function test_saysWhenItCannotRead() {
    sessions = [];
    model.toggleByClick("waiting");
    verify(item("empty").visible);
    compare(item("empty").text, "Nobody is waiting for you");
    status = "failed";
    verify(!item("empty").visible);
    compare(model.waitingRows.map((row) => [row.section, row.kind].join()), ["Sessions,note"]);
    verify(/cannot be read/.test(model.waitingRows[0].data.label));
    keyClick(Qt.Key_Return);
    compare([did, chosen], [[], []], "it only says so");
    status = "ok";
    const own = view.notifications;
    view.notifications = { enabled: false };
    verify(/swaync/.test(item("empty").text), "not that nobody waits");
    view.notifications = own;
  }

  function test_mouseOnly() {
    model.toggleByClick("waiting");
    mouseClick(item("pin"));
    verify(model.pinned);
    mouseClick(item("row-w"), 60, item("row-w").height - 8);
    compare(chosen, ["w"]);
    verify(model.opened, "a pinned sidebar stays");
    mouseClick(item("close"));
    verify(!model.opened);
  }

  function test_noticeClicks() {
    notice.visible = true;
    verify(notice.implicitWidth <= 380);
    mouseClick(notice, 30, 10);
    compare(jumps.count, 1);
    mouseClick(findChild(notice, "dismiss"));
    compare(dismissals.count, 1);
    compare(jumps.count, 1);
    notice.visible = false;
  }

  function test_keysThatCanBeClicked() {
    notices = [message(1, "A", 1)];
    model.toggleByClick("waiting");
    waitForRendering(view);
    mouseClick(findChild(item("row-n:1"), "clear"));
    mouseClick(item("quiet"));
    compare(did, ["clear", "quiet"]);
    verify(!findChild(view, "hint"), "keys for a selected row only while the keyboard is here");
    model.toggleByKey();
    tryVerify(() => findChild(view, "hint") !== null);
    mouseClick(item("other"));
    compare(model.tab, "system");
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

  function test_oneListOfEveryoneWhoWaits() {
    const old = [1, 2, 3].map((i) => session("old" + i, "done", i));
    const from = { sessions: Sessions.order(old.concat([session("w", "working", 1), session("new", "done", 9, { unread: true }), session("n", "needs", 5)])),
      status: "ok", notices: [0, 1, 2, 3, 4].map((i) => message(i, "App " + i, 1)), unfolded: [] };
    const ids = (parts) => Waiting.rows(Object.assign({}, from, { unfolded: parts || [] })).map((row) => row.id);
    compare(ids(), ["n", "n:0", "n:1", "n:2", "more:notices", "new", "w", "more:sessions"]);
    compare(Waiting.rows(from).map((row) => row.section), ["Needs you", "Notifications", "", "", "", "Sessions", "", ""]);
    compare(Waiting.rows(from).filter((row) => row.kind === "more").map((row) => row.data.label), ["2 more", "3 finished"]);
    compare(ids(["notices"]), ["n", "n:0", "n:1", "n:2", "more:notices", "n:3", "n:4", "new", "w", "more:sessions"]);
    compare(ids(["sessions"]).slice(-4), ["more:sessions", "old3", "old2", "old1"]);
    // An app counts once, however many of its notifications are shown.
    from.notices = [message(7, "Chat", 3), message(8, "Chat", 1), message(9, "Chat", 1)].concat(from.notices.slice(0, 2));
    compare(ids().slice(0, 7), ["n", "app:Chat", "n:8", "n:9", "n:0", "n:1", "new"]);
    from.sessions = [];
    from.notices = null;
    compare(ids(), [], "swaync has the notifications");
  }

  function test_waitingByKeyboard() {
    sessions = Sessions.order([session("n", "needs", 1), session("w", "working", 1), session("old1", "done", 9), session("old2", "done", 5)]);
    notices = [message(0, "App 0", 1), message(1, "App 1", 1), message(7, "Chat", 3), message(3, "App 3", 1)];
    model.toggleByKey();
    compare([model.tab, model.selectedId], ["waiting", "n"]);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_L);
    keyClick(Qt.Key_C, Qt.ShiftModifier);
    compare(did, [], "nothing of the kind for a session");
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_1);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_D, Qt.ShiftModifier);
    compare(did, ["button n:0 0", "close n:0", "activate n:0", "quiet"]);
    did = [];
    model.select("app:Chat");
    keyClick(Qt.Key_Return);
    compare([did.join(), model.opened], ["activate app:Chat", true], "it opens where it is");
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_Return);
    compare(model.selectedId, "n:3", "at the first one that was not shown");
    keyClick(Qt.Key_G, Qt.ShiftModifier);
    keyClick(Qt.Key_L);
    compare([model.selectedId, model.itemIds.slice(-2).join()], ["old1", "old1,old2"]);
    keyClick(Qt.Key_K);
    keyClick(Qt.Key_Return);
    compare([model.selectedId, model.itemIds.length], ["more:sessions", 8], "and closes them again");
    keyClick(Qt.Key_G);
    keyClick(Qt.Key_Return);
    compare([chosen.join(), model.opened, model.unfolded.length], ["n", false, 0], "small again next time");
  }

  function test_waitingByMouse() {
    sessions = [session("n", "needs", 1), session("old", "done", 1)];
    notices = [message(0, "App 0", 1)];
    model.toggleByClick("waiting");
    verify(!model.focused);
    const row = (id) => { let found; tryVerify(() => (found = findChild(view, "row-" + id)) !== null); return found; };
    const last = (id, button) => mouseClick(row(id), 60, row(id).height - 6, button || Qt.LeftButton);
    last("n:0", Qt.RightButton);
    compare(did, ["close n:0"]);
    const body = findChild(row("n:0"), "body");
    compare(body.lineCount, 2, "only the start");
    mouseMove(row("n:0"), 60, row("n:0").height - 8);
    tryCompare(findChild(row("n:0"), "more"), "visible", true);
    waitForRendering(view);
    mouseClick(findChild(row("n:0"), "more"));
    verify(body.lineCount > 2);
    last("more:sessions");
    waitForRendering(view);
    tryVerify(() => { const at = row("old").mapToItem(item("waiting"), 0, 0).y; return at > 0 && at + row("old").height <= item("waiting").height + 1; }, 1000, "what was opened is seen");
    last("old");
    compare(chosen, ["old"]);
  }

  function test_longTextCanBeRead() {
    sessions = [];
    notices = [message(0, "App 0", 1, { body: "a long story ".repeat(400) }), message(1, "App 1", 1, { body: "short" })];
    model.toggleByKey();
    const list = item("waiting"), card = item("row-n:0"), y = () => card.mapToItem(list, 0, 0).y;
    tryVerify(() => model.expandable.includes("n:0"));
    keyClick(Qt.Key_Space);
    tryVerify(() => card.height > list.height);
    tryVerify(() => Math.abs(y()) < 1, 1000, "its start is in view");
    for (let i = 0; i < 100 && model.selectedId === "n:0"; i++) keyClick(Qt.Key_Down);
    compare(model.selectedId, "n:1", "the next one after the end of the text");
    keyClick(Qt.Key_Space);
    compare(model.expanded, ["n:0"], "a short one has nothing to show");
    model.select("n:0");
    keyClick(Qt.Key_Space);
    tryVerify(() => card.height < 200);
    model.close();
    compare(model.expanded, []);
  }

  function test_knowsWhatWasSeen() {
    sessions = [1, 2, 3, 4].map((i) => session("s" + i, "needs", i, { detail: "a long question ".repeat(20) }));
    notices = [0, 1, 2].map((i) => message(i, "App " + i, 1));
    model.toggleByKey();
    const list = item("waiting");
    tryVerify(() => list.count === 7);
    verify(list.contentHeight > list.height);
    tryVerify(() => model.noticesInView.length < 3);
    verify(!model.noticesInView.includes("n:2"), "below the edge");
    model.select("n:2");
    tryVerify(() => model.noticesInView.includes("n:2"));
    model.tab = "system";
    tryVerify(() => model.noticesInView.length === 0);
  }

  function openSystem() {
    model.toggleByKey();
    keyClick(Qt.Key_Tab);
    compare(model.tab, "system");
    tryVerify(() => findChild(view, "row-cpu") !== null);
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
    compare([model.tab, model.selectedIndex], ["waiting", 0]);
    keyClick(Qt.Key_Backtab);
    compare(model.tab, "system");
  }

  function test_shortcutOfAnotherTabSwitches() {
    openSystem();
    model.toggleByKey();
    verify(model.opened && model.tab === "waiting");
    model.toggleByKey();
    verify(!model.opened);
    model.toggleByClick("system");
    model.toggleByClick("waiting");
    verify(model.opened && model.tab === "waiting");
  }

  function test_systemByKey() {
    model.letters = { v: "volume", b: "cpu", w: "gone" };
    model.toggleByKey("system");
    compare([model.opened, model.focused, model.tab, model.selectedId], [true, true, "system", "volume"]);
    keyClick(Qt.Key_B, Qt.AltModifier); // the thumbs may still be there
    compare(model.selectedId, "cpu");
    keyClick(Qt.Key_W);
    compare(model.selectedId, "cpu", "a row that is not there");
    model.toggleByKey();
    compare([model.opened, model.tab], [true, "waiting"]);
    model.toggleByKey("system");
    model.toggleByKey("system");
    verify(!model.opened, "the same key closes it");
    model.letters = {};
  }

  function test_systemByMouse() {
    model.toggleByClick("waiting");
    mouseClick(item("other"));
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
    visible: false
    width: 60
    height: 30
    text: "1"
    tip: "name"
    scrollable: true
    onClicked: (which) => test.did.push("click " + which)
    onScrolled: (direction) => test.did.push("scroll " + direction)
  }

  function test_barButton() {
    button.visible = true;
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
    button.visible = button.alert = false;
  }
}
