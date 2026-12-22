import QtQuick
import qs.components
import qs.utils 1.0 as Utils

pragma ComponentBehavior: Bound

// One notification. Left click does what the app offers, middle or right click and
// the × close it. `row` stands for several when its count is above one.
Rectangle {
  id: root

  required property var row
  required property real now
  property bool selected: false
  readonly property var item: row.item
  readonly property bool hovered: hover.hovered

  signal activated()
  signal dismissed()
  signal pressed(int index)

  implicitHeight: (item ? content.height : Tokens.rowHeight - Tokens.gap * 2) + Tokens.gap * 2
  color: selected || hovered ? Tokens.ui : "transparent"

  component Line: Text {
    width: parent.width
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSizeSmall
  }

  HoverHandler { id: hover }

  Rectangle {
    visible: root.selected || root.item?.urgency === Utils.Notices.CRITICAL
    width: 2
    height: parent.height
    color: root.selected ? Tokens.accent : Tokens.red
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: (event) => event.button === Qt.LeftButton ? root.activated() : root.dismissed()
  }

  // The name of an opened app, above its notifications.
  Line {
    visible: !root.item
    x: Tokens.gap + 2
    width: parent.width - x * 2
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    text: `${root.row.app}  ${root.row.count}  ‹ less`
  }

  Image {
    id: picture
    visible: status === Image.Ready
    x: Tokens.gap + 2
    y: Tokens.gap + 2
    width: visible ? 32 : 0
    height: 32
    sourceSize: Qt.size(64, 64)
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    source: root.item?.icon ?? ""
  }

  Column {
    id: content
    visible: !!root.item
    anchors.left: picture.visible ? picture.right : parent.left
    anchors.leftMargin: Tokens.gap + 2
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap + 2
    y: Tokens.gap
    spacing: 3

    Item {
      width: parent.width
      height: summary.height

      Line {
        id: summary
        objectName: "summary"
        width: parent.width - Math.max(age.width, close.width) - Tokens.gap
        text: root.item?.summary ?? ""
        color: Tokens.tx
        font.pixelSize: Tokens.fontSize
      }

      Line {
        id: age
        visible: !root.hovered
        width: implicitWidth
        anchors.right: parent.right
        text: Utils.Notices.ago(root.item?.time ?? 0, root.now)
      }

      TextButton {
        id: close
        objectName: "close"
        visible: root.hovered
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: 20
        text: "×"
        onClicked: root.dismissed()
      }
    }

    Line {
      visible: text !== ""
      objectName: "body"
      text: root.item?.body ?? ""
      textFormat: Text.StyledText
      wrapMode: Text.Wrap
      maximumLineCount: 5
      color: Tokens.tx
    }

    Image {
      visible: status === Image.Ready
      width: Math.min(200, parent.width)
      height: 100
      fillMode: Image.PreserveAspectFit
      horizontalAlignment: Image.AlignLeft
      sourceSize: Qt.size(400, 200)
      asynchronous: true
      source: root.item?.picture ?? ""
    }

    Rectangle {
      visible: (root.item?.progress ?? -1) >= 0
      width: parent.width
      height: 4
      color: Tokens.ui3
      Rectangle {
        height: parent.height
        width: parent.width * Math.max(0, Math.min(100, root.item?.progress ?? 0)) / 100
        color: Tokens.accent
      }
    }

    Line {
      text: root.item ? root.item.app + (root.row.count > 1 ? `  +${root.row.count - 1} more` : "") : ""
    }

    Flow {
      visible: buttons.count > 0
      width: parent.width
      spacing: Tokens.gap / 2

      Repeater {
        id: buttons
        model: !root.item || root.row.count > 1 ? [] : (root.item.code ? [`copy ${root.item.code}`] : []).concat(root.item.buttons.map((action) => action.text))

        TextButton {
          required property string modelData
          required property int index
          objectName: `button-${index}`
          implicitHeight: 24
          border.width: Tokens.border
          border.color: Tokens.ui3
          text: modelData
          onClicked: root.pressed(index)
        }
      }
    }
  }
}
