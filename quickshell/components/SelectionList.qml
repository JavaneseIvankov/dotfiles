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
  // Where the list went for the chosen row, which was only just made and may still grow.
  // It is no longer about that row when something else has scrolled since.
  property real placed: NaN

  onIdsChanged: {
    const top = visible && !atYBeginning && !held ? indexAt(0, contentY) : -1;
    if (top >= 0) {
      held = shown.slice(top).map((id, i) => ({ id: id, y: (itemAtIndex(top + i)?.y ?? NaN) - contentY })).filter((row) => !isNaN(row.y));
    }
    shown = ids;
    placed = NaN;
    Qt.callLater(root.settle);
  }

  function settle() {
    if (visible && (held || moved)) forceLayout();
    if (visible && held) putBack(held.find((row) => ids.indexOf(row.id) >= 0));
    held = null;
    if (moved && visible) {
      placed = contentY;
      contain();
    }
    moved = false;
  }

  // Rows that belong together: all of them if they fit, else from the first one on.
  function show(first, last) {
    Qt.callLater(() => {
      forceLayout();
      [last, first].forEach((id) => positionViewAtIndex(Math.max(0, ids.indexOf(id)), ListView.Contain));
    });
  }

  function contain() {
    if (contentY !== placed || !selection?.focused || selection.selectedIndex < 0) return;
    positionViewAtIndex(selection.selectedIndex, ListView.Contain);
    placed = contentY;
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
  onContentHeightChanged: if (!isNaN(placed)) Qt.callLater(root.contain)

  Connections {
    target: root.selection
    function onMoved() { root.reveal(); }
    function onFocusedChanged() { root.reveal(); }
  }
}
