import QtQuick
import qs.components
import qs.modules
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One month at a time; the arrow keys, the wheel and the two arrows go to another.
CenterPanel {
  id: root

  required property date today
  property int offset: 0 // months from this one
  readonly property var month: Utils.Format.month(today.getFullYear(), today.getMonth() + offset)

  signal opens(string what) // another one, with its shortcut

  panelWidth: Tokens.calendarWidth
  rightClickCloses: true
  Keys.forwardTo: [superKeys]
  Keys.onPressed: (event) => {
    event.accepted = true;
    const key = Utils.KeyNames.vim(event.key, event.modifiers);
    if (key === "Escape") dismissed();
    else if (key === "Left" || key === "Up") offset--;
    else if (key === "Right" || key === "Down") offset++;
    else if (key === "Home" || key === "t") offset = 0;
  }

  PanelKeys {
    id: superKeys
    onClosed: root.dismissed()
    onMoved: (step) => root.offset += step
    onOpens: (what) => root.opens(what)
  }

  Item {
    width: parent.width
    height: Tokens.headHeight

    ShellText {
      id: name
      objectName: "title"
      x: Tokens.margin
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: root.month.name
      title: true
    }

    ShellText {
      objectName: "year"
      anchors.left: name.right
      anchors.leftMargin: Tokens.gap
      anchors.baseline: name.baseline
      text: root.month.year
      font.pixelSize: Tokens.fontSizeName
      color: Tokens.tx2
    }

    Row {
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter

      KeyButton {
        objectName: "back"
        visible: root.offset !== 0
        key: "t"
        label: "today"
        onClicked: root.offset = 0
      }

      TextButton {
        objectName: "previous"
        filled: false
        text: "‹"
        Accessible.name: "previous month"
        onClicked: root.offset--
      }

      TextButton {
        objectName: "next"
        filled: false
        text: "›"
        Accessible.name: "next month"
        onClicked: root.offset++
      }

      KeyButton {
        objectName: "close"
        key: "esc"
        onClicked: root.dismissed()
      }
    }
  }

  Grid {
    id: grid
    columns: 7
    width: parent.width
    leftPadding: Tokens.margin - Tokens.gap
    rightPadding: leftPadding
    bottomPadding: Tokens.gap * 2
    // Always six weeks, so the panel keeps its size from month to month.
    height: Tokens.rowHeight * 7 + bottomPadding
    readonly property real cell: (width - leftPadding * 2) / columns

    Repeater {
      model: Utils.Format.WEEKDAYS

      ShellText {
        required property string modelData
        width: grid.cell
        height: Tokens.rowHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: modelData
        small: true
      }
    }

    Repeater {
      model: root.month.days

      Item {
        id: day
        required property int modelData
        required property int index
        readonly property bool current: root.offset === 0 && modelData === root.today.getDate()
        objectName: current ? "today" : ""
        width: grid.cell
        height: Tokens.rowHeight

        Rectangle {
          visible: day.current
          anchors.centerIn: parent
          width: height
          height: Tokens.rowHeight - Tokens.gap
          radius: Tokens.dots ? height / 2 : Tokens.radiusSmall
          color: Tokens.tx
        }

        ShellText {
          anchors.centerIn: parent
          text: day.modelData || ""
          font.weight: day.current ? Tokens.bold : Font.Normal
          color: day.current ? Tokens.bg : day.index % 7 > 4 ? Tokens.tx2 : Tokens.body // the weekend
        }
      }
    }
  }

  WheelHandler {
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    property real turned: 0
    onWheel: (event) => {
      turned += event.angleDelta.y;
      const steps = Math.trunc(turned / 120);
      turned -= steps * 120;
      root.offset -= steps;
    }
  }
}
