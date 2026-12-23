import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One line on the System tab: a name, its value, and a slider when it has a level.
Rectangle {
  id: root

  // { label, value, fraction (-1: no slider), muted, alert, icon, enabled,
  //   action: a click does something, more: name of its longer list of choices,
  //   steps: the arrows do something }
  required property var row
  property bool selected: false

  signal activated()
  signal menuRequested()
  signal levelChosen(real fraction)
  signal adjusted(int direction)

  readonly property bool hasLevel: row.fraction >= 0
  readonly property bool usable: row.enabled !== false
  readonly property bool lit: selected || mouse.containsMouse && !!row.action

  implicitHeight: hasLevel ? slider.y + slider.height : Tokens.rowHeight
  color: lit ? Tokens.ui : "transparent"
  Accessible.role: hasLevel ? Accessible.Slider : row.action ? Accessible.Button : Accessible.StaticText
  Accessible.name: `${row.label} ${row.value}`
  Accessible.onPressAction: activated()
  Accessible.onIncreaseAction: adjusted(1)
  Accessible.onDecreaseAction: adjusted(-1)

  Rectangle {
    visible: root.selected
    width: Tokens.mark
    height: parent.height
    color: Tokens.accent
  }

  MouseArea {
    id: mouse
    property int turned: 0
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: root.row.action && root.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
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
    x: Tokens.gap + Tokens.mark
    y: (Tokens.rowHeight - height) / 2
    width: Tokens.iconSize
    height: Tokens.iconSize
    sourceSize: Qt.size(Tokens.iconSize, Tokens.iconSize)
    source: root.row.icon
  }

  ShellText {
    id: name
    x: picture.visible ? picture.x + picture.width + Tokens.gap : Tokens.gap + Tokens.mark
    width: Math.min(implicitWidth, more.x - x - Tokens.gap * 2 - Math.min(value.implicitWidth, root.width / 2))
    height: Tokens.rowHeight
    verticalAlignment: Text.AlignVCenter
    text: root.row.label
    color: root.usable ? Tokens.tx : Tokens.tx3
  }

  ShellText {
    id: value
    objectName: "value"
    anchors.left: name.right
    anchors.leftMargin: Tokens.gap
    anchors.right: more.left
    anchors.rightMargin: Tokens.gap
    height: Tokens.rowHeight
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignRight
    text: root.row.value
    color: root.row.alert ? Tokens.attention : root.lit ? Tokens.tx : Tokens.tx2
  }

  TextButton {
    id: more
    objectName: "more"
    z: 1 // its lower edge reaches the slider
    visible: !!root.row.more
    anchors.right: parent.right
    anchors.rightMargin: visible ? Tokens.gapTiny : 0
    width: visible ? implicitWidth : 0
    small: true
    strong: root.lit
    text: `${root.row.more} ›`
    onClicked: root.menuRequested()
  }

  Item {
    id: slider
    objectName: "slider"
    visible: root.hasLevel
    x: Tokens.gap + Tokens.mark
    y: Tokens.rowHeight - Tokens.gapTiny
    width: parent.width - x * 2
    height: Tokens.buttonHeight

    Rectangle {
      width: parent.width
      height: Tokens.trackHeight
      y: Tokens.gapSmall
      radius: Math.min(Tokens.radiusSmall, height / 2)
      color: Tokens.ui3
      Rectangle {
        height: parent.height
        width: parent.width * Math.max(0, Math.min(1, root.row.fraction))
        radius: parent.radius
        color: root.row.muted ? Tokens.tx2 : Tokens.accent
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
