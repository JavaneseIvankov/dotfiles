import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.bar
import qs.components
import qs.services
import qs.daemons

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
  readonly property var panelWindow: bar
  readonly property int inset: BarState.floating ? 6 : 0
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

    LeftItems {
      id: left
      anchors.left: parent.left
      height: parent.height
      room: center.x - Tokens.gap * 2
      output: bar.output
      leader: bar.leader
      picker: bar.picker
      onTipChanged: (button) => bar.showTip(button)
    }

    CenterItems {
      id: center
      anchors.horizontalCenter: parent.horizontalCenter
      height: parent.height
      // As wide as the shorter free side allows, so it never moves a button.
      room: surface.width - 2 * Math.max(left.needed, right.width) - Tokens.gap * 4
      centerBusy: bar.leader.opened || bar.picker.opened
      sidebar: bar.sidebar
      onTipChanged: (button) => bar.showTip(button)
    }

    RightItems {
      id: right
      anchors.right: parent.right
      height: parent.height
      sidebar: bar.sidebar
      onTipChanged: (button) => bar.showTip(button)
    }

    // Outline when it floats, a line below when it does not.
    Rectangle {
      anchors.fill: parent
      anchors.topMargin: BarState.floating ? 0 : parent.height - Tokens.border
      color: "transparent"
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
      implicitWidth: tip.implicitWidth + Tokens.gap * 2
      implicitHeight: tip.implicitHeight + Tokens.gap
      mask: Region {}

      Rectangle {
        anchors.fill: parent
        color: Tokens.bg
        border.width: Tokens.border
        border.color: Tokens.ui3

        Text {
          id: tip
          anchors.centerIn: parent
          width: Math.min(implicitWidth, Tokens.centerWidth)
          text: bar.tipOwner?.tip ?? ""
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Tokens.tx
          font.family: Tokens.fontFamily
          font.pixelSize: Tokens.fontSizeSmall
        }
      }
    }
  }

  IdleBinding {
    window: bar.panelWindow
    enabled: Idle.isActive
  }
}
