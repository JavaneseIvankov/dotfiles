import QtQuick
import QtTest
import qs.modules
import "../../quickshell/utils/PanelKeys.js" as PanelKeys

TestCase {
  id: test
  name: "PanelKeys"

  property var did: []

  PanelKeys {
    id: keys
    onClosed: test.did.push("close")
    onPressed: (key) => test.did.push(key)
    onMoved: (step) => test.did.push(step)
    onTurned: (inside) => test.did.push(inside ? "in" : "out")
    onOpens: (what) => test.did.push(what)
  }

  function init() {
    did = [];
    keys.begin();
  }

  // Not with keyClick: with Super that also presses Super itself.
  function test_theThumbIsStillOnIt() {
    const M = Qt.MetaModifier;
    for (const key of [Qt.Key_Q, Qt.Key_J, Qt.Key_T]) verify(!keys.press(key, M, false), "a letter to type");
    keys.release(Qt.Key_T);
    verify(!keys.press(Qt.Key_Q, M, false), "only when Super lets go");
    keys.release(Qt.Key_Meta);
    verify(!keys.press(Qt.Key_Q, Qt.NoModifier, false));
    compare(did, []);
    verify(keys.press(Qt.Key_Q, M, false));
    compare(did, ["close"]);

    keys.begin();
    verify(!keys.press(Qt.Key_Q, M, false), "the next panel begins again");
    keys.press(Qt.Key_Meta, M, false);
    verify(keys.press(Qt.Key_Q, M, false), "it was not held when it opened");
    compare(did, ["close", "close"]);
  }

  // Where Super counts at once, a late thumb does one thing and not a word of them.
  function test_oneThingWhileItIsStillHeld() {
    const M = Qt.MetaModifier, word = (letters) => letters.forEach((key) => verify(keys.press(key, M, false), "it is not typed either"));
    keys.taken = ["super+f", "super+x", "super+z"];
    keys.begin(true);
    word([Qt.Key_J, Qt.Key_F, Qt.Key_I, Qt.Key_X, Qt.Key_T, Qt.Key_Q, Qt.Key_Z]);
    compare(did, [1, "super+f"]);
    word([Qt.Key_J]);
    compare(did, [1, "super+f", 1], "moving does nothing to anything");
    keys.release(Qt.Key_Meta);
    verify(!keys.press(Qt.Key_X, Qt.NoModifier, false), "now it is typed");
    word([Qt.Key_X, Qt.Key_Z, Qt.Key_X]);
    compare(did.slice(3), ["super+x", "super+z", "super+x"], "pressed on purpose it is as often as you like");
    did = [];
    keys.begin(true);
    word([Qt.Key_F]);
    keys.asked = "super+f";
    word([Qt.Key_X, Qt.Key_F]);
    compare(did, ["super+f", "super+f"], "but the panel can ask for the same once more");
    keys.asked = "";
    did = [];
    keys.begin(true);
    word([Qt.Key_F]);
    keys.press(Qt.Key_Meta, M, false);
    word([Qt.Key_X, Qt.Key_Q]);
    compare(did, ["super+f", "super+x", "close"]);
    did = [];
    keys.begin(true);
    word([Qt.Key_J, Qt.Key_L, Qt.Key_X, Qt.Key_J, Qt.Key_H, Qt.Key_L]);
    compare(did, [1, "in", 1, "out", "in"], "going in and out as well, but a word that begins with l does nothing else");
    keys.taken = [];
  }

  function test_holdingAKey() {
    keys.release(Qt.Key_Meta);
    for (const key of [Qt.Key_Q, Qt.Key_T, Qt.Key_J, Qt.Key_K, Qt.Key_L, Qt.Key_H]) verify(keys.press(key, Qt.MetaModifier, true));
    compare(did, [1, -1]);
  }

  // specs/keymaps.md 5.2.1
  function test_whatCanBeDone() {
    const M = Qt.MetaModifier;
    keys.taken = ["super+e", "super+shift+x", "super+q", "ctrl+s"];
    verify(!keys.press(Qt.Key_E, M, false), "still a letter");
    keys.release(Qt.Key_Meta);
    for (const [key, modifiers] of [[Qt.Key_E, M], [Qt.Key_X, M | Qt.ShiftModifier], [Qt.Key_X, M], [Qt.Key_Q, M]]) verify(keys.press(key, modifiers, false));
    verify(keys.press(Qt.Key_E, M, true), "held, and only once");
    verify(!keys.press(Qt.Key_S, Qt.ControlModifier, false), "not about Super");
    keys.taken = [];
    keys.press(Qt.Key_E, M, false);
    compare(did, ["super+e", "super+shift+x", "close", "leader"], "without edit it opens the leader menu, and closing stays closing");
  }

  function does(key, modifiers, sidebar) {
    const meaning = PanelKeys.meaning(key, modifiers, sidebar);
    return meaning && [meaning.does, meaning.what].filter(Boolean).join(" ");
  }

  function test_meaning() {
    const M = Qt.MetaModifier, S = Qt.ShiftModifier, C = Qt.ControlModifier, A = Qt.AltModifier;
    compare(does(Qt.Key_Q, Qt.NoModifier, false), null);
    compare(does(Qt.Key_Q, C | A, false), null, "not about Super");
    for (const sidebar of [false, true]) {
      compare(does(Qt.Key_Q, M, sidebar), "close");
      compare(does(Qt.Key_Q, M | S, sidebar), "nothing", "only that key, nothing near it");
      compare(does(Qt.Key_J, M, sidebar), "next");
      compare(does(Qt.Key_Up, M, sidebar), "previous");
      compare(does(Qt.Key_T, M, sidebar), "open focus");
      compare(does(Qt.Key_T, M | S, sidebar), "open park");
      compare(does(Qt.Key_A, M | S, sidebar), "open system");
      compare(does(Qt.Key_A, M | C | A, sidebar), "open system", "both thumbs + a");
      compare(does(Qt.Key_R, M, sidebar), "nothing");
      compare(does(Qt.Key_VolumeUp, M, sidebar), "nothing");
    }
    compare([does(Qt.Key_L, M, false), does(Qt.Key_Left, M, false), does(Qt.Key_L, M | S, false)], ["in", "out", "nothing"]);
    compare([does(Qt.Key_L, M, true), does(Qt.Key_H, M, true)], ["go focus-column-right", "go focus-column-left"], "beside the windows it goes to them");
    for (const [key, modifiers, what] of [[Qt.Key_2, M, "go focus-workspace 2"], [Qt.Key_Tab, M, "go focus-window-previous"],
      [Qt.Key_Return, M, "start $TERMINAL"], [Qt.Key_S, M, "start $DROPDOWN_TERMINAL"]]) {
      compare(does(key, modifiers, true), what);
      compare(does(key, modifiers, false), "nothing");
    }
    compare(does(Qt.Key_H, M | S, true), "nothing", "moving a window is not going away");
  }
}
