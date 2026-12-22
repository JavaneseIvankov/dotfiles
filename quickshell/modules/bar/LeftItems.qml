import QtQuick
import qs.components
import qs.services
import qs.utils 1.0 as Utils

pragma ComponentBehavior: Bound

// Menu, apps, workspaces, the windows of the current one, and the quick terminal.
Row {
  id: root

  required property string output
  required property var leader
  required property var picker
  // Width available before the middle of the bar.
  required property real room
  // Width everything would like to have, whatever `room` is.
  readonly property real needed: Math.min(fixed + windows.contentWidth, 700)
  readonly property real fixed: menu.width + apps.width + spaces.width + terminal.width
  signal tipChanged(var button)

  component Item: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  Item {
    id: menu
    objectName: "menu"
    icon: "\u{f035c}"
    tip: "Menu (Super+E)"
    active: root.leader.opened
    onClicked: root.leader.toggle()
  }

  Item {
    id: apps
    icon: "\u{f003b}"
    tip: "Apps (Super+D)"
    active: root.picker.apps
    onClicked: Commands.run(Config.command("$APP_LAUNCHER"))
  }

  Row {
    id: spaces
    height: parent.height

    Repeater {
      model: Niri.workspacesOnOutput(root.output)

      Item {
        required property var modelData
        text: Utils.Format.workspaceLabel(modelData)
        active: modelData.is_active
        alert: !!modelData.is_urgent
        tone: alert ? Tokens.attention : active ? Tokens.tx : Tokens.tx2
        onClicked: Niri.focusWorkspace(modelData)
      }
    }
  }

  // Scrolls when there are more windows than room.
  ListView {
    id: windows
    height: parent.height
    width: Math.max(0, Math.min(contentWidth, root.room - root.fixed))
    orientation: ListView.Horizontal
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    model: Niri.windowsOnOutput(root.output)
    currentIndex: model.findIndex((w) => w.is_focused)
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: Item {
      required property var modelData
      height: windows.height
      picture: Apps.iconFor(modelData.app_id)
      text: picture.toString() === "" ? (modelData.app_id || "?")[0].toUpperCase() : ""
      active: modelData.is_focused
      alert: !!modelData.is_urgent
      tip: modelData.title || modelData.app_id || ""
      onClicked: Niri.focusWindow(modelData.id)
    }
  }

  Item {
    id: terminal
    icon: "\uf120"
    tip: "Quick terminal (Super+S), right click: new terminal"
    // Only shows it: hiding from a click races the terminal's own hiding.
    onClicked: (button) => Commands.run(button === Qt.RightButton ? Config.command("$TERMINAL") : "~/scripts/qat-toggle --noop-if-open")
  }
}
