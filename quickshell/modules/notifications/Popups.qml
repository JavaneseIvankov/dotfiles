import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules.notifications
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// New notifications, at the top right of the focused output. Never takes the
// keyboard, and exists only while there is something to show.
Scope {
  id: root

  required property var sidebar

  LazyLoader {
    active: Notifications.popups.length > 0

    PanelWindow {
      id: window
      anchors.top: true
      anchors.right: true
      // Beside the sidebar, not on top of it.
      margins.right: Tokens.gap + (root.sidebar.opened && !root.sidebar.pinned ? Tokens.sidebarWidth : 0) // qmllint disable
      margins.top: Tokens.gap // qmllint disable
      exclusiveZone: 0
      implicitWidth: Tokens.sidebarWidth
      implicitHeight: Math.max(1, screen ? Math.min(list.contentHeight + Tokens.gap, screen.height - Tokens.barHeight * 2) : list.contentHeight)
      color: "transparent"
      WlrLayershell.namespace: "shell-popups"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      ListView {
        id: list
        anchors.fill: parent
        spacing: Tokens.gap * (Tokens.dots ? 2 : 1)
        interactive: false
        model: ScriptModel { values: Notifications.popups }

        delegate: Rectangle {
          id: frame
          required property var modelData
          width: list.width - (Tokens.dots ? Tokens.gap : 0)
          height: card.implicitHeight + Tokens.border * 2
          color: Tokens.bg
          radius: Tokens.radius
          border.width: Tokens.border
          border.color: modelData?.urgency === Utils.Notices.CRITICAL ? Tokens.red : Tokens.ui2

          Loader {
            active: Tokens.dots
            z: -1
            x: Tokens.gap
            y: Tokens.gap
            width: parent.width
            height: parent.height
            sourceComponent: Dots { dots: Utils.Dots.shade(width, height, Tokens.gap, Tokens.dotPitch / 2); tone: Tokens.tx3 }
          }

          NotificationCard {
            id: card
            x: Tokens.border
            y: Tokens.border
            width: parent.width - Tokens.border * 2
            height: implicitHeight
            radius: Math.max(0, frame.radius - Tokens.border)
            row: ({ item: frame.modelData, app: "", count: 1 })
            now: Time.date.getTime()
            popup: true
            onPointedChanged: if (frame.modelData) frame.modelData.hovered = pointed
            onExpandToggled: expanded = !expanded
            onActivated: Notifications.activate(frame.modelData.key)
            onDismissed: Notifications.dismiss(frame.modelData.key)
            onPressed: (index) => Notifications.press(frame.modelData.key, index)
          }
        }
      }
    }
  }
}
