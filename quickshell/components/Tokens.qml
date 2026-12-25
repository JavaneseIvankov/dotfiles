pragma Singleton

import QtQuick

// Every colour, size and duration the shell uses. Surfaces read these; they never
// hard-code a value. Colours mirror waybar/flexoki.css, which swaync shares
// (tests/tokens.test.mjs fails when they drift). A theme replaces some of them.
QtObject {
  id: root

  property var theme: ({}) // checked by utils/Theme.js; shell.qml sets it

  // A colour, or the name of one of the hues below.
  function meaning(name: string, own: color): color {
    const given = theme[name];
    return given === undefined ? own : given[0] === "#" ? given : root[given];
  }

  function blend(one: color, other: color, part: real): color {
    return Qt.rgba(one.r * part + other.r * (1 - part), one.g * part + other.g * (1 - part), one.b * part + other.b * (1 - part), 1);
  }

  function scaled(size: int): int {
    return Math.round(size * fontSize / 15);
  }

  readonly property color bg: theme.bg ?? "#100F0F"
  readonly property color bg2: theme.bg2 ?? "#1C1B1A"
  readonly property color ui: theme.ui ?? "#252524"
  readonly property color ui2: theme.ui2 ?? "#343332"
  readonly property color ui3: theme.ui3 ?? "#403E3D"
  readonly property color tx: theme.tx ?? "#E6E4D9"
  readonly property color tx2: theme.tx2 ?? "#9F9D96"
  readonly property color tx3: theme.tx3 ?? "#6F6E69"
  readonly property color red: theme.red ?? "#E8705F"
  readonly property color orange: theme.orange ?? "#EC8B49"
  readonly property color yellow: theme.yellow ?? "#D0A215"
  readonly property color green: theme.green ?? "#A0AF54"
  readonly property color cyan: theme.cyan ?? "#3AA99F"
  readonly property color blue: theme.blue ?? "#4385BE"
  readonly property color purple: theme.purple ?? "#8B7EC8"
  readonly property color magenta: theme.magenta ?? "#CE5D97"

  // Names stand out in tx, what they say is in body, and tx2 is for the small print.
  readonly property color body: meaning("body", blend(tx, tx2, 0.35))

  // Meaning, not hue: use these for state. Blue is where you are, orange and red want
  // something; nothing else is coloured.
  readonly property color accent: meaning("accent", blue)
  readonly property color attention: meaning("attention", orange)
  readonly property color recording: meaning("recording", red)
  readonly property color success: meaning("success", green)

  readonly property string fontFamily: theme.fontFamily ?? "JetBrainsMono Nerd Font"
  readonly property int fontSize: theme.fontSize ?? 15
  readonly property int fontSizeName: theme.fontSizeName ?? fontSize + 2 // names and titles, bold
  readonly property int fontSizeSmall: theme.fontSizeSmall ?? fontSize - 2 // when, where, which key
  readonly property int bold: 600

  // Of a panel, and of what is inside one. Rows that reach from edge to edge stay straight.
  readonly property int radius: theme.radius ?? 0
  readonly property int radiusSmall: theme.radiusSmall ?? Math.round(radius / 2)
  readonly property int border: theme.border ?? 1
  readonly property int mark: theme.mark ?? 2 // the line that says "selected", "active" or "urgent"
  readonly property int gapTiny: theme.gapTiny ?? 4
  readonly property int gapSmall: theme.gapSmall ?? 6
  readonly property int gap: theme.gap ?? 8
  readonly property int trackHeight: theme.trackHeight ?? 3
  readonly property real backdrop: theme.backdrop ?? 0.45
  readonly property real aside: 0.4 // how much is left of what does not matter now
  // "dots": levels are counted in dots, and marks, shadows and empty places are printed
  // with them. The picture is shown where the Waiting tab has room.
  readonly property bool dots: (theme.texture ?? "plain") === "dots"
  readonly property int dotPitch: scaled(10)
  readonly property string picture: theme.picture ?? ""
  readonly property var pictureArea: theme.pictureArea ?? [0, 0, 1, 1]
  // Space separates, not lines. Marks and icons stand at the margin, all text at one edge.
  readonly property int margin: theme.margin ?? 24
  readonly property int textEdge: margin + iconMedium + gap
  readonly property int cardPadding: gapSmall * 2
  // These hold text or stand beside it, and grow with it.
  readonly property int rowHeight: Math.max(theme.rowHeight ?? scaled(40), Math.ceil(fontSize * 1.6)) // one of several to choose
  readonly property int controlHeight: Math.max(24, rowHeight - 4)
  readonly property int headHeight: scaled(56)
  readonly property int footHeight: scaled(44)
  readonly property int barHeight: Math.max(theme.barHeight ?? scaled(32), Math.ceil(fontSize * 1.6))
  readonly property int timeHeight: mark // the line below the bar
  readonly property int buttonHeight: Math.max(24, scaled(26)) // nothing to click is smaller than 24
  readonly property int iconSize: scaled(18)
  readonly property int iconMedium: scaled(20)
  readonly property int centerWidth: theme.centerWidth ?? scaled(736) + (gap - 8) * 10 // two columns with five gaps each
  readonly property int calendarWidth: scaled(380)
  readonly property int passwordWidth: scaled(520)
  readonly property int sidebarWidth: theme.sidebarWidth ?? scaled(380)
  readonly property int barSideWidth: scaled(700) // left of the clock at most, when there are many windows
  readonly property int valueWidth: scaled(66) // "100%", "muted"
  readonly property int noticeNameWidth: scaled(220)
  readonly property int pictureWidth: 200
  readonly property int pictureHeight: 100
  readonly property int previewWidth: 360
  readonly property int previewHeight: 260

  // Motion only explains where something came from. None at all with
  // SHELL_REDUCED_MOTION=1 (shell.qml passes it on).
  property bool reducedMotion: false
  readonly property int tipDelay: 500
  readonly property int blurDelay: 50
  readonly property int screenDelay: 300 // until a window is made again whose screen went away
  readonly property int warmDelay: 400 // between the windows that are made in advance
  readonly property int hiddenTime: 1500 // longer than what waits for a window to be gone
  readonly property int waveStep: reducedMotion || theme.motion === 0 ? 0 : 700 // each step draws the bar again
  readonly property int motionNormal: reducedMotion ? 0 : theme.motion ?? 90
}
