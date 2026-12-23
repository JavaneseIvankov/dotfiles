import QtQuick
import QtTest
import qs.components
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
    follow: (id) => N.follow(test.items, id)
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
    const same = Array.from({ length: 30 }, (_, i) => ({ key: "n:" + (i * 7 % 30), app: "App " + i, time: 1, urgency: 1 }));
    compare(N.rows(same, []).map((r) => r.id), Array.from({ length: 30 }, (_, i) => "n:" + (29 - i)), "at the same time");
    compare(N.ago(0, 59999), "now");
    compare(N.ago(0, 3600000 * 25), "1d");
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
    compare(did, ["press n:3 1", "activate n:3", "dismiss n:3", "dismiss n:3"]);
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

  function test_textLongerThanTheList() {
    items = [Object.assign({}, items[2], { body: "a long story ".repeat(400) }), items[0]];
    waitForRendering(view);
    model.selectedId = "n:3";
    keyClick(Qt.Key_Space);
    const card = findChild(view, "n:3");
    tryVerify(() => card.height > view.height);
    const y = () => card.mapToItem(view, 0, 0).y;
    tryVerify(() => y() >= 0 && y() < 40, 1000, "its start is in view");
    for (let i = 0; i < 100 && model.selectedId === "n:3"; i++) keyClick(Qt.Key_Down);
    compare(model.selectedId, "n:1", "the next one after the end of the text");
    compare(N.hint({ item: items[0], count: 1 }), [["x", "close"]]);
    compare(N.hint({ item: Object.assign({ opens: true }, items[0]), count: 1 }), [["enter", "open"], ["x", "close"]]);
    model.expanded = [];
  }

  function test_expandedTextIsBroughtIntoView() {
    items = Array.from({ length: 9 }, (_, i) => Object.assign({}, items[2], { key: "n:" + i, app: "App " + i, time: i, body: "a long story ".repeat(60) }));
    waitForRendering(view);
    keyClick(Qt.Key_End);
    waitForRendering(view);
    keyClick(Qt.Key_Space);
    const card = findChild(view, "n:0");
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
    view.entries = controls.rows; // the rows themselves come later, and would start the list anew here
    model.select("n:0");
    const list = findChild(view, "notices");
    tryCompare(list, "count", 30);
    wait(50);
    verify(model.topInView && model.restInView);
    list.contentY = 700;
    verify(!model.topInView && !model.restInView, "a new one then has to pop up");
    items = [Object.assign({}, items[0], { key: "n:new", time: 200 })].concat(items);
    compare(model.selectedId, "app:App 0");
    wait(50);
    verify(list.contentY > 600, `it went to ${list.contentY}`);
    keyClick(Qt.Key_Down);
    tryVerify(() => list.contentY < 300, 1000, "the keys do bring it back");
    view.entries = Qt.binding(() => view.controls.rows);
  }

  function test_whereNewOnesAppear() {
    const critical = Array.from({ length: 12 }, (_, i) => Object.assign({}, items[2], { key: "c:" + i, app: "Bad " + i, urgency: 2 }));
    items = critical.slice(0, 2).concat(items);
    tryVerify(() => model.topInView && model.restInView);
    items = critical.concat(items.slice(2));
    tryVerify(() => model.topInView && !model.restInView, 1000, "an ordinary one lands below the screen");
    model.unreadAsked();
    tryVerify(() => model.restInView && !model.topInView);
    model.unreadAsked();
    tryVerify(() => model.topInView);
    items = [];
    tryVerify(() => model.topInView && model.restInView);
  }

  // All rows equally high: nothing about the list changes after it was made.
  function test_openingWithACriticalOne_data() {
    return [{ tag: "1+3", loud: 1, others: 3, all: true }, { tag: "4+1", loud: 4, others: 1, all: true }, { tag: "2+20", loud: 2, others: 20, all: true }, { tag: "20+2", loud: 20, others: 2, all: false }];
  }

  function test_openingWithACriticalOne(data) {
    items = Array.from({ length: data.loud + data.others }, (_, i) => Object.assign({}, items[0], { key: "e:" + i, app: "App " + i, body: "x", urgency: i < data.loud ? 2 : 1 }));
    const model = createTemporaryObject(modelComponent, test);
    createTemporaryObject(loaderComponent, test, { model: model });
    model.toggleByClick("notif");
    wait(200);
    const inView = model.restInView;
    model.close(); // before it is destroyed with the test
    wait(0);
    compare(inView, data.all);
  }

  // The first ordinary row at the very top keeps its place, so a new one goes above it.
  function test_newOnesAboveTheEdge() {
    items = Array.from({ length: 22 }, (_, i) => Object.assign({}, items[0], { key: "e:" + i, app: "App " + i, urgency: i < 1 ? 2 : 1 }));
    const list = findChild(view, "notices");
    tryVerify(() => model.restInView);
    list.contentY = list.itemAtIndex(1).y;
    tryVerify(() => !model.restInView);
    model.unreadAsked();
    tryVerify(() => model.topInView && model.restInView);
  }

  Component { id: modelComponent; SidebarModel { notifIds: test.controls.rows.map((row) => row.id) } }

  Component {
    id: loaderComponent
    Loader {
      id: loader
      property var model
      anchors.fill: parent
      active: model.opened
      sourceComponent: SidebarView {
        model: loader.model
        notifications: test.controls
        notificationRows: ListModel {
          property var values: test.controls.rows
          onValuesChanged: append(values.map((row) => ({ modelData: row }))) // in one go, as Quickshell does
        }
      }
    }
  }

  function test_critical() {
    items = [Object.assign({}, items[2], { urgency: 2 })];
    waitForRendering(view);
    const card = findChild(view, "n:3");
    compare(findChild(card, "app").text, "critical  Mail  now");
    verify(findChild(card, "critical").visible && findChild(card, "selection").visible && findChild(card, "critical").tone !== Tokens.attention, "both can be seen");
  }

  function test_swayncIsInCharge() {
    view.controls = { rows: [], doNotDisturb: false, enabled: false };
    verify(/swaync/.test(findChild(view, "empty").text));
    view.controls = Qt.binding(() => test.controls);
  }

  function test_openedGroupShowsAll() {
    opened = ["Chat"];
    waitForRendering(view);
    verify(findChild(view, "n:1") && findChild(view, "n:2"));
  }
}
