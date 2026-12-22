import QtQuick

// A list with one selected row, which it brings into view when the user chooses another.
// Not when rows come, go or join: that must not take away what is being read.
ListView {
  id: root

  required property var selection // focused, selectedIndex, moved()

  function reveal() {
    if (!visible || !selection || !selection.focused || selection.selectedIndex < 0) return;
    forceLayout();
    positionViewAtIndex(selection.selectedIndex, ListView.Contain);
  }

  clip: true
  boundsBehavior: Flickable.StopAtBounds
  currentIndex: -1

  Connections {
    target: root.selection
    // Later: the rows arrive after the ids.
    function onMoved() { Qt.callLater(root.reveal); }
    function onFocusedChanged() { Qt.callLater(root.reveal); }
  }
}
