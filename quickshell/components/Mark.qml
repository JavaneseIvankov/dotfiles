import QtQuick
import qs.components

// How something stands, told by its shape and not only by its colour: a filled "!" wants
// something, ▶ is running, two bars are a pause, ✓ is done.
Item {
  id: root

  property string state: "" // "needs", "working", "paused", "done"
  property bool fresh: false // done, and not seen yet
  property color tone: Tokens.attention // of the "!"
  property int size: Tokens.iconMedium

  implicitWidth: size
  implicitHeight: size

  Rectangle {
    visible: root.state === "needs"
    anchors.fill: parent
    radius: Tokens.radiusSmall
    color: root.tone
  }

  ShellText {
    anchors.centerIn: parent
    visible: !moving.active
    text: ({ needs: "!", working: "▶", paused: "\u{f03e4}", done: "✓" })[root.state] ?? ""
    small: true
    font.weight: root.state === "needs" ? Tokens.bold : Font.Normal
    color: root.state === "needs" ? Tokens.bg : root.state === "done" && root.fresh ? Tokens.success : Tokens.tx2
  }

  // Nine dots with a wave going through them.
  Loader {
    id: moving
    active: Tokens.dots && root.state === "working"
    anchors.centerIn: parent
    width: Tokens.dotPitch * 1.5
    height: width

    sourceComponent: Dots {
      id: nine
      readonly property bool watched: visible
      property bool counted: false
      tone: Tokens.tx
      dots: Array.from({ length: 9 }, (_, i) => {
        const far = (i % 3 + Math.floor(i / 3) - Wave.phase + 8) % 4;
        return { x: (i % 3 + 0.5) * width / 3, y: (Math.floor(i / 3) + 0.5) * height / 3, r: width / 6 * [1, 0.7, 0.4, 0.7][far], on: true };
      })

      function count(on) {
        if (on !== counted) Wave.watchers += on ? 1 : -1;
        counted = on;
      }

      onWatchedChanged: count(watched)
      Component.onCompleted: count(watched)
      Component.onDestruction: count(false)
    }
  }
}
