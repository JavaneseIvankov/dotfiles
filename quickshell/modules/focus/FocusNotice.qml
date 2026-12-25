import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules.focus
import qs.services

pragma ComponentBehavior: Bound

// A minute of reminding, hanging from the middle of the bar on the focused output. Like a
// notification it never takes the keyboard, and can be left alone. The keyboard answers it
// in the panel (Super+T).
Scope {
  LazyLoader {
    active: Focus.card !== null

    PanelWindow {
      anchors.top: true
      exclusiveZone: 0
      implicitWidth: view.implicitWidth
      implicitHeight: view.implicitHeight
      color: "transparent"
      WlrLayershell.namespace: "shell-focus"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      FocusCard {
        id: view
        card: Focus.card
        onChosen: (act) => Focus.act(act)
      }
    }
  }
}
