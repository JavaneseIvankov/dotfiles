import QtQuick
import Quickshell.Wayland

pragma ComponentBehavior: Bound

// For a window that has the keyboard: niri leaves its shortcuts to it (specs/keymaps.md
// 5.2.2). Super+Escape ends that, also when the shell hangs. It is what Esc becomes when
// the thumb is still on Super, so here it counts as Esc. Quickshell then sets `enabled` to
// false for good; that is why it is set each time, and not a binding.
ShortcutInhibitor {
  id: root

  property bool wanted: true
  signal escaped()

  function hold() {
    enabled = wanted;
  }

  onWantedChanged: hold()
  Component.onCompleted: hold()
  onCancelled: {
    if (wanted) escaped();
    Qt.callLater(hold);
  }
}
