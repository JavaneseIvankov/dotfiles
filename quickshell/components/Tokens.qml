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
  readonly property int fontSize: 13
  readonly property int fontSizeSmall: 12

  readonly property int radius: 0
  readonly property int border: 1
  readonly property int gap: 8
  readonly property int rowHeight: 30
  readonly property int barHeight: 30
  readonly property int iconSize: 16
  readonly property int centerWidth: 640
  readonly property int sidebarWidth: 380

  // Motion only explains where something came from.
  readonly property int motionFast: 120
  readonly property int motionNormal: 170
}
