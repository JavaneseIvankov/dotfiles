import QtQuick
import qs.components
import qs.modules
import qs.modules.picker
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The list hanging from the top centre: what is typed, the matches, and a picture of
// the selected one if it has any. Knows nothing about windows or programs.
CenterPanel {
  id: root

  required property var model
  property bool shown: true // it stays when its window is closed
  property bool heldCounts: false // Super that is still held from opening it, see utils/ShellConfig.js
  onShownChanged: {
    mouse.last = null;
    mouse.moved = false;
    root.beginKeys();
  }
  // Icon name or file -> image source.
  property var iconSource: (icon) => ""

  readonly property int rows: model.lines > 0 ? Math.max(1, Math.min(model.lines, model.due ? model.request.rows : model.item?.order ? model.matches.length : model.items.length)) : 0
  readonly property bool icons: model.items.some((item) => !!item.icon || !!item.mark) // then all texts line up
  readonly property bool pictured: !!model.item && (model.item.icon || "")[0] === "/" && model.request.name !== "apps"
  // "Delete history?" is a question, "Search clipboard..." a hint about typing.
  readonly property bool question: model.step ? !!model.step.question : !model.request?.prompt && /\?\s*$/.test(model.request?.placeholder ?? "")
  readonly property string emptyText: {
    if (!model.request || model.matches.length) return "";
    if (model.due) return model.late ? "Looking…" : "";
    if (!model.items.length) return model.mode?.empty ?? "Nothing here";
    if (model.mode) return "No match";
    return model.request.name === "apps" ? `No match. Enter runs “${model.text}” as a command` : "No match";
  }

  beside: [
    PicturePreview {
      objectName: "picture"
      width: Math.min(Tokens.previewWidth, parent.width)
      height: Tokens.previewHeight
      visible: root.pictured && width >= Tokens.pictureWidth
      source: visible ? root.iconSource(root.model.item.icon) : ""
    },
    TextPreview {
      objectName: "preview"
      width: Math.min(Tokens.previewWidth, parent.width)
      height: implicitHeight
      visible: text !== "" && width >= Tokens.pictureWidth
      text: root.model.mode ? root.model.item?.preview ?? "" : ""
    }
  ]

  rightClickCloses: true
  onDismissed: model.cancelled()

  Connections {
    target: root.model
    function onBegan() {
      root.beginKeys();
      root.reset();
    }
    // The thumb is still on Super, and what comes next is typed.
    function onStepChanged() { if (root.model.step && !root.model.step.list) root.beginKeys(); }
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

  // The wheel only looks around, so the chosen row can be out of sight. What would be done to
  // it then shows it first, and is done when asked again.
  function act(action) {
    if (model.touches(action) && !list.inSight(model.selected)) {
      list.positionViewAtIndex(model.selected, ListView.Contain);
      return true;
    }
    return model.act(action);
  }

  // Where there is only something to write, a letter is always that until the thumb lets go.
  function beginKeys() {
    superKeys.begin(heldCounts && !model.step && model.request?.lines !== 0 && model.request?.name !== "park");
  }

  PanelKeys {
    id: superKeys
    taken: root.model.taken
    asked: root.model.armed ? root.model.arming.key : ""
    onClosed: root.model.cancelled()
    onMoved: (step) => root.model.act(step > 0 ? "next" : "previous")
    onTurned: (inside) => root.act(inside ? "press:right" : "press:left")
    onPressed: (key) => root.act("press:" + key)
    onOpens: (what) => root.model.opens(what)
  }

  Item {
    width: parent.width
    height: Tokens.headHeight

    // The label a prefix has become.
    Rectangle {
      objectName: "chip"
      visible: root.model.locked !== ""
      x: prompt.x - Tokens.gap
      width: prompt.width + Tokens.gap * 2
      height: Tokens.buttonHeight
      anchors.verticalCenter: parent.verticalCenter
      radius: Tokens.radiusSmall
      color: Tokens.ui2
    }

    ShellText {
      id: prompt
      objectName: "prompt"
      x: Tokens.margin
      // "bash (4321) will be killed, are you sure?" has to be readable to the end.
      width: Math.min(implicitWidth, count.x - x - Tokens.gap * 2 - Tokens.rowHeight)
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: root.model.step ? root.model.step.label : root.model.mode ? root.model.page ? `${root.model.mode.name} \u203a ${root.model.page}` : [root.model.mode.name, root.model.mode.filters[root.model.filter]].filter(Boolean).join(" · ") : Utils.PickerKeys.title(root.model.request)
      small: !root.question
      color: root.question || root.model.mode ? Tokens.tx : Tokens.tx2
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

      // What was understood stands on a ground of its own, like a word that is marked.
      Repeater {
        objectName: "marks"
        model: root.model.marks
        Rectangle {
          required property var modelData
          readonly property rect from: place(modelData[0])
          readonly property rect to: place(modelData[1])
          function place(at) {
            input.contentWidth; // a text that is longer than the field moves
            return input.positionToRectangle(at);
          }
          z: -1
          x: from.x - Tokens.border * 2
          width: to.x - from.x + Tokens.border * 4
          height: Tokens.buttonHeight
          anchors.verticalCenter: parent?.verticalCenter
          radius: Tokens.radiusSmall
          color: Tokens.ui2
        }
      }

      Keys.forwardTo: [superKeys]
      Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Backspace && cursorPosition === 0 && root.model.leave()) {
          event.accepted = true;
          return;
        }
        const action = Utils.PickerKeys.action(event.key, event.modifiers, cursorPosition === text.length && !selectedText, root.model.taken, cursorPosition === 0 && !selectedText);
        if (!action) return;
        event.accepted = true;
        if (event.isAutoRepeat && !Utils.PickerKeys.repeats(action)) return;
        if (root.act(action)) return;
        const next = Utils.PickerKeys.edit(text, cursorPosition, action);
        if (next) root.type(next);
      }

      ShellText {
        objectName: "hint"
        anchors.fill: parent
        anchors.leftMargin: input.text ? input.contentWidth + Tokens.gap * 2 : 0
        verticalAlignment: Text.AlignVCenter
        visible: root.question ? false : root.model.mode ? root.model.query === "" : input.text === ""
        text: root.model.mode?.hint ?? root.model.request?.placeholder ?? ""
        color: Tokens.tx2
      }
    }

    ShellText {
      id: count
      anchors.right: close.left
      anchors.rightMargin: Tokens.gap
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      visible: root.model.lines > 0 && !root.model.due && !root.model.mode?.reads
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
      label: root.model.step || root.model.page ? "back" : ""
      onClicked: root.model.act("cancel")
    }
  }

  // How the line is understood, or what can be typed. Its place is always kept. Without a
  // line there may be something to know as well: since when it would count.
  Item {
    id: told
    readonly property bool helps: !root.model.reading.length && (root.model.query.trim() === "" || warns)
    readonly property bool warns: !!root.model.mode?.warns
    visible: !!root.model.mode?.reads
    width: parent.width
    height: visible ? Tokens.controlHeight : 0

    ShellText {
      objectName: "reading"
      x: input.x
      width: parent.width - x - Tokens.margin
      text: told.helps ? root.model.mode?.help ?? "" : root.model.reading.join("   ")
      small: true
      color: !told.helps ? Tokens.tx : told.warns ? Tokens.attention : Tokens.tx3
    }
  }

  // All modes at once, to click or to learn the letters.
  Flow {
    objectName: "strip"
    visible: root.model.chips && root.model.modes.length > 0
    x: Tokens.margin - Tokens.gapSmall
    width: parent.width - x * 2
    bottomPadding: Tokens.gap

    Repeater {
      model: root.model.chips ? root.model.modes.filter((mode) => mode.key !== ".") : []

      KeyButton {
        required property var modelData
        objectName: "mode-" + modelData.key
        key: modelData.key
        label: modelData.name
        active: modelData.key === root.model.key
        onClicked: root.type({ text: modelData.key + " ", cursor: modelData.key.length + 1 })
      }
    }
  }

  readonly property var day: model.day
  readonly property int sections: model.matches.filter((match) => model.items[match.index]?.section).length

  // What runs or was done last, and the day so far.
  Item {
    objectName: "day"
    visible: root.day !== null
    width: parent.width
    height: visible ? strip.implicitHeight : 0

    DayStrip {
      id: strip
      x: Tokens.margin
      width: parent.width - x * 2
      height: implicitHeight
      log: root.day?.log ?? []
      gaps: root.day?.gaps ?? []
      at: root.day?.at ?? 0
      length: root.day?.length ?? Utils.Focus.length
      now: root.day?.now ?? null
      brief: !!root.day?.brief
      buttons: root.model.above
      onPressed: (action) => root.model.act(action)
      onOpened: (entry) => root.model.show("log", `${entry.gap ? "gap" : "stretch"}:${entry.since}`)
    }
  }

  Heading {
    id: heading
    visible: false // only to know how high one is
    text: "a"
  }

  // One area for the whole list. The pointer on its way somewhere chooses nothing: keys stay
  // about what they were about. It only shows which row a click is for.
  MouseArea {
    id: mouse
    width: parent.width
    height: root.rows * Tokens.rowHeight + root.sections * heading.implicitHeight
    hoverEnabled: true
    cursorShape: root.emptyText ? Qt.ArrowCursor : Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    function rowAt(y) {
      return list.indexAt(1, y + list.contentY);
    }

    // Where it was in the window: a list that opens under a resting pointer reports it
    // as well, and so does one that gets its size.
    property var last: null
    property bool moved: false
    readonly property int pointed: moved && containsMouse && list.count ? rowAt(mouseY) : -1

    onPositionChanged: (event) => {
      const at = mapToItem(null, event.x, event.y);
      if (last !== null && Math.abs(last.x - at.x) + Math.abs(last.y - at.y) >= 1) moved = true;
      last = at;
    }
    onClicked: (event) => {
      const row = rowAt(event.y);
      if (row < 0) {
        if (event.button === Qt.RightButton) root.model.cancelled();
      } else if (event.button === Qt.RightButton) root.model.choose(row);
      else { root.model.select(row, false); root.model.act("execute"); }
    }
    onWheel: (event) => {
      const end = Math.max(0, list.contentHeight - list.height);
      list.contentY = Math.max(0, Math.min(end, list.contentY - event.angleDelta.y / 120 * 3 * Tokens.rowHeight));
    }

    ListView {
      id: list
      objectName: "list"
      anchors.fill: parent
      interactive: false
      clip: true
      reuseItems: true
      model: root.model.matches

      function inSight(row) {
        const place = itemAtIndex(row), middle = place ? place.y + place.height / 2 : -1;
        return middle > contentY && middle < contentY + height;
      }

      delegate: Column {
        id: place
        required property var modelData
        required property int index
        readonly property var entry: root.model.items[modelData.index] || ({ label: "", icon: "" })
        width: list.width

        Heading {
          width: parent.width
          text: place.entry.section ?? ""
        }

        PickerRow {
          width: parent.width
          entry: place.entry
          spans: entry.typed ? [] : place.modelData.spans // all of it matches itself
          current: place.index === root.model.selected
          hovered: place.index === mouse.pointed
          withIcon: root.icons
          // A window's app name is a note; in copied text brackets are just text.
          withNote: root.model.request?.name === "switch" || root.model.key === ".w"
          heading: place.modelData.heading ?? ""
          again: root.model.armed !== "" && entry.id === root.model.armed ? root.model.again : ""
          iconSource: root.iconSource
        }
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

    // Where the modes are, for who does not know yet.
    KeyButton {
      objectName: "modes"
      visible: root.model.modes.length > 0 && !root.model.mode && !root.model.chips
      x: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      key: "."
      label: "more to search"
      onClicked: root.type({ text: ".", cursor: 1 })
    }

    Row {
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      spacing: Tokens.gap

      Repeater {
        model: root.model.buttons

        KeyButton {
          required property var modelData
          required property int index
          objectName: "button-" + modelData.action
          again: index > 0 && [modelData.key, root.model.buttons[index - 1]?.key ?? ""].every((key) => key.startsWith("super+"))
          // Running the text needs text, everything else a row or the text field itself.
          enabled: !modelData.off && (modelData.always || (modelData.action === "execute-input" ? root.model.text !== "" : modelData.action === "execute" || !!root.model.item))
          key: modelData.key
          label: modelData.label
          onClicked: root.act(modelData.action)
        }
      }
    }
  }

  // Something that is found elsewhere.
  Item {
    visible: root.model.foot !== null
    width: parent.width
    height: visible ? Tokens.footHeight : 0

    Row {
      x: Tokens.margin
      height: Tokens.buttonHeight
      spacing: Tokens.gapTiny

      ShellText {
        objectName: "foot"
        anchors.verticalCenter: parent.verticalCenter
        text: root.model.foot?.text ?? ""
        small: true
      }

      KeyButton {
        objectName: "foot-button"
        key: root.model.foot?.key ?? ""
        onClicked: root.model.asked(root.model.foot.asks)
      }
    }
  }
}
