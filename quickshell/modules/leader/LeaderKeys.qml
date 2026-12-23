import QtQuick
import qs.utils as Utils

pragma ComponentBehavior: Bound

// Turns key presses into the names the menu uses.
Item {
  id: root

  signal keyChosen(string key)

  focus: true
  Keys.onPressed: (event) => {
    event.accepted = true;
    if (event.isAutoRepeat) return;
    const key = Utils.KeyNames.fromEvent(event.key, event.modifiers);
    if (key) root.keyChosen(key);
  }
}
