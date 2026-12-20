import QtQuick
import qs.utils 1.0 as Utils
import qs.components

pragma ComponentBehavior: Bound


// waybar "niri/window": focused window title.
BarModule {
  id: root

  required property var niri

  // waybar window module truncates long titles instead of colliding with the
  // right-hand modules.
  maxTextWidth: 260

  readonly property var win: root.niri.focusedWindow()

  text: Utils.Format.windowLabel(root.win)
  visible: text.length > 0
}
