import QtQuick
import qs.utils as Utils

pragma ComponentBehavior: Bound

// Turns key presses into sidebar actions.
Item {
  id: root

  required property var model

  focus: true
  Keys.onPressed: (event) => {
    const meaning = Utils.PanelKeys.meaning(event.key, event.modifiers, true);
    if (meaning) {
      event.accepted = true;
      if (!event.isAutoRepeat || Utils.PanelKeys.repeats(meaning.does)) root.model.handleSuper(meaning);
      return;
    }
    const key = Utils.KeyNames.vim(event.key, event.modifiers);
    if (!key || (event.isAutoRepeat && ["Up", "Down", "Left", "Right", "PageUp", "PageDown", "NextGroup", "PreviousGroup"].indexOf(key) < 0)) return;
    event.accepted = true;
    root.model.handleKey(key);
  }
}
