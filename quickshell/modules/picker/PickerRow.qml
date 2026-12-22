import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One choice: its picture or first letter, and its name with what matched marked.
Rectangle {
  id: root

  required property var entry // { label, icon }
  required property var spans // the parts of the label that match
  required property bool current
  property bool withIcon: false // keep the room even without one, so texts line up
  property bool withNote: false // "(…)" at the end is a note
  property var iconSource: (icon) => ""

  implicitHeight: Tokens.rowHeight
  color: current ? Tokens.ui : "transparent"
  Accessible.role: Accessible.ListItem
  Accessible.name: entry.label
  Accessible.selected: current

  Rectangle {
    width: Tokens.mark
    height: parent.height
    visible: root.current
    color: Tokens.accent
  }

  Item {
    id: icon
    anchors.left: parent.left
    anchors.leftMargin: Tokens.gap + Tokens.mark
    anchors.verticalCenter: parent.verticalCenter
    width: root.withIcon ? Tokens.iconMedium : 0
    height: Tokens.iconMedium
    visible: root.withIcon

    Image {
      id: image
      anchors.fill: parent
      asynchronous: true
      fillMode: Image.PreserveAspectFit
      sourceSize: Qt.size(Tokens.iconMedium * 2, Tokens.iconMedium * 2)
      source: root.entry.icon ? root.iconSource(root.entry.icon) : ""
    }

    // No picture for it, or not a readable one: its first letter, as in the bar.
    ShellText {
      objectName: "letter"
      anchors.centerIn: parent
      visible: !!root.entry.icon && (image.status === Image.Null || image.status === Image.Error)
      text: (root.entry.label[0] || "").toUpperCase()
      color: root.current ? Tokens.tx : Tokens.tx2
    }
  }

  ShellText {
    anchors.left: icon.right
    anchors.leftMargin: Tokens.gap
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap
    anchors.verticalCenter: parent.verticalCenter
    text: Utils.Match.markup(root.entry.label, root.spans, Tokens.attention.toString(),
      (root.withNote && !root.current ? Tokens.tx2 : Tokens.tx).toString())
    textFormat: Text.StyledText
    maximumLineCount: 1
  }
}
