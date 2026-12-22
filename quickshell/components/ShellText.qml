import QtQuick
import qs.components

// Text as the shell writes it: one font, two sizes, never markup by accident.
Text {
  property bool small: false

  textFormat: Text.PlainText
  elide: Text.ElideRight
  color: Tokens.tx
  font.family: Tokens.fontFamily
  font.pixelSize: small ? Tokens.fontSizeSmall : Tokens.fontSize
}
