import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One AI session: how it stands, where it is, and what it is about.
Ground {
  id: root

  required property var session
  required property real now
  property bool grouped: false // its group already says how it stands
  signal clicked()

  readonly property bool waiting: session.state === "needs"
  readonly property bool fresh: Utils.Sessions.isNew(session)
  readonly property bool past: session.state === "done" && !fresh // done and seen: only its name

  implicitHeight: lines.height + Tokens.cardPadding * 2
  hovered: mouse.containsMouse
  urgent: waiting ? Tokens.attention : "transparent"
  Accessible.role: Accessible.ListItem
  Accessible.name: `${session.name}, ${Utils.Sessions.label(session)}, ${session.agent}`
  Accessible.selected: selected
  Accessible.onPressAction: clicked()

  Mark {
    objectName: "mark"
    x: Tokens.margin
    y: lines.y + (name.height - height) / 2
    state: root.session.state
    fresh: root.fresh
  }

  Column {
    id: lines
    x: Tokens.textEdge
    y: Tokens.cardPadding
    width: parent.width - x - Tokens.margin
    spacing: Tokens.mark

    Item {
      width: parent.width
      height: name.height

      ShellText {
        id: name
        objectName: "name"
        width: parent.width - when.width - Tokens.gap
        text: root.session.name
        title: true
        font.weight: root.past ? Font.Normal : Tokens.bold
        color: root.past ? Tokens.body : Tokens.tx
      }

      ShellText {
        id: when
        objectName: "status"
        anchors.right: parent.right
        anchors.baseline: name.baseline
        text: Utils.Sessions.when(root.session, root.now, root.grouped)
        small: true
        color: root.waiting ? Tokens.attention : root.fresh ? Tokens.success : Tokens.tx2
      }
    }

    // A question is worth more than one line.
    ShellText {
      objectName: "about"
      visible: text !== "" && !root.past
      width: parent.width
      text: root.waiting && root.session.detail || root.session.title
      wrapMode: root.waiting ? Text.Wrap : Text.NoWrap
      maximumLineCount: root.waiting ? 3 : 1
    }
  }

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    onChosen: root.clicked()
  }
}
