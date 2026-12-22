import QtQuick
import QtTest
import qs.modules.notifications
import qs.modules.sidebar
import "../../quickshell/utils/Notices.js" as N

TestCase {
  id: test
  name: "Notices"
  width: 380
  height: 600
  visible: true
  when: windowShown

  property var did: []
  property var items: [
    { key: "n:1", app: "Chat", summary: "Old", body: "", time: 1000, urgency: 1, code: "", buttons: [], icon: "", picture: "", progress: -1 },
    { key: "n:2", app: "Chat", summary: "New", body: "<b>hi</b>", time: 3000, urgency: 1, code: "", buttons: [], icon: "", picture: "", progress: -1 },
    { key: "n:3", app: "Mail", summary: "Code", body: "is 123456", time: 2000, urgency: 1, code: "123456", buttons: [{ text: "Archive" }], icon: "", picture: "", progress: -1 }]
  property var opened: []
  property var controls: ({ rows: N.rows(items, opened), doNotDisturb: false })

  SidebarModel {
    id: model
    notifIds: view.controls.rows.map((row) => row.id)
    onActivated: (id) => test.did.push("activate " + id)
    onDismissed: (id) => test.did.push("dismiss " + id)
    onPressed: (id, index) => test.did.push("press " + id + " " + index)
    onCleared: test.did.push("clear")
    onQuietToggled: test.did.push("quiet")
  }

  SidebarKeys { id: keys; model: model }

  NotificationList {
    id: view
    anchors.fill: parent
    model: model
    controls: test.controls
    entries: controls.rows
    now: 4000
  }

  property var original: []
  Component.onCompleted: original = items.slice()

  function init() {
    items = original;
    opened = [];
    model.close();
    model.toggleByKey("notif");
    did = [];
    keys.forceActiveFocus();
  }

  function test_timesAreSwayncs() {
    compare([N.popupTime(0, -1), N.popupTime(1, -1), N.popupTime(1, 0), N.popupTime(1, 1500), N.popupTime(2, 1500)], [5000, 10000, 10000, 1500, 0]);
  }

  function test_whatPopsUp() {
    verify(N.popsUp(1, false, false));
    verify(!N.popsUp(1, true, false), "do not disturb");
    verify(N.popsUp(2, true, false), "critical goes through");
    verify(N.popsUp(1, true, false, 1), "so does what asks for it");
    verify(!N.popsUp(2, false, true), "the list is open");
  }

  function test_bodyIsHarmless() {
    compare(N.bodyMarkup("a <b>bold</b> & <a href=\"http://x\">link</a>\nnext"), "a <b>bold</b> &amp; link<br>next");
    compare(N.bodyMarkup("1 < 2 > 0 &lt;b&gt; &amp;"), "1 &lt; 2 &gt; 0 &lt;b&gt; &amp;");
    compare(N.bodyMarkup("<img src=\"http://x/y.png\"/><B>x</B><script>y</script>"), "<b>x</b>y");
    compare(N.bodyMarkup(undefined), "");
    compare(N.bodyPicture("<img src=\"http://x/y.png\"/>", "/h"), "");
    compare(N.bodyPicture("<img alt='' src='~/y.png'/>", "/h"), "file:///h/y.png");
    compare(N.bodyPicture("<img src=\"file:///tmp/y.png\">", "/h"), "file:///tmp/y.png");
    compare(N.bodyPicture("<img src='/tmp/C# y.png'/>", "/h"), "file:///tmp/C%23%20y.png");
  }

  function test_tooMany() {
    const old = [{ time: 1, urgency: 2 }, { time: 3, urgency: 1 }, { time: 2, urgency: 1 }];
    compare(N.surplus(old, 3), []);
    compare(N.surplus(old, 1).map((item) => item.time), [2, 3], "critical ones go last");
  }

  function test_code() {
    compare([N.code("Your code is 123456."), N.code("G-123456 is it"), N.code("123-456"), N.code("code 123 456, bye"), N.code("in 2 days"), N.code("tel 0812345678901")],
      ["123456", "", "123456", "123 456", "", ""]);
  }

  function test_groups() {
    compare(N.rows(items, []).map((r) => r.id + r.count), ["app:Chat2", "n:31"]);
    compare(N.rows(items, ["Chat"]).map((r) => r.id), ["app:Chat", "n:2", "n:1", "n:3"]);
    var urgent = items.concat([{ key: "n:4", app: "Disk", time: 1, urgency: 2 }]);
    compare(N.rows(urgent, [])[0].id, "n:4", "critical first");
    compare(N.ago(0, 59999), "now");
    compare(N.ago(0, 3600000 * 25), "1d ago");
  }

  function test_keyboard() {
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_1);
    keyClick(Qt.Key_2);
    keyClick(Qt.Key_Delete);
    keyClick(Qt.Key_C, Qt.ShiftModifier);
    keyClick(Qt.Key_D, Qt.ShiftModifier);
    compare(did, ["activate app:Chat", "press n:3 0", "press n:3 1", "dismiss n:3", "clear", "quiet"]);
    compare(model.selectedId, "app:Chat", "the selection moves on");
    keyClick(Qt.Key_End);
    compare(model.selectedIndex, 1);
  }

  function test_mouse() {
    waitForRendering(view);
    var mail = findChild(view, "n:3");
    verify(mail);
    mouseClick(findChild(mail, "button-1"));
    mouseClick(mail, 100, 12);
    mouseClick(mail, 100, 12, Qt.MiddleButton);
    mouseMove(mail, 101, 13);
    tryCompare(findChild(mail, "close"), "visible", true);
    mouseClick(findChild(mail, "close"));
    mouseClick(findChild(view, "clear"));
    mouseClick(findChild(view, "quiet"));
    compare(did, ["press n:3 1", "activate n:3", "dismiss n:3", "dismiss n:3", "clear", "quiet"]);
  }

  function test_longTextCanBeRead() {
    items = [Object.assign({}, items[2], { body: "a long story ".repeat(60) })];
    waitForRendering(view);
    const card = findChild(view, "n:3"), body = findChild(card, "body");
    compare(body.lineCount, 5);
    keyClick(Qt.Key_Space);
    verify(body.lineCount > 5);
    mouseClick(findChild(card, "expand"));
    compare(body.lineCount, 5);
  }

  function test_critical() {
    items = [Object.assign({}, items[2], { urgency: 2 })];
    waitForRendering(view);
    const card = findChild(view, "n:3");
    compare(findChild(card, "app").text, "critical · Mail");
    verify(Qt.colorEqual(findChild(card, "mark").color, "#D14D41"), "also while it is selected");
  }

  function test_swayncIsInCharge() {
    view.controls = { rows: [], doNotDisturb: false, enabled: false };
    verify(/swaync/.test(findChild(view, "empty").text));
    verify(!findChild(view, "quiet").visible);
    view.controls = Qt.binding(() => test.controls);
  }

  function test_openedGroupShowsAll() {
    opened = ["Chat"];
    waitForRendering(view);
    verify(findChild(view, "n:1") && findChild(view, "n:2"));
  }
}
