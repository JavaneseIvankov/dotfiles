import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// One month at a time; the arrow keys, the wheel and the two arrows go to another.
CenterPanel {
  id: root

  required property date today
  property int offset: 0 // months from this one
  readonly property var month: Utils.Format.month(today.getFullYear(), today.getMonth() + offset)

  panelWidth: Tokens.calendarWidth
  rightClickCloses: true
  Keys.onPressed: (event) => {
    event.accepted = true;
    const key = Utils.KeyNames.vim(event.key, event.modifiers);
    if (key === "Escape") dismissed();
    else if (key === "Left" || key === "Up") offset--;
    else if (key === "Right" || key === "Down") offset++;
    else if (key === "Home" || key === "t") offset = 0;
  }

  Item {
    width: parent.width
    height: Tokens.rowHeight

    TextButton {
      id: previous
      objectName: "previous"
      text: "‹"
      onClicked: root.offset--
    }

    TextButton {
      id: next
      objectName: "next"
      anchors.left: previous.right
      text: "›"
      onClicked: root.offset++
    }

    TextButton {
      id: back
      objectName: "back"
      visible: root.offset !== 0
      anchors.right: close.left
      small: true
      text: "t today"
      onClicked: root.offset = 0
    }

    ShellText {
      objectName: "title"
      anchors.left: next.right
      anchors.leftMargin: Tokens.gap
      anchors.right: back.left
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: root.month.title
    }

    TextButton {
      id: close
      objectName: "close"
      anchors.right: parent.right
      small: true
      text: "esc ×"
      onClicked: root.dismissed()
    }
  }

  Divider {}

  Grid {
    id: grid
    columns: 7
    width: parent.width
    padding: Tokens.gap
    // Always six weeks, so the panel keeps its size from month to month.
    height: Tokens.rowHeight * 7 + padding * 2
    readonly property real cell: (width - padding * 2) / columns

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
        color: Tokens.tx2
      }
    }

    Repeater {
      model: root.month.days

      Rectangle {
        id: day
        required property int modelData
        readonly property bool current: root.offset === 0 && modelData === root.today.getDate()
        objectName: current ? "today" : ""
        width: grid.cell
        height: Tokens.rowHeight
        radius: Tokens.radiusSmall
        color: current ? Tokens.ui : "transparent"

        ShellText {
          anchors.centerIn: parent
          text: day.modelData || ""
        }

        Rectangle {
          visible: day.current
          anchors.bottom: parent.bottom
          x: day.radius
          width: parent.width - x * 2
          height: Tokens.mark
          color: Tokens.accent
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
