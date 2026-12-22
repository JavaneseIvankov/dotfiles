import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One line on the System tab: a name, its value, and a slider when it has a level.
Rectangle {
  id: root

  // { label, value, fraction (-1: no slider), alert, icon, enabled }
  required property var row
  property bool selected: false

  signal activated()
  signal menuRequested()
  signal levelChosen(real fraction)
  signal adjusted(int direction)

  readonly property bool hasLevel: row.fraction >= 0

  implicitHeight: hasLevel ? Tokens.rowHeight + 14 : Tokens.rowHeight
  opacity: row.enabled === false ? 0.5 : 1
  color: selected || mouse.containsMouse ? Tokens.ui : "transparent"

  Rectangle {
    visible: root.selected
    width: 2
    height: parent.height
    color: Tokens.accent
  }

  MouseArea {
    id: mouse
    property int turned: 0
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: (event) => event.button === Qt.RightButton ? root.menuRequested() : root.activated()
    onWheel: (event) => {
      // Only levels react; elsewhere the wheel scrolls the list.
      if (!root.hasLevel) { event.accepted = false; return; }
      turned += event.angleDelta.y;
      const steps = Math.trunc(turned / 120);
      turned -= steps * 120;
      for (let i = 0; i < Math.abs(steps); i++) root.adjusted(Math.sign(steps));
    }
  }

  Image {
    id: picture
    visible: status === Image.Ready
    x: Tokens.gap + 2
    y: (Tokens.rowHeight - height) / 2
    width: Tokens.iconSize
    height: Tokens.iconSize
    sourceSize: Qt.size(Tokens.iconSize, Tokens.iconSize)
    source: root.row.icon
  }

  Text {
    id: name
    x: picture.visible ? picture.x + picture.width + Tokens.gap : Tokens.gap + 2
    width: Math.min(implicitWidth, root.width - x - Tokens.gap * 2 - Math.min(value.implicitWidth, root.width / 2))
    height: Tokens.rowHeight
    verticalAlignment: Text.AlignVCenter
    text: root.row.label
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Tokens.tx
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  Text {
    id: value
    objectName: "value"
    anchors.left: name.right
    anchors.leftMargin: Tokens.gap
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap + 2
    height: Tokens.rowHeight
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignRight
    text: root.row.value
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: root.row.alert ? Tokens.attention : Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  Item {
    id: slider
    objectName: "slider"
    visible: root.hasLevel
    x: Tokens.gap + 2
    y: Tokens.rowHeight - 4
    width: parent.width - x * 2
    height: 16

    Rectangle {
      width: parent.width
      height: 4
      y: 4
      color: Tokens.ui3
      Rectangle {
        height: parent.height
        width: parent.width * Math.max(0, Math.min(1, root.row.fraction))
        color: root.row.value === "muted" ? Tokens.tx3 : Tokens.accent
      }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      preventStealing: true
      function choose(at) { root.levelChosen(Math.max(0, Math.min(1, at / width))); }
      onPressed: (event) => choose(event.x)
      onPositionChanged: (event) => choose(event.x)
    }
  }
}
