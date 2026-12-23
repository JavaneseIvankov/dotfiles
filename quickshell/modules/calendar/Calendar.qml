import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.calendar
import qs.services

pragma ComponentBehavior: Bound

// The calendar below the clock. Exists only while open.
Scope {
  id: root

  property bool keyboard: false

  LazyLoader {
    active: MenuRequests.current?.name === "calendar"

    PanelWindow {
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-calendar"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      CalendarView {
        anchors.fill: parent
        today: Time.date
        onDismissed: MenuRequests.cancel()
        property bool held: Window.active
        onHeldChanged: root.keyboard = held
        Component.onDestruction: root.keyboard = false
      }
    }
  }
}
