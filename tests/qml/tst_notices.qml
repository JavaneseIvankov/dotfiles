import QtQuick
import QtTest
import qs.components
import qs.modules.notifications
import qs.modules.sidebar
import "../../quickshell/utils/Notices.js" as N
import "../../quickshell/utils/Waiting.js" as Waiting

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

  SidebarModel {
    id: model
    waitingRows: Waiting.rows({ sessions: [], status: "ok", notices: N.rows(test.items, test.opened), unfolded: unfolded })
    onActivated: (id) => test.did.push("activate " + id)
    onDismissed: (id) => test.did.push("dismiss " + id)
    onPressed: (id, index) => test.did.push("press " + id + " " + index)
    onCleared: test.did.push("clear")
    onQuietToggled: test.did.push("quiet")
    follow: (id) => N.follow(test.items, id)
  }

  SidebarKeys { id: keys; model: model }

  WaitingList {
    id: view
    anchors.fill: parent
    model: model
    entries: model.waitingRows
    now: 4000
  }

  property var original: []
  Component.onCompleted: original = items.slice()

  function init() {
    items = original;
    opened = [];
    model.close();
    model.toggleByKey();
    did = [];
    keys.forceActiveFocus();
  }

  function test_timesAreSwayncs() {
    compare([N.popupTime(0, -1), N.popupTime(1, -1), N.popupTime(1, 0), N.popupTime(1, 1500), N.popupTime(2, 1500)], [5000, 10000, 10000, 1500, 0]);
  }

  function test_whatPopsUp() {
    verify(N.popsUp(1, false));
    verify(!N.popsUp(1, true), "do not disturb");
    verify(N.popsUp(2, true), "critical goes through");
    verify(N.popsUp(1, true, 1), "so does what asks for it");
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
    const same = Array.from({ length: 30 }, (_, i) => ({ key: "n:" + (i * 7 % 30), app: "App " + i, time: 1, urgency: 1 }));
    compare(N.rows(same, []).map((r) => r.id), Array.from({ length: 30 }, (_, i) => "n:" + (29 - i)), "at the same time");
    compare(N.ago(0, 59999), "now");
    compare(N.ago(0, 3600000 * 25), "1d");
  }

  // "x" was for the first one, and the second came while it was pressed.
  function test_whatCameJustNowStays() {
    const at = 10000, one = (key, app, came) => ({ key: key, app: app, came: came });
    const closed = (all, id) => N.closing(all, id, at).map((item) => item.key).join();
    compare(closed([one("n:1", "Chat", 1000), one("n:2", "Chat", 9900), one("n:3", "Mail", 1000)], "app:Chat"), "n:1");
    compare(closed([one("n:1", "Chat", 1000), one("n:2", "Chat", 9000)], "app:Chat"), "n:1,n:2", "a second later it was seen");
    compare(closed([one("n:1", "Chat", 9900), one("n:2", "Chat", 1000)], "n:1"), "n:1", "one by itself is what you see");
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
    compare(model.selectedId, "n:3");
    keyClick(Qt.Key_End);
    compare(model.selectedIndex, 1);
  }

  function test_mouse() {
    waitForRendering(view);
    var mail = findChild(view, "row-n:3");
    verify(mail);
    mouseClick(findChild(mail, "button-1"));
    mouseClick(mail, 100, 12);
    mouseClick(mail, 100, 12, Qt.MiddleButton);
    mouseMove(mail, 101, 13);
    tryCompare(findChild(mail, "close"), "visible", true);
    mouseClick(findChild(mail, "close"));
    compare(did, ["press n:3 1", "activate n:3", "dismiss n:3", "dismiss n:3"]);
  }

  function test_longTextCanBeRead() {
    items = [Object.assign({}, items[2], { body: "a long story ".repeat(60) })];
    waitForRendering(view);
    const card = findChild(view, "row-n:3"), body = findChild(card, "body");
    compare(body.lineCount, 2);
    keyClick(Qt.Key_Space);
    verify(body.lineCount > 5);
    keyClick(Qt.Key_Space);
    compare(body.lineCount, 2);
    // As a popup it says so below its text.
    const popup = createTemporaryObject(cardComponent, test, { row: { item: items[0], app: "", count: 1 } });
    compare(findChild(popup, "body").lineCount, 5);
    verify(findChild(popup, "expand").visible);
  }

  Component { id: cardComponent; NotificationCard { width: test.width; now: 4000; popup: true } }

  function test_whatTheKeysDo() {
    compare(N.hint({ item: items[0], count: 1 }), [["x", "close"]]);
    compare(N.hint({ item: Object.assign({ opens: true }, items[0]), count: 1 }), [["enter", "open"], ["x", "close"]]);
  }

  function test_expandedTextIsBroughtIntoView() {
    items = Array.from({ length: 9 }, (_, i) => Object.assign({}, items[2], { key: "n:" + i, app: "App " + i, time: i, body: "a long story ".repeat(60) }));
    model.unfolded = ["notices"];
    waitForRendering(view);
    keyClick(Qt.Key_End);
    waitForRendering(view);
    keyClick(Qt.Key_Space);
    const card = findChild(view, "row-n:0");
    tryVerify(() => card.height > 200);
    tryVerify(() => card.mapToItem(view, 0, card.height).y <= view.height + 1);
    model.expanded = [];
  }

  function test_shortTextHasNothingToExpand() {
    keyClick(Qt.Key_Space);
    compare(model.expanded, []);
  }

  function test_selectionGoesIntoTheGroup() {
    const [old, second, mail] = items;
    items = [Object.assign({}, mail, { time: 5000 }), old];
    model.selectedId = "n:1";
    items = [Object.assign({}, mail, { time: 5000 }), old, Object.assign({}, second, { time: 6000 })];
    compare(model.selectedId, "app:Chat", "not on to another app's");
    items = [Object.assign({}, mail, { time: 7000 }), old];
    compare(model.selectedId, "n:1", "and out again");
    items = [mail];
    compare(model.selectedId, "n:3");
  }

  function test_foldingLeavesTheListWhereItIs() {
    items = Array.from({ length: 30 }, (_, i) => Object.assign({}, items[2], { key: "n:" + i, app: "App " + i, time: 100 - i }));
    model.unfolded = ["notices"];
    view.entries = model.waitingRows; // the rows themselves come later, and would start the list anew here
    model.select("n:0");
    const list = findChild(view, "waiting");
    tryCompare(list, "count", 31);
    wait(50);
    list.contentY = 700;
    items = [Object.assign({}, items[0], { key: "n:new", time: 200 })].concat(items);
    compare(model.selectedId, "app:App 0");
    wait(50);
    verify(list.contentY > 600, `it went to ${list.contentY}`);
    keyClick(Qt.Key_Down);
    tryVerify(() => list.contentY < 300, 1000, "the keys do bring it back");
    view.entries = Qt.binding(() => model.waitingRows);
  }

  function test_critical() {
    items = [Object.assign({}, items[2], { urgency: 2 })];
    waitForRendering(view);
    const card = findChild(view, "row-n:3");
    compare(findChild(card, "app").text, "critical  Mail  now");
    verify(findChild(card, "critical").visible && findChild(card, "selection").visible && findChild(card, "critical").tone !== Tokens.attention, "both can be seen");
  }

  function test_openedGroupShowsAll() {
    opened = ["Chat"];
    waitForRendering(view);
    verify(findChild(view, "row-n:1") && findChild(view, "row-n:2"));
  }
}
