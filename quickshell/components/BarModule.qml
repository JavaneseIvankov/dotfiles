import QtQuick

// One bar module. Mirrors waybar's ".module" class in waybar/style.css:
//   padding 0 5px, margin-bottom 4px, background rgba(0,0,0,0.5).
Rectangle {
  id: root

  property alias text: label.text
  property color moduleColor: Qt.rgba(0, 0, 0, 0.5)
  property color textColor: "white"
  property int fontSize: 13
  property string fontFamily: "JetBrainsMono Nerd Font"
  // waybar truncates long module text; 0 means unlimited.
  property real maxTextWidth: 0

  color: moduleColor
  radius: 0
  // bar height 30 minus the 4px bottom margin.
  implicitHeight: 26
  implicitWidth: label.width + 10

  Text {
    id: label
    anchors.centerIn: parent
    color: root.textColor
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    renderType: Text.NativeRendering
    elide: Text.ElideRight
    width: root.maxTextWidth > 0
      ? Math.min(implicitWidth, root.maxTextWidth)
      : implicitWidth
  }
}
