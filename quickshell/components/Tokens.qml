pragma Singleton

import QtQuick

// Every colour, size and duration the shell uses. Surfaces read these; they never
// hard-code a value. Colours mirror waybar/flexoki.css, which swaync shares
// (tests/tokens.test.mjs fails when they drift).
QtObject {
  readonly property color bg: "#100F0F"
  readonly property color bg2: "#1C1B1A"
  readonly property color ui: "#252524"
  readonly property color ui2: "#343332"
  readonly property color ui3: "#403E3D"
  readonly property color tx: "#CECDC3"
  readonly property color tx2: "#87857F"
  readonly property color tx3: "#575653"
  readonly property color red: "#D14D41"
  readonly property color orange: "#DA702C"
  readonly property color yellow: "#D0A215"
  readonly property color green: "#879A39"
  readonly property color cyan: "#3AA99F"
  readonly property color blue: "#4385BE"
  readonly property color purple: "#8B7EC8"
  readonly property color magenta: "#CE5D97"

  // Meaning, not hue: use these for state.
  readonly property color accent: blue
  readonly property color attention: orange
  readonly property color recording: red
  readonly property color success: green

  readonly property string fontFamily: "JetBrainsMono Nerd Font"
  readonly property int fontSize: 15
  readonly property int fontSizeSmall: 13

  readonly property int radius: 0
  readonly property int border: 1
  readonly property int mark: 2 // the line that says "selected", "active" or "urgent"
  readonly property int gapTiny: 4
  readonly property int gapSmall: 6
  readonly property int gap: 8
  readonly property int rowHeight: 30
  readonly property int barHeight: 30
  readonly property int buttonHeight: 26 // nothing to click is smaller than 24
  readonly property int trackHeight: 4
  readonly property int dotSize: 8
  readonly property int iconSize: 16
  readonly property int iconMedium: 20
  readonly property int iconLarge: 32
  readonly property int centerWidth: 640
  readonly property int calendarWidth: 330
  readonly property int sidebarWidth: 380
  readonly property int barSideWidth: 700 // left of the clock at most, when there are many windows
  readonly property int noticeNameWidth: 220
  readonly property int pictureWidth: 200
  readonly property int pictureHeight: 100
  readonly property int previewWidth: 360
  readonly property int previewHeight: 260
  readonly property real backdrop: 0.45

  // Motion only explains where something came from. None at all with
  // SHELL_REDUCED_MOTION=1 (shell.qml passes it on).
  property bool reducedMotion: false
  readonly property int tipDelay: 500
  readonly property int blurDelay: 50
  readonly property int leaderDelay: 30 // so that the keyboard is there first
  readonly property int motionNormal: reducedMotion ? 0 : 170
}
