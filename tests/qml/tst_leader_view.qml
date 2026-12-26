import QtQuick
import QtTest
import qs.modules.leader

// Clicks and types in the real menu view, offscreen.
TestCase {
  id: test
  name: "LeaderView"
  width: 1200
  height: 700
  visible: true
  when: windowShown

  property var hits: []

  LeaderModel { id: model }

  LeaderView {
    id: view
    anchors.fill: parent
    model: model
    onKeyChosen: (key) => test.press(key)
  }

  LeaderKeys {
    id: keys
    onKeyChosen: (key) => test.press(key)
  }

  function press(key) {
    var hit = model.handleKey(key);
    if (hit) test.hits.push(hit.command);
  }

  function leaf(key, label, command) {
    return { kind: "action", key: key, label: label, command: command, action: { kind: "launch" } };
  }

  function init() {
    hits = [];
    model.setModel({ root: { kind: "submenu", key: null, label: "Leader", children: [
      { kind: "submenu", key: "f", label: "Files (Cari)", children: [leaf("m", "Yazi", "yazi"), leaf("M", "File Manager GUI (Thunar)", "thunar")] },
      leaf("n", "Notification Center", "notify"),
      leaf("x", "A label that is far too long to fit in half of the panel (with a note)", "long")
    ] } });
    model.open();
    keys.forceActiveFocus();
  }

  function item(name) {
    var found = findChild(view, name);
    verify(found, "missing " + name);
    // New rows sit on top of each other until the grid has placed them.
    if (isPolishScheduled(found.parent)) waitForPolish(found.parent);
    return found;
  }

  function test_everythingWorksWithOnlyTheMouse() {
    mouseClick(item("row-f"));
    compare(model.path, ["f"]);
    compare(item("before").text + item("title").text, "Leader › Files");
    mouseClick(item("back"));
    compare(model.path, []);
    mouseClick(item("row-f"));
    mouseClick(item("row-M"));
    compare(hits, ["thunar"]);
    verify(!model.opened);
    model.open();
    mouseClick(item("close"));
    verify(!model.opened);
  }

  function test_clickOutsideClosesButInsideDoesNot() {
    var panel = item("panel");
    mouseClick(panel, panel.width / 2, panel.height - 2);
    verify(model.opened);
    mouseClick(view, 5, view.height - 5);
    verify(!model.opened);
    compare(hits, []);
  }

  function test_keysWithAndWithoutModifiers_data() {
    return [
      { tag: "plain", mod: Qt.NoModifier },
      { tag: "Super still held", mod: Qt.MetaModifier }
    ];
  }

  function test_keysWithAndWithoutModifiers(data) {
    keyClick(Qt.Key_F, data.mod);
    compare(model.path, ["f"]);
    keyClick(Qt.Key_M, data.mod);
    compare(hits, ["yazi"]);
    model.open();
    keyClick(Qt.Key_F, data.mod);
    keyClick(Qt.Key_M, data.mod | Qt.ShiftModifier);
    compare(hits, ["yazi", "thunar"]);
  }

  function test_backspaceAndEscape() {
    keyClick(Qt.Key_F);
    keyClick(Qt.Key_Backspace, Qt.ControlModifier);
    compare(model.path, ["f"], "kanata's Ctrl+Backspace is not Back");
    keyClick(Qt.Key_Backspace);
    compare(model.path, []);
    keyClick(Qt.Key_F);
    keyClick(Qt.Key_Escape);
    verify(!model.opened);
  }

  function test_aWrongLetterIsSaid() {
    keyClick(Qt.Key_F);
    keyClick(Qt.Key_Q);
    keyClick(Qt.Key_M);
    compare([hits.length, item("title").text], [0, "no “q” here"]);
    mouseClick(item("back"));
    compare([model.path.join(), item("title").text], ["f", "Files"], "on where it was");
    keyClick(Qt.Key_Q);
    mouseClick(item("row-m"));
    compare(hits, ["yazi"], "a click means what it is on");
  }

  function test_longLabelsStayInsideTheirRow() {
    var row = item("row-x");
    for (var i = 0; i < row.children.length; i++) {
      var child = row.children[i];
      verify(child.x >= 0 && child.x + child.width <= row.width + 1, "child " + i + " overflows");
    }
  }
}
