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

  function scaled(size: int): int {
    return Math.round(size * fontSize / 15);
  }

  readonly property color bg: theme.bg ?? "#100F0F"
  readonly property color bg2: theme.bg2 ?? "#1C1B1A"
  readonly property color ui: theme.ui ?? "#252524"
  readonly property color ui2: theme.ui2 ?? "#343332"
  readonly property color ui3: theme.ui3 ?? "#403E3D"
  readonly property color tx: theme.tx ?? "#CECDC3"
  readonly property color tx2: theme.tx2 ?? "#87857F"
  readonly property color tx3: theme.tx3 ?? "#575653"
  readonly property color red: theme.red ?? "#D14D41"
  readonly property color orange: theme.orange ?? "#DA702C"
  readonly property color yellow: theme.yellow ?? "#D0A215"
  readonly property color green: theme.green ?? "#879A39"
  readonly property color cyan: theme.cyan ?? "#3AA99F"
  readonly property color blue: theme.blue ?? "#4385BE"
  readonly property color purple: theme.purple ?? "#8B7EC8"
  readonly property color magenta: theme.magenta ?? "#CE5D97"

  // Meaning, not hue: use these for state.
  readonly property color accent: meaning("accent", blue)
  readonly property color attention: meaning("attention", orange)
  readonly property color recording: meaning("recording", red)
  readonly property color success: meaning("success", green)

  readonly property string fontFamily: theme.fontFamily ?? "JetBrainsMono Nerd Font"
  readonly property int fontSize: theme.fontSize ?? 15
  readonly property int fontSizeSmall: theme.fontSizeSmall ?? fontSize - 2

  // Of a panel, and of what is inside one. Rows that reach from edge to edge stay straight.
  readonly property int radius: theme.radius ?? 0
  readonly property int radiusSmall: theme.radiusSmall ?? Math.round(radius / 2)
  readonly property int border: theme.border ?? 1
  readonly property int mark: theme.mark ?? 2 // the line that says "selected", "active" or "urgent"
  readonly property int gapTiny: theme.gapTiny ?? 4
  readonly property int gapSmall: theme.gapSmall ?? 6
  readonly property int gap: theme.gap ?? 8
  readonly property int trackHeight: theme.trackHeight ?? 4
  readonly property real backdrop: theme.backdrop ?? 0.45
  // These hold text or stand beside it, and grow with it.
  readonly property int rowHeight: Math.max(theme.rowHeight ?? scaled(30), Math.ceil(fontSize * 1.6))
  readonly property int barHeight: Math.max(theme.barHeight ?? scaled(30), Math.ceil(fontSize * 1.6))
  readonly property int buttonHeight: Math.max(24, rowHeight - 4) // nothing to click is smaller than 24
  readonly property int dotSize: scaled(8)
  readonly property int iconSize: scaled(16)
  readonly property int iconMedium: scaled(20)
  readonly property int iconLarge: scaled(32)
  readonly property int centerWidth: theme.centerWidth ?? scaled(640) + (gap - 8) * 10 // two columns with five gaps each
  readonly property int calendarWidth: scaled(330)
  readonly property int sidebarWidth: theme.sidebarWidth ?? scaled(380)
  readonly property int barSideWidth: scaled(700) // left of the clock at most, when there are many windows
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
  readonly property int leaderDelay: 30 // so that the keyboard is there first
  readonly property int motionNormal: reducedMotion ? 0 : theme.motion ?? 90
}
