import QtQuick

// A list with one selected row, which it brings into view when the user chooses another.
// Rows that come, go or change places leave alone what is being read.
ListView {
  id: root

  required property var selection // itemIds, selectedIndex, focused, moved()
  readonly property var ids: selection?.itemIds ?? []
  property var shown: [] // the ids of the rows that are laid out: they follow a moment later
  property var held: null // [{ id, y }] from the top of the view, until the new rows are there
  property bool moved: false

  onIdsChanged: {
    const top = visible && !atYBeginning && !held ? indexAt(0, contentY) : -1;
    if (top >= 0) {
      held = shown.slice(top).map((id, i) => ({ id: id, y: (itemAtIndex(top + i)?.y ?? NaN) - contentY })).filter((row) => !isNaN(row.y));
    }
    shown = ids;
    Qt.callLater(root.settle);
  }

  function settle() {
    if (visible && (held || moved)) forceLayout();
    if (visible && held) putBack(held.find((row) => ids.indexOf(row.id) >= 0));
    held = null;
    if (moved && visible && selection?.focused && selection.selectedIndex >= 0) positionViewAtIndex(selection.selectedIndex, ListView.Contain);
    moved = false;
  }

  function putBack(row) {
    if (!row) return;
    const at = ids.indexOf(row.id);
    if (!itemAtIndex(at)) positionViewAtIndex(at, ListView.Beginning);
    const y = itemAtIndex(at)?.y ?? contentY + row.y;
    contentY = Math.max(originY, Math.min(originY + Math.max(0, contentHeight - height), y - row.y));
  }

  function reveal() {
    moved = true;
    Qt.callLater(root.settle);
  }

  clip: true
  boundsBehavior: Flickable.StopAtBounds
  currentIndex: -1

  Connections {
    target: root.selection
    function onMoved() { root.reveal(); }
    function onFocusedChanged() { root.reveal(); }
  }
}
