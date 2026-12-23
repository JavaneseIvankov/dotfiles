import QtQuick
import qs.components
import qs.modules.picker
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The list hanging from the top centre: what is typed, the matches, and a picture of
// the selected one if it has any. Knows nothing about windows or programs.
CenterPanel {
  id: root

  required property var model
  // Icon name or file -> image source.
  property var iconSource: (icon) => ""

  readonly property int rows: model.lines > 0 ? Math.max(1, Math.min(model.lines, model.items.length)) : 0
  readonly property bool icons: model.items.some((item) => !!item.icon) // then all texts line up
  readonly property bool pictured: !!model.item && (model.item.icon || "")[0] === "/" && model.request.name !== "apps"
  // "Delete history?" is a question, "Search clipboard..." a hint about typing.
  readonly property bool question: !model.request?.prompt && /\?\s*$/.test(model.request?.placeholder ?? "")
  readonly property string emptyText: {
    if (!model.request || model.matches.length) return "";
    if (!model.items.length) return "Nothing here";
    return model.request.name === "apps" ? `No match. Enter runs “${model.text}” as a command` : "No match";
  }

  beside: PicturePreview {
    objectName: "picture"
    width: Math.min(Tokens.previewWidth, parent.width)
    height: Tokens.previewHeight
    visible: root.pictured && width >= Tokens.pictureWidth
    source: visible ? root.iconSource(root.model.item.icon) : ""
  }

  rightClickCloses: true
  onDismissed: model.act("cancel")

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

  Item {
    width: parent.width
    height: Tokens.headHeight

    ShellText {
      id: prompt
      objectName: "prompt"
      x: Tokens.margin
      // "bash (4321) will be killed, are you sure?" has to be readable to the end.
      width: Math.min(implicitWidth, count.x - x - Tokens.gap * 2 - Tokens.rowHeight)
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: Utils.PickerKeys.title(root.model.request)
      small: !root.question
      color: root.question ? Tokens.tx : Tokens.tx2
    }

    TextInput {
      id: input
      objectName: "input"
      anchors.left: prompt.right
      anchors.leftMargin: prompt.text ? Tokens.gap * 2 : 0
      anchors.right: count.left
      anchors.rightMargin: Tokens.gap
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      clip: true
      focus: true
      selectByMouse: true
      color: Tokens.tx
      selectionColor: Tokens.ui3
      selectedTextColor: Tokens.tx
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSizeName
      Accessible.role: Accessible.EditableText
      Accessible.name: prompt.text
      onTextChanged: root.model.text = text

      Keys.onPressed: (event) => {
        const action = Utils.PickerKeys.action(event.key, event.modifiers, cursorPosition === text.length);
        if (!action) return;
        event.accepted = true;
        if (root.model.act(action)) return;
        const next = Utils.PickerKeys.edit(text, cursorPosition, action);
        if (next) root.type(next);
      }

      ShellText {
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        visible: input.text === "" && !root.question
        text: root.model.request?.placeholder || ""
        color: Tokens.tx2
      }
    }

    ShellText {
      id: count
      anchors.right: close.left
      anchors.rightMargin: Tokens.gap
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      visible: root.model.lines > 0
      text: `${root.model.matches.length}/${root.model.items.length}`
      small: true
    }

    KeyButton {
      id: close
      objectName: "close"
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      key: "esc"
      onClicked: root.model.act("cancel")
    }
  }

  // One area for the whole list: rows moving under a resting pointer must not
  // change the selection, only the pointer itself may.
  MouseArea {
    id: mouse
    width: parent.width
    height: root.rows * Tokens.rowHeight
    hoverEnabled: true
    cursorShape: root.emptyText ? Qt.ArrowCursor : Qt.PointingHandCursor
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

      delegate: PickerRow {
        required property var modelData
        required property int index
        width: list.width
        entry: root.model.items[modelData.index] || ({ label: "", icon: "" })
        spans: modelData.spans
        current: index === root.model.selected
        withIcon: root.icons
        // A window's app name is a note; in copied text brackets are just text.
        withNote: root.model.request?.name === "switch"
        iconSource: root.iconSource
      }
    }

    ScrollMark { list: list }

    ShellText {
      objectName: "empty"
      visible: root.emptyText !== ""
      x: Tokens.margin
      width: parent.width - x * 2
      height: Tokens.rowHeight
      verticalAlignment: Text.AlignVCenter
      text: root.emptyText
    }
  }

  Item {
    width: parent.width
    height: root.model.buttons.length > 0 ? Tokens.footHeight : Tokens.gap * 2

    Row {
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      spacing: Tokens.gap

      Repeater {
        model: root.model.buttons

        KeyButton {
          required property var modelData
          objectName: "button-" + modelData.action
          // Running the text needs text, everything else a row or the text field itself.
          enabled: modelData.action === "execute-input" ? root.model.text !== "" : modelData.action === "execute" || !!root.model.item
          key: modelData.key
          label: modelData.label
          onClicked: root.model.act(modelData.action)
        }
      }
    }
  }
}
