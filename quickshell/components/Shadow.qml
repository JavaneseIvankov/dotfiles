import QtQuick
import qs.components
import qs.utils as Utils

// The dotted shadow of a panel with this size, for behind it; only in a theme of dots.
// Two strips, one at the right and one below: a single picture as large as the panel is
// nearly empty, and painting it took longer than opening the panel. Another height only
// moves them.
Loader {
  id: root

  active: Tokens.dots

  sourceComponent: Item {
    id: shadow
    readonly property int pitch: Tokens.dotPitch / 2
    readonly property int edge: Tokens.gap + pitch
    property int tallest: 0
    onHeightChanged: tallest = Math.max(tallest, height)

    Item {
      x: Tokens.gap
      y: Tokens.gap
      width: parent.width
      height: parent.height
      clip: true

      Dots {
        x: parent.width - width
        width: shadow.edge
        height: shadow.tallest
        dots: Utils.Dots.shade(x, width, height, shadow.pitch)
        tone: Tokens.tx3
      }

      Dots {
        readonly property real period: Utils.Dots.period(shadow.pitch)
        y: Math.round(Math.floor((parent.height - shadow.edge) / period) * period)
        width: parent.width - shadow.edge
        height: shadow.edge + Math.ceil(period)
        dots: Utils.Dots.shade(0, width, height, shadow.pitch)
        tone: Tokens.tx3
      }
    }
  }
}
