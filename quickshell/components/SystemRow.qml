import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One control or reading: its sign, its name unless the sign says enough, and its value
// or a slider.
Ground {
  id: root

  // { label, glyph, icon (a picture instead), value, note, bare: no name, fraction (-1: no
  //   slider), muted, alert, enabled, action: a click does something, holds: it opens rows
  //   below itself, open: they are shown, level: how deep it is in such rows, apart: some
  //   space above it, more: another program for it, steps: the arrows do something }
  required property var row

  signal activated()
  signal menuRequested()
  signal levelChosen(real fraction)
  signal adjusted(int direction)

  readonly property bool hasLevel: row.fraction >= 0
  readonly property bool usable: row.enabled !== false
  readonly property real edge: width - Tokens.margin // where the values end
  readonly property real valueRoom: hasLevel ? Tokens.valueWidth : Math.min(value.implicitWidth, width / 2)
  readonly property bool lit: selected || mouse.containsMouse && !!row.action

  // In what it belongs to: one step further for each level.
  readonly property real step: (row.level ?? 0) * (Tokens.iconMedium + Tokens.gap)

  implicitHeight: Tokens.controlHeight
  hovered: mouse.containsMouse && !!row.action
  Accessible.role: hasLevel ? Accessible.Slider : row.action ? Accessible.Button : Accessible.StaticText
  Accessible.name: [row.label, row.value, row.note].filter(Boolean).join(" ")
  Accessible.onPressAction: activated()
  Accessible.onIncreaseAction: adjusted(1)
  Accessible.onDecreaseAction: adjusted(-1)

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

  Item {
    x: Tokens.margin + root.step
    width: Tokens.iconMedium
    height: parent.height

    Image {
      id: picture
      visible: status === Image.Ready
      anchors.centerIn: parent
      width: Tokens.iconMedium
      height: Tokens.iconMedium
      sourceSize: Qt.size(Tokens.iconMedium * 2, Tokens.iconMedium * 2)
      source: root.row.icon
    }

    ShellText {
      visible: !picture.visible
      anchors.centerIn: parent
      text: root.row.glyph ?? ""
      font.pixelSize: Tokens.iconSize
      color: !root.usable ? Tokens.tx3 : root.row.alert ? Tokens.attention : Tokens.tx2
    }
  }

  ShellText {
    id: name
    visible: !root.row.bare
    x: Tokens.textEdge + root.step
    width: visible ? Math.min(implicitWidth, root.edge - x - Tokens.gap - root.valueRoom) : 0
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    text: root.row.label
    color: !root.usable ? Tokens.tx3 : root.row.level && !root.lit ? Tokens.body : Tokens.tx
  }

  ShellText {
    id: note
    visible: text !== ""
    x: name.x + name.width + Tokens.gap
    width: Math.max(0, Math.min(implicitWidth, root.edge - root.valueRoom - Tokens.gap - x))
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    text: root.row.bare ? "" : root.row.note ?? ""
    small: true
  }

  // At the right, or in the place of the name when there is none and no slider either.
  ShellText {
    id: value
    objectName: "value"
    readonly property bool inPlace: !!root.row.bare && !root.hasLevel && root.usable
    x: root.hasLevel ? root.edge - root.valueRoom : name.visible ? name.x + name.width + Tokens.gap : Tokens.textEdge
    width: root.edge - x
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: inPlace ? Text.AlignLeft : Text.AlignRight
    text: root.row.value + (root.row.bare && root.row.note ? `  (${root.row.note})` : "")
    color: root.row.alert ? Tokens.attention : root.usable ? Tokens.body : Tokens.tx3
  }

  // In the margin, so that the values stay in line: what opens below it, always to be seen,
  // or another program. A right click does the same as that, so it only shows where the
  // pointer or the keyboard is.
  ShellText {
    objectName: "holds"
    visible: !!root.row.holds
    anchors.right: parent.right
    width: Tokens.margin
    height: parent.height
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    text: root.row.open ? "\u{f0140}" : "\u{f0142}"
    color: root.lit ? Tokens.tx : Tokens.tx2
  }

  TextButton {
    objectName: "more"
    visible: !!root.row.more && root.lit
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: Tokens.margin
    filled: false
    text: "\u{f03cc}" // out of here
    Accessible.name: `${root.row.label} ${root.row.more}`
    onClicked: root.menuRequested()
  }

  Item {
    id: slider
    objectName: "slider"
    visible: root.hasLevel
    x: Tokens.textEdge
    width: root.edge - x - Tokens.valueWidth
    height: parent.height

    Loader {
      active: Tokens.dots && root.hasLevel
      anchors.fill: parent
      sourceComponent: Dots {
        dots: Utils.Dots.line(width - Tokens.gap, height, root.row.muted ? 0 : root.row.fraction, Tokens.dotPitch)
        tone: root.selected ? Tokens.accent : Tokens.tx
      }
    }

    Rectangle {
      visible: !Tokens.dots
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: Tokens.trackHeight
      radius: Math.min(Tokens.radiusSmall, height / 2)
      color: Tokens.ui3

      Rectangle {
        id: filled
        height: parent.height
        width: parent.width * Math.max(0, Math.min(1, root.row.fraction))
        radius: parent.radius
        color: root.row.muted ? Tokens.tx3 : Tokens.body
      }

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.min(filled.width, parent.width - width)
        width: Tokens.mark + Tokens.border
        height: Tokens.gap * 2
        radius: parent.radius
        color: root.selected ? Tokens.accent : root.row.muted ? Tokens.tx2 : Tokens.tx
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
