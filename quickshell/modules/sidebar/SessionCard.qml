import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One AI session: where it is, what it is doing, and what it is about.
Rectangle {
  id: root

  required property var session
  required property real now
  property bool selected: false
  signal clicked()

  readonly property bool waiting: session.state === "needs"
  readonly property bool lit: selected || mouse.containsMouse
  readonly property color noteColor: lit ? Tokens.tx : Tokens.tx2

  implicitHeight: lines.height + Tokens.gap * 2
  color: lit ? Tokens.ui : "transparent"
  Accessible.role: Accessible.ListItem
  Accessible.name: `${session.name}, ${Utils.Sessions.label(session)}, ${session.agent}`
  Accessible.selected: selected
  Accessible.onPressAction: clicked()

  Rectangle {
    visible: root.selected
    width: Tokens.mark
    height: parent.height
    color: Tokens.accent
  }

  Rectangle {
    id: dot
    x: Tokens.gap + Tokens.mark
    y: lines.y + (name.height - height) / 2
    width: Tokens.dotSize
    height: Tokens.dotSize
    color: root.waiting ? Tokens.attention : root.session.state === "working" ? Tokens.success : Tokens.ui3
  }

  Column {
    id: lines
    anchors.left: dot.right
    anchors.leftMargin: Tokens.gap
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap
    y: Tokens.gap
    spacing: Tokens.mark

    Item {
      width: parent.width
      height: name.height

      ShellText {
        id: name
        objectName: "name"
        width: parent.width - age.width - Tokens.gap
        text: root.session.name
      }

      ShellText {
        id: age
        anchors.right: parent.right
        anchors.baseline: name.baseline
        text: Utils.Sessions.age(root.session.since, root.now)
        small: true
        color: root.noteColor
      }
    }

    ShellText {
      objectName: "status"
      width: parent.width
      text: `${Utils.Sessions.label(root.session)} · ${root.session.agent}`
      small: true
      color: root.waiting ? Tokens.attention : Utils.Sessions.isNew(root.session) ? Tokens.success : root.noteColor
    }

    // A question is worth more than one line.
    ShellText {
      objectName: "about"
      visible: text !== ""
      width: parent.width
      text: root.waiting && root.session.detail || root.session.title
      wrapMode: root.waiting ? Text.Wrap : Text.NoWrap
      maximumLineCount: root.waiting ? 3 : 1
      small: true
      color: root.waiting ? Tokens.tx : root.noteColor
    }
  }

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    onChosen: root.clicked()
  }
}
