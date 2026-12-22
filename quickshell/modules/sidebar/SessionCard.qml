import QtQuick
import qs.components
import qs.utils 1.0 as Utils

pragma ComponentBehavior: Bound

// One AI session: where it is, what it is doing, and what it is about.
Rectangle {
  id: root

  required property var session
  required property real now
  property bool selected: false
  signal clicked()

  readonly property color stateColor: session.state === "needs" ? Tokens.attention
    : session.state === "working" ? Tokens.success : Tokens.ui3

  implicitHeight: lines.height + Tokens.gap * 2
  color: selected || mouse.containsMouse ? Tokens.ui : "transparent"

  component Line: Text {
    width: lines.width
    textFormat: Text.PlainText
    elide: Text.ElideRight
    maximumLineCount: 1
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSizeSmall
  }

  Rectangle {
    visible: root.selected
    width: 2
    height: parent.height
    color: Tokens.accent
  }

  Rectangle {
    id: dot
    x: Tokens.gap + 2
    y: lines.y + 5
    width: 8
    height: 8
    color: root.stateColor
  }

  Column {
    id: lines
    anchors.left: dot.right
    anchors.leftMargin: Tokens.gap + 2
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap + 2
    y: Tokens.gap
    spacing: 2

    Item {
      width: parent.width
      height: name.height

      Line {
        id: name
        objectName: "name"
        width: parent.width - age.width - Tokens.gap
        text: root.session.name
        color: Tokens.tx
        font.pixelSize: Tokens.fontSize
      }

      Line {
        id: age
        width: implicitWidth
        anchors.right: parent.right
        anchors.baseline: name.baseline
        text: Utils.Sessions.age(root.session.since, root.now)
      }
    }

    Line {
      text: `${Utils.Sessions.label(root.session.state)} · ${root.session.agent}`
      color: root.session.state === "needs" ? Tokens.attention : Tokens.tx2
    }

    Line {
      visible: text !== ""
      text: root.session.state === "needs" && root.session.detail || root.session.title
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
