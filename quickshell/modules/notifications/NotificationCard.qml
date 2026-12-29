import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One notification. Left click does what the app offers, middle or right click and
// the × close it. `row` stands for several when its count is above one.
Ground {
  id: root

  required property var row
  required property real now
  property bool expanded: false // all of a long text
  property bool brief: false // until it is expanded only the start of a text, and no picture
  property bool popup: false // says who sent it instead of when
  readonly property var item: row.item
  readonly property bool pointed: hover.hovered
  readonly property bool expandable: expanded || body.visible && body.truncated || brief && !!item?.picture
  readonly property bool critical: item?.urgency === Utils.Notices.CRITICAL
  // At the right of the title. The name of the app only when nothing else tells it, and
  // the title leaves room.
  readonly property string sender: popup || !picture.visible ? item?.app ?? "" : ""
  readonly property var notes: !item ? [] : [critical ? "critical" : "", sender, row.count > 1 ? `+${row.count - 1}` : "", popup ? "" : Utils.Notices.ago(item.time, now)].filter(Boolean)

  signal activated()
  signal dismissed()
  signal pressed(int index)
  signal expandToggled()

  implicitHeight: item ? content.height + Tokens.cardPadding * 2 : Tokens.rowHeight
  hovered: pointed
  urgent: critical && !popup ? Tokens.red : "transparent"
  Accessible.role: Accessible.ListItem
  Accessible.name: item ? `${critical ? "critical, " : ""}${item.app}: ${item.summary}` : `${row.app}, ${row.count}`
  Accessible.description: body.text
  Accessible.selected: selected
  Accessible.onPressAction: activated()

  HoverHandler { id: hover }

  ClickArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onChosen: (button) => button === Qt.LeftButton ? root.activated() : root.dismissed()
  }

  // The name of an opened app, above its notifications.
  ShellText {
    visible: !root.item
    x: Tokens.textEdge
    width: parent.width - x - Tokens.margin
    height: parent.height
    verticalAlignment: Text.AlignVCenter
    text: `${root.row.app}  ${root.row.count}  ‹ less`
    small: true
  }

  // Who it is from: a critical one says that first, an app without a picture its letter.
  Item {
    visible: !!root.item
    x: Tokens.margin
    y: Tokens.cardPadding + (summary.height - height) / 2
    width: Tokens.iconMedium
    height: Tokens.iconMedium

    Mark {
      objectName: "critical"
      visible: root.critical
      state: "needs"
      tone: Tokens.red
    }

    Image {
      id: picture
      visible: status === Image.Ready && !root.critical
      anchors.fill: parent
      sourceSize: Qt.size(Tokens.iconMedium * 2, Tokens.iconMedium * 2)
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      source: root.item?.icon ?? ""
    }

    Rectangle {
      visible: !picture.visible && !root.critical
      anchors.fill: parent
      radius: Tokens.radiusSmall
      color: Tokens.ui2

      ShellText {
        anchors.centerIn: parent
        text: (root.item?.app || "?")[0].toUpperCase()
        small: true
      }
    }
  }

  Column {
    id: content
    visible: !!root.item
    x: Tokens.textEdge
    y: Tokens.cardPadding
    width: parent.width - x - Tokens.margin
    spacing: Tokens.mark

    Item {
      width: parent.width
      height: summary.height

      ShellText {
        id: summary
        objectName: "summary"
        width: parent.width - Math.max(about.width, tools.width) - Tokens.gap
        text: root.item?.summary ?? ""
        title: true
      }

      ShellText {
        id: about
        objectName: "app"
        visible: !root.pointed
        anchors.right: parent.right
        anchors.baseline: summary.baseline
        width: Math.min(implicitWidth, parent.width / 2)
        text: (summary.implicitWidth + full.advanceWidth + Tokens.gap <= parent.width ? root.notes : root.notes.filter((note) => note !== root.sender)).join("  ")
        small: true
        color: root.critical ? Tokens.red : Tokens.tx2

        TextMetrics {
          id: full
          font: about.font
          text: root.notes.join("  ")
        }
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
      maximumLineCount: root.expanded ? 1000 : root.brief ? 2 : 5
    }

    KeyButton {
      objectName: "expand"
      visible: root.expandable && !root.brief
      x: -Tokens.gapSmall
      key: "space"
      label: root.expanded ? "less" : "more"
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
      source: root.brief && !root.expanded ? "" : root.item?.picture ?? ""
    }

    Item {
      visible: (root.item?.progress ?? -1) >= 0
      width: parent.width
      height: Tokens.gapSmall + (Tokens.dots ? Tokens.dotPitch : Tokens.trackHeight)

      Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Tokens.trackHeight
        visible: !Tokens.dots
        radius: Math.min(Tokens.radiusSmall, height / 2)
        color: Tokens.ui3
        Rectangle {
          height: parent.height
          width: parent.width * Math.max(0, Math.min(100, root.item?.progress ?? 0)) / 100
          radius: parent.radius
          color: Tokens.body
        }
      }

      Loader {
        active: Tokens.dots && parent.visible
        anchors.fill: parent
        sourceComponent: Dots { dots: Utils.Dots.line(width, height, (root.item?.progress ?? 0) / 100, Tokens.dotPitch) }
      }
    }

    Item {
      visible: buttons.count > 0
      width: parent.width
      height: Tokens.gapTiny
    }

    Flow {
      visible: buttons.count > 0
      width: parent.width
      spacing: Tokens.gap

      Repeater {
        id: buttons
        model: !root.item || root.row.count > 1 ? [] : (root.item.code ? [`copy ${root.item.code}`] : []).concat(root.item.buttons.map((action) => action.text))

        TextButton {
          required property string modelData
          required property int index
          objectName: `button-${index}`
          // The number works on the selected one only.
          text: (root.selected && index < 9 ? `${index + 1} ` : "") + modelData
          onClicked: root.pressed(index)
        }
      }
    }
  }

  Row {
    id: tools
    visible: root.pointed
    anchors.right: parent.right
    anchors.rightMargin: Tokens.margin - Tokens.gap
    y: root.item ? Tokens.cardPadding + (summary.height - height) / 2 : (parent.height - height) / 2

    // Without a line of its own, so that a short list stays short.
    TextButton {
      objectName: "more"
      visible: root.expandable && root.brief
      filled: false
      text: root.expanded ? "less" : "more"
      onClicked: root.expandToggled()
    }

    TextButton {
      objectName: "close"
      filled: false
      strong: true
      text: "×"
      onClicked: root.dismissed()
    }
  }
}
