import QtQuick
import qs.components

// Where a longer list is, at its right edge. Only shows; the list does the scrolling.
Rectangle {
  required property ListView list

  visible: list.visible && list.contentHeight > list.height
  anchors.right: list.right
  y: list.y + (list.contentY - list.originY) / Math.max(1, list.contentHeight) * list.height
  width: Tokens.mark
  height: Math.max(Tokens.gap, list.height / Math.max(1, list.contentHeight) * list.height)
  color: Tokens.tx2
}
