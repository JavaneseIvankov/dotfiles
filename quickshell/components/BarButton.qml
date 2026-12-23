import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One item in the bar: an icon, a picture or text, and what a click or scroll does.
Rectangle {
  id: root

  property string icon: ""
  property url picture: ""
  // Stands in for a picture that is missing or cannot be read.
  property string letter: ""
  property string text: ""
  property bool markup: false
  property string tip: ""
  property bool active: false
  property bool alert: false
  property bool scrollable: false
  property real maximumTextWidth: Infinity // what does not fit is cut off
  readonly property real textWidth: label.implicitWidth // without that
  property color tone: alert ? Tokens.attention : Tokens.tx
  // True after the pointer has rested here for a moment.
  property bool tipShown: false
  // Small red text is hard to read, and so is any colour on a hovered button: the
  // icon keeps the colour.
  readonly property color textTone: mouse.containsMouse || Qt.colorEqual(tone, Tokens.red) ? Tokens.tx : tone

  signal clicked(int button)
  signal scrolled(int direction)

  implicitWidth: Math.max(content.implicitWidth + Tokens.gap * 2, Tokens.barHeight)
  implicitHeight: parent ? parent.height : Tokens.barHeight
  color: mouse.containsMouse ? Tokens.ui : "transparent"
  Accessible.role: Accessible.Button
  Accessible.name: tip.split("\n")[0] || text
  Accessible.onPressAction: clicked(Qt.LeftButton)

  Row {
    id: content
    anchors.centerIn: parent
    spacing: Tokens.gapSmall

    ShellText {
      visible: root.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.icon
      color: root.alert || root.text === "" || Qt.colorEqual(root.tone, Tokens.red) ? root.tone : Tokens.tx2
    }

    Image {
      id: image
      visible: status === Image.Ready
      anchors.verticalCenter: parent.verticalCenter
      source: root.picture
      sourceSize: Qt.size(Tokens.iconSize, Tokens.iconSize)
      width: Tokens.iconSize
      height: Tokens.iconSize
      asynchronous: true
    }

    ShellText {
      objectName: "letter"
      visible: root.letter !== "" && (image.status === Image.Null || image.status === Image.Error)
      anchors.verticalCenter: parent.verticalCenter
      text: root.letter
      color: root.textTone
    }

    ShellText {
      id: label
      visible: root.text !== ""
      width: Math.min(implicitWidth, root.maximumTextWidth)
      anchors.verticalCenter: parent.verticalCenter
      text: root.text
      textFormat: root.markup ? Text.StyledText : Text.PlainText
      color: root.textTone
    }
  }

  Rectangle {
    visible: root.active
    anchors.bottom: parent.bottom
    width: parent.width
    height: Tokens.mark
    color: Tokens.accent
  }

  // On the other side, so an urgent window says so whatever its picture looks like.
  Rectangle {
    objectName: "alert"
    visible: root.alert
    anchors.top: parent.top
    width: parent.width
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
