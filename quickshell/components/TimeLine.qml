import QtQuick
import qs.components

// Time as a length: one thin line, whose whole width is always two hours, so the same
// distance is always the same time. A mark stands where it should end, and from there on it
// is orange. A pause is a fainter hair line, so that both can be told apart without reading.
Item {
  id: root

  property int minutes: 0 // so far
  property int limit: 0 // 0: none
  property bool chosen: true // false: a pause
  readonly property int whole: 120
  readonly property real step: width / whole
  readonly property int lap: Math.floor(minutes / whole)
  readonly property int here: minutes % whole
  readonly property int mark: limit > lap * whole && limit <= (lap + 1) * whole ? limit - lap * whole : -1
  readonly property int passed: limit > 0 && limit <= lap * whole ? 0 : mark >= 0 ? mark : whole // where over begins
  implicitHeight: Tokens.timeHeight

  // Two hours are over, and it begins again.
  Rectangle {
    objectName: "lap"
    visible: root.lap > 0
    width: parent.width
    height: Tokens.border
    color: Tokens.ui3
  }

  Rectangle {
    objectName: "line"
    width: Math.min(root.here, root.chosen ? root.passed : root.whole) * root.step
    height: root.chosen ? parent.height : Tokens.border
    color: root.chosen ? Tokens.tx2 : Tokens.tx3
  }

  Rectangle {
    objectName: "over"
    visible: root.chosen && root.here > root.passed
    x: root.passed * root.step
    width: (root.here - root.passed) * root.step
    height: parent.height
    color: Tokens.attention
  }

  // Taller than the line, so that it is seen coming.
  Rectangle {
    objectName: "mark"
    visible: root.mark >= 0
    x: Math.min(root.width - width, root.mark * root.step - width / 2)
    anchors.bottom: parent.bottom
    width: Tokens.mark
    height: Tokens.trackHeight * 2
    color: root.minutes >= root.limit ? Tokens.attention : Tokens.tx2
  }
}
