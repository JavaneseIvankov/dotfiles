import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One choice: its picture or first letter, and its name with what matched marked.
Ground {
  id: root

  required property var entry // { label, icon }
  required property var spans // the parts of the label that match
  required property bool current
  property bool withIcon: false // keep the room even without one, so texts line up
  property string heading: "" // the name of the group it is the first of
  property string again: "" // the key that is needed once more, and what for
  property bool withNote: false // "(…)" at the end is a note
  property var iconSource: (icon) => ""

  implicitHeight: Tokens.rowHeight
  selected: current
  Accessible.role: Accessible.ListItem
  Accessible.name: entry.label
  Accessible.selected: current

  Item {
    id: icon
    anchors.left: parent.left
    anchors.leftMargin: Tokens.margin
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

    Mark {
      visible: !!root.entry.mark
      state: root.entry.mark ?? ""
      fresh: !!root.entry.fresh
    }

    // No picture for it, or not a readable one: its first letter, as in the bar.
    ShellText {
      objectName: "letter"
      anchors.centerIn: parent
      visible: !!root.entry.icon && (image.status === Image.Null || image.status === Image.Error)
      text: (root.entry.letter || root.entry.label[0] || "").toUpperCase()
      color: root.current ? Tokens.tx : Tokens.tx2
    }
  }

  ShellText {
    id: note
    objectName: "note"
    anchors.right: parent.right
    anchors.rightMargin: Tokens.margin
    anchors.baseline: name.baseline
    width: Math.min(implicitWidth, parent.width * 0.6)
    text: root.again || root.heading || (root.entry.group ? "" : root.entry.note ?? "")
    small: true
    color: root.again || (root.entry.alert || root.entry.mark === "needs") && !root.entry.group ? Tokens.attention : root.entry.faint && !root.current ? Tokens.tx3 : Tokens.tx2
  }

  ShellText {
    id: name
    anchors.left: icon.right
    anchors.leftMargin: root.withIcon ? Tokens.gap * 2 : 0
    anchors.right: note.left
    anchors.rightMargin: note.text ? Tokens.gap * 2 : 0
    anchors.verticalCenter: parent.verticalCenter
    text: Utils.Match.markup(root.entry.label, root.spans, Tokens.tx.toString(),
      (root.entry.faint && !root.current ? Tokens.tx3 : root.withNote ? Tokens.tx2 : root.current ? Tokens.tx : Tokens.body).toString())
    color: root.current ? Tokens.tx : root.entry.faint ? Tokens.tx3 : Tokens.body
    textFormat: Text.StyledText
    maximumLineCount: 1
  }
}
