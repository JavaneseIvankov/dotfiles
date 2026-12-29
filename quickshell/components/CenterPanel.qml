import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A tool hanging from the top centre: dimmed surroundings that close it on a click,
// and a panel whose children are stacked. Knows nothing about windows.
FocusScope {
  id: root

  default property alias content: body.data
  property alias beside: side.data // right of the panel
  property int panelWidth: Tokens.centerWidth
  property bool rightClickCloses: false
  signal dismissed()

  focus: true

  Rectangle {
    anchors.fill: parent
    color: Qt.alpha(Tokens.bg, Tokens.backdrop)

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onClicked: root.dismissed()
    }
  }

  Item {
    id: side
    anchors.top: panel.top
    anchors.left: panel.right
    anchors.leftMargin: Tokens.gap
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap
  }

  Shadow { anchors.fill: panel }

  Rectangle {
    id: panel
    objectName: "panel"
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(root.panelWidth, parent.width)
    height: body.height + Tokens.border * 2 + radius // the last row stays clear of the corners
    color: Tokens.bg
    border.width: Tokens.border
    border.color: Tokens.ui2
    radius: Tokens.radius

    // Clicks on empty parts of the panel must not reach the backdrop.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: (event) => { if (root.rightClickCloses && event.button === Qt.RightButton) root.dismissed(); }
    }

    Column {
      id: body
      x: Tokens.border
      y: Tokens.border
      width: parent.width - Tokens.border * 2
    }
  }
}
