import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One item in the bar: a sign, a picture or a short name, then a value, and what a click
// or scroll does.
Rectangle {
  id: root

  property string icon: ""
  property url picture: ""
  // Stands in for a picture that is missing or cannot be read.
  property string letter: ""
  property string label: "" // small, before the value
  property string text: ""
  property bool title: false // the value matters most
  property bool strong: false // it is a name
  property string note: "" // small, after the value; an alert is about this one if there is
  property int reserve: 0 // characters to keep free, so that a longer value moves nothing
  property var marks: [] // [{ state, count, quiet: without colour }], as in the list of sessions
  property string tip: ""
  property bool active: false
  property bool alert: false
  property bool marked: true // with a line above it
  property bool scrollable: false
  property real maximumTextWidth: Infinity // what does not fit is cut off
  readonly property real textWidth: value.implicitWidth // without that
  readonly property real noteWidth: about.visible ? about.implicitWidth + content.spacing : 0
  property color tone: alert && note === "" ? Tokens.attention : Tokens.tx
  // Alone the sign carries the state; beside a value it only says of what.
  property color iconTone: alert || text === "" && !Qt.colorEqual(tone, Tokens.tx) ? tone : Tokens.tx2
  // True after the pointer has rested here for a moment.
  property bool tipShown: false

  signal clicked(int button)
  signal scrolled(int direction)

  implicitWidth: Math.max(content.implicitWidth + Tokens.gap * 2, Tokens.barHeight)
  implicitHeight: parent ? parent.height : Tokens.barHeight
  color: mouse.containsMouse ? Tokens.ui : "transparent"
  Accessible.role: Accessible.Button
  Accessible.name: tip.split("\n")[0] || text
  Accessible.onPressAction: clicked(Qt.LeftButton)

  TextMetrics {
    id: room
    font: value.font
    text: "0".repeat(root.reserve)
  }

  Row {
    id: content
    x: root.reserve ? Tokens.gap : (parent.width - width) / 2
    height: parent.height
    spacing: Tokens.gapSmall

    ShellText {
      visible: root.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.icon
      font.pixelSize: Tokens.fontSizeName
      color: root.iconTone
    }

    Image {
      id: image
      visible: status === Image.Ready
      anchors.verticalCenter: parent.verticalCenter
      source: root.picture
      sourceSize: Qt.size(Tokens.iconSize * 2, Tokens.iconSize * 2)
      width: Tokens.iconSize
      height: Tokens.iconSize
      asynchronous: true
    }

    ShellText {
      objectName: "letter"
      visible: root.letter !== "" && (image.status === Image.Null || image.status === Image.Error)
      anchors.verticalCenter: parent.verticalCenter
      text: root.letter
      color: root.tone
    }

    ShellText {
      visible: root.label !== ""
      anchors.baseline: value.baseline
      text: root.label
      small: true
      color: root.alert ? root.tone : Tokens.tx2
    }

    Repeater {
      model: root.marks

      Row {
        id: one
        required property var modelData
        anchors.verticalCenter: parent?.verticalCenter
        spacing: Tokens.gapSmall
        rightPadding: Tokens.gapSmall

        Mark {
          anchors.verticalCenter: parent.verticalCenter
          size: Tokens.iconSize
          state: one.modelData.state
          tone: one.modelData.quiet ? Tokens.tx3 : Tokens.attention
          fresh: true
        }

        ShellText {
          anchors.verticalCenter: parent.verticalCenter
          text: one.modelData.count
          color: one.modelData.quiet ? Tokens.body : ({ needs: Tokens.attention, done: Tokens.success })[one.modelData.state] ?? Tokens.body
        }
      }
    }

    ShellText {
      id: value
      visible: root.text !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(root.reserve ? room.advanceWidth : 0, Math.min(implicitWidth, root.maximumTextWidth))
      text: root.text
      title: root.title
      font.weight: root.title || root.strong || root.alert ? Tokens.bold : Font.Normal
      color: root.tone
    }

    ShellText {
      id: about
      objectName: "note"
      visible: root.note !== ""
      anchors.baseline: value.baseline
      leftPadding: Tokens.gapTiny
      text: root.note
      small: true
      color: root.alert ? Tokens.attention : Tokens.tx2
    }
  }

  Rectangle {
    visible: root.active
    x: Tokens.gapSmall
    anchors.bottom: parent.bottom
    width: parent.width - x * 2
    height: Tokens.mark
    color: Tokens.accent
  }

  // On the other side, so an urgent window says so whatever its picture looks like.
  Rectangle {
    objectName: "alert"
    visible: root.alert && root.marked
    x: Tokens.gapSmall
    anchors.top: parent.top
    width: parent.width - x * 2
    height: Tokens.mark
    color: Tokens.attention
  }

  Timer {
    interval: Tokens.tipDelay
    running: mouse.containsMouse && !mouse.used && root.tip !== ""
    onTriggered: root.tipShown = true
  }

  ClickArea {
    id: mouse
    property int turned: 0
    property bool used: false // clicked: no name for it until the pointer comes back
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onExited: root.tipShown = used = false
    onChosen: (button) => {
      root.tipShown = false;
      used = true;
      root.clicked(button);
    }
    // Touchpads send many small steps; a wheel sends 120 per notch.
    onWheel: (event) => {
      if (!root.scrollable) { event.accepted = false; return; }
      turned += event.angleDelta.y;
      const steps = Math.trunc(turned / 120);
      turned -= steps * 120;
      for (let i = 0; i < Math.abs(steps); i++) root.scrolled(Math.sign(steps));
    }
  }
}
