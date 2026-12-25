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

  // While something is being done only that and the time matter. All of it is back as soon
  // as the pointer is here, or something is open.
  readonly property bool calm: Focus.now !== null && !pointer.hovered && !leader.opened && !sidebar.opened && MenuRequests.current === null

  function showTip(button) {
    if (button.tipShown) tipOwner = button;
    else if (tipOwner === button) tipOwner = null;
  }

  screen: modelData
  anchors.top: true
  anchors.left: true
  anchors.right: true
  implicitHeight: Tokens.barHeight + inset + Tokens.timeHeight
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
    anchors.bottomMargin: Tokens.timeHeight
    color: Tokens.bg
    radius: BarState.floating ? Tokens.radius : 0
    readonly property int edge: Math.max(radius, Tokens.gapSmall)

    HoverHandler { id: pointer }

    LeftItems {
      id: left
      opacity: bar.calm ? Tokens.aside : 1
      Behavior on opacity { NumberAnimation { duration: Tokens.motionNormal } }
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
      leftNeeds: left.fixed + surface.edge
      rightNeeds: right.width + surface.edge
      centerBusy: bar.leader.opened || MenuRequests.current !== null
      sidebar: bar.sidebar
      onTipChanged: (button) => bar.showTip(button)
    }

    RightItems {
      id: right
      opacity: bar.calm && !urgent ? Tokens.aside : 1
      Behavior on opacity { NumberAnimation { duration: Tokens.motionNormal } }
      anchors.right: parent.right
      anchors.rightMargin: surface.edge
      height: parent.height
      sidebar: bar.sidebar
      centerBusy: bar.leader.opened || MenuRequests.current !== null
      noticeRoom: surface.width / 2 - Tokens.noticeNameWidth * 1.5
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

  // Time as a length, right below the bar: seen without reading.
  Rectangle {
    anchors.bottom: parent.bottom
    x: bar.inset
    width: parent.width - x * 2
    height: Tokens.timeHeight
    color: Tokens.bg

    TimeLine {
      anchors.fill: parent
      chosen: Focus.now !== null
      minutes: Focus.now ? Focus.elapsed : Math.max(0, Focus.between)
      limit: (Focus.now ?? Focus.rest)?.minutes ?? 0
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
