import QtQuick
import qs.components
import qs.utils 1.0 as Utils

pragma ComponentBehavior: Bound

// The list hanging from the top centre: what is typed, the matches, and a picture of
// the selected one if it has any. Knows nothing about windows or programs.
FocusScope {
  id: root

  required property var model
  // Icon name or file -> image source.
  property var iconSource: (icon) => ""

  readonly property int rows: Math.min(model.lines, model.items.length)
  readonly property bool icons: model.items.some((item) => !!item.icon) // then all texts line up
  readonly property bool pictured: !!model.item && (model.item.icon || "")[0] === "/" && model.request.name !== "apps"

  focus: true

  Connections {
    target: root.model
    function onRequestChanged() { root.reset(); }
    function onTextReplaced(text) { root.type({ text: text, cursor: text.length }); }
    function onSelectedChanged() { list.positionViewAtIndex(root.model.selected, ListView.Contain); }
  }
  Component.onCompleted: reset()

  function reset() {
    type({ text: model.text, cursor: model.text.length });
    list.positionViewAtBeginning();
  }

  function type(next) {
    input.text = next.text;
    input.cursorPosition = next.cursor;
  }

  // Anywhere outside the panel closes it.
  Rectangle {
    anchors.fill: parent
    color: Qt.alpha(Tokens.bg, 0.45)

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onClicked: root.model.act("cancel")
    }
  }

  Rectangle {
    id: panel
    objectName: "panel"
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(Tokens.centerWidth, parent.width)
    height: body.height + Tokens.border * 2
    color: Tokens.bg
    border.width: Tokens.border
    border.color: Tokens.ui3
    radius: Tokens.radius

    // Right click anywhere on it is Esc, as in fuzzel.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onClicked: (mouse) => { if (mouse.button === Qt.RightButton) root.model.act("cancel"); }
    }

    Column {
      id: body
      x: Tokens.border
      y: Tokens.border
      width: parent.width - Tokens.border * 2

      Item {
        width: parent.width
        height: Tokens.rowHeight + Tokens.border

        Text {
          id: prompt
          anchors.left: parent.left
          anchors.leftMargin: Tokens.gap
          height: Tokens.rowHeight
          verticalAlignment: Text.AlignVCenter
          text: (root.model.request?.prompt || "> ").trim()
          textFormat: Text.PlainText
          color: Tokens.accent
          font.family: Tokens.fontFamily
          font.pixelSize: Tokens.fontSize
        }

        TextInput {
          id: input
          objectName: "input"
          anchors.left: prompt.right
          anchors.leftMargin: Tokens.gap
          anchors.right: count.left
          anchors.rightMargin: Tokens.gap
          height: Tokens.rowHeight
          verticalAlignment: Text.AlignVCenter
          clip: true
          focus: true
          selectByMouse: true
          color: Tokens.tx
          selectionColor: Tokens.ui3
          selectedTextColor: Tokens.tx
          font.family: Tokens.fontFamily
          font.pixelSize: Tokens.fontSize
          onTextChanged: root.model.text = text

          Keys.onPressed: (event) => {
            const action = Utils.PickerKeys.action(event.key, event.modifiers);
            if (!action) return;
            event.accepted = true;
            if (root.model.act(action)) return;
            const next = Utils.PickerKeys.edit(text, cursorPosition, action);
            if (next) root.type(next);
          }

          Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: input.text === ""
            text: root.model.request?.placeholder || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Tokens.tx3
            font: input.font
          }
        }

        Text {
          id: count
          anchors.right: close.left
          height: Tokens.rowHeight
          verticalAlignment: Text.AlignVCenter
          visible: root.model.lines > 0
          text: `${root.model.matches.length}/${root.model.items.length}`
          color: Tokens.tx3
          font.family: Tokens.fontFamily
          font.pixelSize: Tokens.fontSizeSmall
        }

        TextButton {
          id: close
          objectName: "close"
          anchors.right: parent.right
          text: "esc ×"
          onClicked: root.model.act("cancel")
        }
      }

      Rectangle {
        width: parent.width
        height: Tokens.border
        visible: root.rows > 0
        color: Tokens.ui2
      }

      // One area for the whole list: rows moving under a resting pointer must not
      // change the selection, only the pointer itself may.
      MouseArea {
        id: mouse
        width: parent.width
        height: root.rows * Tokens.rowHeight
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        function rowAt(y) {
          return list.indexAt(1, y + list.contentY);
        }

        // Where it was: a list that opens under a resting pointer reports it as well.
        property var last: null

        onPositionChanged: (event) => {
          const moved = last !== null && (last.x !== event.x || last.y !== event.y);
          last = { x: event.x, y: event.y };
          const row = rowAt(event.y);
          if (moved && row >= 0) root.model.select(row, false);
        }
        onClicked: (event) => {
          const row = rowAt(event.y);
          if (event.button === Qt.RightButton) root.model.act("cancel");
          else if (row >= 0) { root.model.select(row, false); root.model.act("execute"); }
        }
        onWheel: (event) => {
          const end = Math.max(0, list.contentHeight - list.height);
          list.contentY = Math.max(0, Math.min(end, list.contentY - event.angleDelta.y / 120 * 3 * Tokens.rowHeight));
          const row = rowAt(event.y);
          if (row >= 0) root.model.select(row, false);
        }

        ListView {
          id: list
          objectName: "list"
          anchors.fill: parent
          interactive: false
          clip: true
          reuseItems: true
          model: root.model.matches

          delegate: Rectangle {
            id: row

            required property var modelData
            required property int index
            readonly property var entry: root.model.items[modelData.index] || ({ label: "", icon: "" })
            readonly property bool current: index === root.model.selected

            width: list.width
            height: Tokens.rowHeight
            color: current ? Tokens.ui : "transparent"

            Rectangle {
              width: 2
              height: parent.height
              visible: row.current
              color: Tokens.accent
            }

            Image {
              id: icon
              anchors.left: parent.left
              anchors.leftMargin: Tokens.gap + 2
              anchors.verticalCenter: parent.verticalCenter
              width: visible ? 20 : 0
              height: 20
              visible: root.icons
              asynchronous: true
              fillMode: Image.PreserveAspectFit
              sourceSize: Qt.size(40, 40)
              source: row.entry.icon ? root.iconSource(row.entry.icon) : ""

              // No picture for it: its first letter, as the bar does for windows.
              Text {
                anchors.centerIn: parent
                visible: !!row.entry.icon && icon.source.toString() === ""
                text: (row.entry.label[0] || "").toUpperCase()
                textFormat: Text.PlainText
                color: Tokens.tx2
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.fontSize
              }
            }

            Text {
              anchors.left: icon.right
              anchors.leftMargin: Tokens.gap
              anchors.right: parent.right
              anchors.rightMargin: Tokens.gap
              anchors.verticalCenter: parent.verticalCenter
              // A window's app name is a note; in copied text brackets are just text.
              text: Utils.Match.markup(row.entry.label, row.modelData.spans, Tokens.attention.toString(),
                (root.model.request?.name === "switch" ? Tokens.tx2 : Tokens.tx).toString())
              textFormat: Text.StyledText
              elide: Text.ElideRight
              maximumLineCount: 1
              color: Tokens.tx
              font.family: Tokens.fontFamily
              font.pixelSize: Tokens.fontSize
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: Tokens.border
        visible: root.model.buttons.length > 0
        color: Tokens.ui2
      }

      Row {
        visible: root.model.buttons.length > 0
        anchors.right: parent.right

        Repeater {
          model: root.model.buttons

          TextButton {
            required property var modelData
            objectName: "button-" + modelData.action
            text: `${modelData.key} ${modelData.label}`
            onClicked: root.model.act(modelData.action)
          }
        }
      }
    }
  }

  Rectangle {
    objectName: "picture"
    anchors.top: panel.top
    anchors.left: panel.right
    anchors.leftMargin: Tokens.gap
    width: Math.min(360, root.width - x - Tokens.gap)
    height: 260
    visible: root.pictured && width > 120
    color: Tokens.bg
    border.width: Tokens.border
    border.color: Tokens.ui3

    Image {
      anchors.fill: parent
      anchors.margins: Tokens.gap
      asynchronous: true
      fillMode: Image.PreserveAspectFit
      sourceSize: Qt.size(720, 520)
      source: parent.visible ? root.iconSource(root.model.item.icon) : ""
    }
  }
}
