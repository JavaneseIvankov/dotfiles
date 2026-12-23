import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.utils as Utils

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
  readonly property real needed: Math.min(fixed + windows.contentWidth, Tokens.barSideWidth)
  readonly property real fixed: menu.width + apps.width + spaces.width + terminal.width
  signal tipChanged(var button)

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  TipButton {
    id: menu
    objectName: "menu"
    icon: "\u{f035c}"
    tip: "Menu (Super+E)"
    active: root.leader.opened
    onClicked: root.leader.toggle()
  }

  TipButton {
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
      model: ScriptModel { values: Niri.workspacesOnOutput(root.output); objectProp: "id" }

      TipButton {
        required property var modelData
        text: Utils.Format.workspaceLabel(modelData) + (alert ? "!" : "")
        tip: alert ? "A window here wants attention" : ""
        active: modelData.is_active
        alert: !!modelData.is_urgent
        tone: alert ? Tokens.attention : active ? Tokens.tx : Tokens.tx2
        title: false
        onClicked: Niri.focusWorkspace(modelData)
      }
    }
  }

  // Scrolls when there are more windows than room.
  // A title that changes must not make all buttons anew.
  ListView {
    id: windows
    readonly property var entries: Niri.windowsOnOutput(root.output)
    height: parent.height
    width: Math.max(0, Math.min(contentWidth, root.room - root.fixed))
    orientation: ListView.Horizontal
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    model: ScriptModel { values: windows.entries; objectProp: "id" }
    currentIndex: entries.findIndex((w) => w.is_focused)
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

    // A list on its side does not listen to an ordinary wheel. Its first place is not
    // always 0: windows that open before the visible ones get places below that.
    WheelHandler {
      onWheel: (event) => {
        const start = windows.originX, end = Math.max(start, start + windows.contentWidth - windows.width);
        windows.contentX = Math.max(start, Math.min(end, windows.contentX - event.angleDelta.y / 120 * Tokens.barHeight));
      }
    }

    delegate: TipButton {
      required property var modelData
      height: windows.height
      picture: Apps.iconFor(modelData.app_id)
      letter: (modelData.app_id || "?")[0].toUpperCase()
      active: modelData.is_focused
      alert: !!modelData.is_urgent
      tip: (alert ? "Wants attention: " : "") + (modelData.title || modelData.app_id || "")
      onClicked: Niri.focusWindow(modelData.id)
    }
  }

  TipButton {
    id: terminal
    icon: "\uf120"
    tip: "Quick terminal (Super+S), right click: new terminal"
    // Only shows it: hiding from a click races the terminal's own hiding.
    onClicked: (button) => Commands.run(button === Qt.RightButton ? Config.command("$TERMINAL") : "~/scripts/qat-toggle --noop-if-open")
  }
}
