import QtQuick
import qs.utils 1.0 as Utils

// Turns key presses into sidebar actions.
Item {
  id: root

  required property var model

  focus: true
  Keys.onPressed: (event) => {
    const key = Utils.KeyNames.fromEvent(event.key, event.modifiers);
    if (!key || (event.isAutoRepeat && key !== "Up" && key !== "Down")) return;
    event.accepted = true;
    root.model.handleKey(key);
  }
}
