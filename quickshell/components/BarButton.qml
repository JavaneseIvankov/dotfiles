import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One item in the bar: an icon, a picture or text, and what a click or scroll does.
Rectangle {
  id: root

  property string icon: ""
  property url picture: ""
  property string text: ""
  property bool markup: false
  property string tip: ""
  property bool active: false
  property bool alert: false
  property color tone: alert ? Tokens.attention : Tokens.tx
  // True after the pointer has rested here for a moment.
  property bool tipShown: false

  signal clicked(int button)
  signal scrolled(int direction)

  implicitWidth: Math.max(content.implicitWidth + Tokens.gap * 2, Tokens.barHeight)
  implicitHeight: parent ? parent.height : Tokens.barHeight
  color: mouse.containsMouse ? Tokens.ui2 : "transparent"

  Row {
    id: content
    anchors.centerIn: parent
    spacing: 6

    Text {
      visible: root.icon !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.icon
      textFormat: Text.PlainText
      color: root.alert || root.text === "" ? root.tone : Tokens.tx2
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }

    Image {
      visible: status === Image.Ready
      anchors.verticalCenter: parent.verticalCenter
      source: root.picture
      sourceSize: Qt.size(Tokens.iconSize, Tokens.iconSize)
      width: Tokens.iconSize
      height: Tokens.iconSize
      asynchronous: true
    }

    Text {
      visible: root.text !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: root.text
      textFormat: root.markup ? Text.StyledText : Text.PlainText
      color: root.tone
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }
  }

  Rectangle {
    visible: root.active
    anchors.bottom: parent.bottom
    width: parent.width
    height: 2
    color: Tokens.accent
  }

  Timer {
    interval: 500
    running: mouse.containsMouse && root.tip !== ""
    onTriggered: root.tipShown = true
  }

  MouseArea {
    id: mouse
    property int turned: 0
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onExited: root.tipShown = false
    onClicked: (event) => {
      root.tipShown = false;
      root.clicked(event.button);
    }
    // Touchpads send many small steps; a wheel sends 120 per notch.
    onWheel: (event) => {
      turned += event.angleDelta.y;
      const steps = Math.trunc(turned / 120);
      turned -= steps * 120;
      for (let i = 0; i < Math.abs(steps); i++) root.scrolled(Math.sign(steps));
    }
  }
}
