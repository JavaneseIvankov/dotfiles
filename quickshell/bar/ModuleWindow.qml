import QtQuick
import "Format.js" as F

// waybar "niri/window": focused window title.
Module {
  id: root

  required property var niri

  // waybar window module truncates long titles instead of colliding with the
  // right-hand modules.
  maxTextWidth: 260

  readonly property var win: root.niri.focusedWindow()

  text: F.windowLabel(root.win)
  visible: text.length > 0
}
