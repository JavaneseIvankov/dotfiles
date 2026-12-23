import QtQuick

// A MouseArea for clicks. When the sidebar has the keyboard, pressing a button
// elsewhere takes it away, and Qt then drops the click that did it. It still counts.
// (A list that starts to scroll also cancels a press; that one does not.)
MouseArea {
  id: root

  property int held: Qt.NoButton
  property bool hadKeyboard: false
  signal chosen(int button)

  cursorShape: Qt.PointingHandCursor
  onPressed: (event) => {
    held = event.button;
    hadKeyboard = Application.state === Qt.ApplicationActive;
  }
  onCanceled: if (hadKeyboard && Application.state !== Qt.ApplicationActive) chosen(held)
  onClicked: (event) => chosen(event.button)
}
