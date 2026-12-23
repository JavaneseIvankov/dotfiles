import QtQuick
import qs.components

// Text as the shell writes it: one font and three levels. A title names something, plain
// text is what it says, small text is about it. Never markup by accident.
Text {
  property bool title: false
  property bool small: false

  textFormat: Text.PlainText
  elide: Text.ElideRight
  color: title ? Tokens.tx : small ? Tokens.tx2 : Tokens.body
  font.family: Tokens.fontFamily
  font.pixelSize: title ? Tokens.fontSizeName : small ? Tokens.fontSizeSmall : Tokens.fontSize
  font.weight: title ? Tokens.bold : Font.Normal
}
