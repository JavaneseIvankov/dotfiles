import QtQuick

// A list with one selected row, which it keeps in view. Only when the selection itself
// changes: a row that arrives above it must not take away what is being read.
ListView {
  id: root

  required property var selection // focused, selectedId, selectedIndex

  function reveal() {
    if (!selection || !selection.focused || selection.selectedIndex < 0) return;
    forceLayout();
    positionViewAtIndex(selection.selectedIndex, ListView.Contain);
  }

  clip: true
  boundsBehavior: Flickable.StopAtBounds
  currentIndex: -1

  Connections {
    target: root.selection
    // Later: the rows arrive after the ids.
    function onSelectedIdChanged() { Qt.callLater(root.reveal); }
    function onFocusedChanged() { Qt.callLater(root.reveal); }
  }
}
