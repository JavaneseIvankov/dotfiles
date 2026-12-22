import QtQuick
import QtTest
import "../../quickshell/modules/sidebar"
import "../../quickshell/utils/Sessions.js" as Sessions

TestCase {
  id: test
  name: "Sidebar"
  width: 380
  height: 600
  visible: true
  when: windowShown

  property var chosen: []

  SidebarModel {
    id: model
    onChosen: (id) => test.chosen.push(id)
  }

  SidebarView {
    id: view
    anchors.fill: parent
    model: model
    now: 600000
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
    model.close();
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
    compare(Sessions.counts(model.sessions), { needs: 2, working: 1, finished: 0 });
    compare(Sessions.counts([session("a", "done", 1, { unread: true })]).finished, 1);
    compare(Sessions.parse("{half"), null);
    compare(Sessions.parse('[{"id":"x","state":"new-state"}, null]'), []);
    compare([Sessions.age(0, 5), Sessions.age(600000, 600000), Sessions.age(60000, 600000), Sessions.age(1, 7200001), Sessions.age(1, 172800001)],
      ["now", "now", "9m", "2h", "2d"]);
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
    model.toggleByClick();
    verify(model.opened && !model.focused);
    model.toggleByKey();
    verify(model.opened && model.focused, "the shortcut then moves the keyboard there");
    model.toggleByKey();
    verify(!model.opened);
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

  function test_selectionFollowsTheSession() {
    model.toggleByKey();
    model.move(1);
    compare(model.selectedId, "n2");
    model.sessions = [session("new", "needs", 1), session("n1", "needs", 2), session("n2", "needs", 3)];
    compare(model.selectedIndex, 2);
    model.sessions = [];
    compare(model.selectedIndex, -1);
    keyClick(Qt.Key_Return);
    compare(chosen, []);
  }

  function test_mouseOnly() {
    model.toggleByClick();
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
}
