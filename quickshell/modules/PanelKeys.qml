import QtQuick
import qs.utils as Utils

pragma ComponentBehavior: Bound

// Super in a panel, for `Keys.forwardTo` of what has the keyboard. The thumb is often still
// on it from opening the panel; until it lets go, letters are typed as usual.
Item {
  id: root

  property bool held: true
  // The thumb is still on it from opening the panel, and it counts. Then only the first thing
  // is done: a word that follows is meant to be typed, and "fix" is not finish and cancel.
  property bool opening: false
  property bool spent: false
  property var taken: [] // the keys of what can be done in the panel now
  property string asked: "" // the one that is asked for once more
  signal closed()
  signal moved(int step)
  signal turned(bool inside) // into what is chosen, or out of it
  signal pressed(string key)
  signal opens(string what)

  // The panel opens (again). `counts`: Super is Super at once, also when it is still held.
  function begin(counts) {
    held = !counts;
    opening = !held;
    spent = false;
  }

  // Whether it was one of these, and not for the panel itself.
  function press(key, modifiers, again) {
    if (Utils.PanelKeys.isSuper(key)) held = opening = false; // pressed here, so not before
    const meaning = held ? null : Utils.PanelKeys.meaning(key, modifiers, false, taken);
    if (!meaning) return false;
    if (again && !Utils.PanelKeys.repeats(meaning.does)) return true;
    if (opening && spent && !Utils.PanelKeys.moves(meaning.does) && !(asked && meaning.what === asked)) return true;
    // What can be done in there is nearer than before, so a word that begins with this stops too.
    if (meaning.does === "press" || meaning.does === "in") spent = true;
    if (meaning.does === "close") closed();
    else if (meaning.does === "next") moved(1);
    else if (meaning.does === "previous") moved(-1);
    else if (meaning.does === "in" || meaning.does === "out") turned(meaning.does === "in");
    else if (meaning.does === "press") pressed(meaning.what);
    else if (meaning.does === "open") opens(meaning.what);
    return true;
  }

  function release(key) {
    if (Utils.PanelKeys.isSuper(key)) held = opening = false;
  }

  Keys.onPressed: (event) => event.accepted = press(event.key, event.modifiers, event.isAutoRepeat)
  Keys.onReleased: (event) => release(event.key)
}
