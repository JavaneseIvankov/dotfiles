import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One notification. Left click does what the app offers, middle or right click and
// the × close it. `row` stands for several when its count is above one.
Rectangle {
  id: root

  required property var row
  required property real now
  property bool selected: false
  property bool expanded: false // all of a long text
  property bool brief: false // only the start of a text, and no picture
  readonly property var item: row.item
  readonly property bool hovered: hover.hovered
  readonly property bool lit: selected || hovered
  readonly property bool expandable: !brief && body.visible && (body.truncated || expanded)
  readonly property bool critical: item?.urgency === Utils.Notices.CRITICAL
  readonly property color noteColor: lit ? Tokens.tx : Tokens.tx2

  signal activated()
  signal dismissed()
  signal pressed(int index)
  signal expandToggled()

  implicitHeight: item ? content.height + Tokens.gap * 2 : Tokens.rowHeight
  color: lit ? Tokens.ui : "transparent"
  Accessible.role: Accessible.ListItem
  Accessible.name: item ? `${item.app}: ${item.summary}` : `${row.app}, ${row.count}`
  Accessible.description: body.text
  Accessible.selected: selected
  Accessible.onPressAction: activated()

  HoverHandler { id: hover }

  Rectangle {
    objectName: "selection"
    visible: root.selected
    width: Tokens.mark
    height: parent.height
    color: Tokens.accent
  }

  Rectangle {
    objectName: "critical"
    visible: root.critical
    x: Tokens.mark
    width: Tokens.mark * 2
    y: root.radius
    height: parent.height - root.radius * 2
    color: Tokens.red
  }

  ClickArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onChosen: (button) => button === Qt.LeftButton ? root.activated() : root.dismissed()
  }

  // The name of an opened app, above its notifications.
  ShellText {
    visible: !root.item
    x: Tokens.gap + Tokens.mark
    width: parent.width - x * 2
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    text: `${root.row.app}  ${root.row.count}  ‹ less`
    small: true
    color: root.noteColor
  }

  Image {
    id: picture
    visible: status === Image.Ready
    x: Tokens.gap + Tokens.mark
    y: Tokens.gap + Tokens.mark
    width: visible ? Tokens.iconLarge : 0
    height: Tokens.iconLarge
    sourceSize: Qt.size(Tokens.iconLarge * 2, Tokens.iconLarge * 2)
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    source: root.item?.icon ?? ""
  }

  Column {
    id: content
    visible: !!root.item
    anchors.left: picture.visible ? picture.right : parent.left
    anchors.leftMargin: Tokens.gap + Tokens.mark
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap + Tokens.mark
    y: Tokens.gap
    spacing: Tokens.mark

    Item {
      width: parent.width
      height: summary.height

      ShellText {
        id: summary
        objectName: "summary"
        width: parent.width - Math.max(age.width, close.width) - Tokens.gap
        text: root.item?.summary ?? ""
      }

      ShellText {
        id: age
        visible: !root.hovered
        anchors.right: parent.right
        anchors.baseline: summary.baseline
        text: Utils.Notices.ago(root.item?.time ?? 0, root.now)
        small: true
        color: root.noteColor
      }
    }

    ShellText {
      id: body
      visible: text !== ""
      objectName: "body"
      width: parent.width
      text: root.item?.body ?? ""
      textFormat: Text.StyledText
      wrapMode: Text.Wrap
      maximumLineCount: root.brief ? 2 : root.expanded ? 1000 : 5
      small: true
    }

    TextButton {
      objectName: "expand"
      visible: root.expandable
      small: true
      strong: root.lit
      implicitHeight: Tokens.buttonHeight
      text: (root.selected ? "space " : "") + (root.expanded ? "less" : "more")
      onClicked: root.expandToggled()
    }

    Image {
      visible: status === Image.Ready
      width: Math.min(Tokens.pictureWidth, parent.width)
      height: Tokens.pictureHeight
      fillMode: Image.PreserveAspectFit
      horizontalAlignment: Image.AlignLeft
      sourceSize: Qt.size(Tokens.pictureWidth * 2, Tokens.pictureHeight * 2)
      asynchronous: true
      source: root.brief ? "" : root.item?.picture ?? ""
    }

    Rectangle {
      visible: (root.item?.progress ?? -1) >= 0
      width: parent.width
      height: Tokens.trackHeight
      radius: Math.min(Tokens.radiusSmall, height / 2)
      color: Tokens.ui3
      Rectangle {
        height: parent.height
        width: parent.width * Math.max(0, Math.min(100, root.item?.progress ?? 0)) / 100
        radius: parent.radius
        color: Tokens.accent
      }
    }

    ShellText {
      objectName: "app"
      width: parent.width
      text: root.item ? (root.critical ? "critical · " : "") + root.item.app + (root.row.count > 1 ? `  +${root.row.count - 1} more` : "") : ""
      small: true
      color: root.noteColor
    }

    Flow {
      visible: buttons.count > 0
      width: parent.width
      spacing: Tokens.gapTiny

      Repeater {
        id: buttons
        model: !root.item || root.row.count > 1 ? [] : (root.item.code ? [`copy ${root.item.code}`] : []).concat(root.item.buttons.map((action) => action.text))

        TextButton {
          required property string modelData
          required property int index
          objectName: `button-${index}`
          small: true
          strong: root.lit
          // The number works on the selected one only.
          text: (root.selected && index < 9 ? `${index + 1} ` : "") + modelData
          onClicked: root.pressed(index)
        }
      }
    }
  }

  TextButton {
    id: close
    objectName: "close"
    visible: root.hovered
    anchors.right: parent.right
    framed: false
    strong: true
    text: "×"
    onClicked: root.dismissed()
  }
}
