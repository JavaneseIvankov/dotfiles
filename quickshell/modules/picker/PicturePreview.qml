import QtQuick
import qs.components

// The selected picture, large.
Rectangle {
  property alias source: image.source

  color: Tokens.bg
  radius: Tokens.radius
  border.width: Tokens.border
  border.color: Tokens.ui3

  Image {
    id: image
    anchors.fill: parent
    anchors.margins: Tokens.gap
    asynchronous: true
    fillMode: Image.PreserveAspectFit
    sourceSize: Qt.size(Tokens.previewWidth * 2, Tokens.previewHeight * 2)
  }
}
