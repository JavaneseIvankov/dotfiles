import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// Time as a length. The whole width is always two hours, so the same distance is always the
// same time. What was chosen is a line that grows; a pause is a row of dots, one for each
// minute. Past the limit it becomes thicker and orange.
Item {
  id: root

  property int minutes: 0 // so far
  property int limit: 0 // 0: none
  property bool chosen: true
  readonly property int whole: 120
  readonly property real step: width / whole
  readonly property int lap: Math.floor(minutes / whole)
  readonly property int here: minutes % whole
  readonly property int mark: limit > lap * whole && limit <= (lap + 1) * whole ? limit - lap * whole : -1
  readonly property int passed: limit > 0 && limit <= lap * whole ? 0 : mark >= 0 ? mark : whole // where over begins
  implicitHeight: Tokens.timeHeight

  // Half an hour each.
  Repeater {
    model: Tokens.dots ? 0 : 4
    Rectangle {
      required property int index
      x: index * root.width / 4
      width: root.width / 4 - (index < 3 ? Tokens.gapTiny : 0)
      height: root.height
      color: root.chosen && root.lap > 0 ? Tokens.ui3 : Tokens.ui
    }
  }

  Rectangle {
    visible: root.chosen && !Tokens.dots
    width: Math.min(root.here, root.passed) * root.step
    height: root.height
    color: Tokens.tx2
  }

  Rectangle {
    visible: root.chosen && !Tokens.dots && root.here > root.passed
    x: root.passed * root.step
    width: (root.here - root.passed) * root.step
    anchors.bottom: parent.bottom
    height: root.height * 2
    color: Tokens.attention
  }

  Repeater {
    model: root.chosen || Tokens.dots ? 0 : root.here
    Rectangle {
      required property int index
      x: index * root.step
      width: root.height
      height: root.height
      color: Tokens.tx3
    }
  }

  // In dots: so close that they are a line for what was chosen, small ones for a pause, and
  // large ones past the limit.
  Loader {
    active: Tokens.dots
    anchors.fill: parent

    sourceComponent: Item {
      Dots {
        anchors.fill: parent
        tone: Tokens.tx2
        off: Tokens.ui3
        dots: root.row(0, root.whole, 2, (minute) => minute < Math.min(root.here, root.passed), root.chosen ? 0.5 : 0.28)
      }
      Dots {
        visible: root.chosen && root.here > root.passed
        y: -root.height / 2
        width: parent.width
        height: root.height * 1.5
        tone: Tokens.attention
        dots: root.chosen && root.here > root.passed ? root.row(root.passed, root.here, 1, () => true, 0.7) : []
      }
    }
  }

  // Dots from one minute to another, `each` for a minute; `size` is the radius of one that
  // counts, as part of the height.
  function row(from, to, each, counts, size) {
    const out = [];
    for (let i = from * each; i < to * each; i++) {
      const on = counts(i / each);
      out.push({ x: (i + 0.5) * step / each, y: height / 2, r: height * (on ? size : 0.18), on: on });
    }
    return out;
  }

  // Where the limit is: taller than the line, so that it is seen coming.
  Rectangle {
    visible: root.chosen && root.mark >= 0
    x: Math.min(root.width - width, root.mark * root.step - width / 2)
    anchors.bottom: parent.bottom
    width: Tokens.trackHeight
    height: Tokens.trackHeight * 3
    color: root.here > root.passed ? Tokens.attention : Tokens.tx
  }
}
