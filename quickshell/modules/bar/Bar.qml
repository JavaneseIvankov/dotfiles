import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.bar
import qs.components
import qs.services

pragma ComponentBehavior: Bound

// The top bar of one screen. Buttons keep their place: what comes and goes appears
// on the inner side.
PanelWindow {
  id: bar

  required property var modelData
  required property string output
  required property var leader
  required property var picker
  required property var sidebar
  readonly property int inset: BarState.floating ? Tokens.gapSmall : 0
  // The button whose name is shown below it.
  property var tipOwner: null

  function showTip(button) {
    if (button.tipShown) tipOwner = button;
    else if (tipOwner === button) tipOwner = null;
  }

  screen: modelData
  anchors.top: true
  anchors.left: true
  anchors.right: true
  implicitHeight: Tokens.barHeight + inset
  color: "transparent"
  WlrLayershell.namespace: "shell-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  Rectangle {
    id: surface
    // Not window margins: niri ignores one on the right of a full-width surface.
    anchors.fill: parent
    anchors.topMargin: bar.inset
    anchors.leftMargin: bar.inset
    anchors.rightMargin: bar.inset
    color: Tokens.bg
    radius: BarState.floating ? Tokens.radius : 0
    readonly property int edge: Math.max(radius, Tokens.gapSmall)

    LeftItems {
      id: left
      anchors.left: parent.left
      anchors.leftMargin: surface.edge
      height: parent.height
      room: center.leftEdge - Tokens.gap * 2 - surface.edge
      output: bar.output
      leader: bar.leader
      picker: bar.picker
      onTipChanged: (button) => bar.showTip(button)
    }

    CenterItems {
      id: center
      anchors.fill: parent
      rightNeeds: right.least + (right.songShown ? right.songIcon : 0) + surface.edge
      centerBusy: bar.leader.opened || MenuRequests.current !== null
      sidebar: bar.sidebar
      onTipChanged: (button) => bar.showTip(button)
    }

    RightItems {
      id: right
      anchors.right: parent.right
      anchors.rightMargin: surface.edge
      height: parent.height
      room: surface.width - center.rightEdge - Tokens.gap * 2 - surface.edge
      sidebar: bar.sidebar
      onTipChanged: (button) => bar.showTip(button)
    }

    // Above the buttons, which would keep the press to themselves.
    Item {
      anchors.fill: parent
      PointHandler {
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onActiveChanged: if (active) bar.sidebar.barPressed = Date.now()
      }
    }

    Rectangle {
      visible: BarState.floating
      anchors.fill: parent
      color: "transparent"
      radius: surface.radius
      border.width: Tokens.border
      border.color: Tokens.ui2
    }
  }

  LazyLoader {
    active: bar.tipOwner !== null

    PopupWindow {
      anchor.item: bar.tipOwner
      anchor.edges: Edges.Bottom // qmllint disable missing-type
      anchor.gravity: Edges.Bottom // qmllint disable missing-type
      visible: true
      color: "transparent"
      implicitWidth: tip.width + Tokens.gap * 3
      implicitHeight: tip.implicitHeight + Tokens.gap * 2
      mask: Region {}

      Rectangle {
        anchors.fill: parent
        color: Tokens.bg
        radius: Tokens.radiusSmall
        border.width: Tokens.border
        border.color: Tokens.ui2

        ShellText {
          id: tip
          anchors.centerIn: parent
          width: Math.min(implicitWidth, Tokens.centerWidth)
          text: bar.tipOwner?.tip ?? ""
          small: true
        }
      }
    }
  }
}
