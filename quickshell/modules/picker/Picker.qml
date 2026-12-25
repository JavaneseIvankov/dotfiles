import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.picker
import qs.services

pragma ComponentBehavior: Bound

// Apps, windows, clipboard and every other list that used to be fuzzel's. Hangs from
// the top centre over the focused output, and exists only while open.
Scope {
  id: root

  required property var leader
  readonly property bool opened: MenuRequests.current !== null && MenuRequests.current.name !== "calendar"
  readonly property alias model: pickerModel
  // Installed apps come from the shell itself, everything else with the request.
  readonly property bool apps: opened && MenuRequests.current.name === "apps"

  // The one thing you do now, and the tasks: a mode of the launcher with its own panel.
  readonly property bool focus: opened && MenuRequests.current.name === "focus"
  onFocusChanged: if (focus) Modes.focus.opened()

  PickerModel {
    id: pickerModel
    request: root.opened ? MenuRequests.current : null
    keys: Config.keys
    modes: root.apps ? Modes.all : []
    only: root.focus ? Modes.focus : null
    chips: root.apps && Modes.style === "chips"
    items: mode ? mode.rows(filter, mode.asks ? query : "") : root.apps ? Apps.rows
      : (request?.items || []).map((item) => ({ label: item[0], icon: item[1] || "" }))
    onCancelled: MenuRequests.cancel()
    onForgotten: (index) => { if (root.apps) Apps.forget(items[index].id); }
    onPicked: (code, index, text) => {
      if (!root.apps) {
        MenuRequests.answer(code, index, text);
        return;
      }
      const chosen = index >= 0 ? items[index].id : "";
      MenuRequests.cancel();
      if (chosen) Apps.launch(chosen);
      else Commands.run(text);
    }
  }

  // Also when the launcher closes: then it is "" again.
  readonly property string mode: apps ? pickerModel.key : ""
  onModeChanged: Modes.enter(mode)

  // The centre belongs to one tool at a time.
  Connections {
    target: MenuRequests
    function onCurrentChanged() { if (MenuRequests.current) root.leader.close(); }
  }
  Connections {
    target: root.leader
    function onOpenedChanged() { if (root.leader.opened) MenuRequests.cancel(); }
  }

  LazyLoader {
    active: root.opened

    PanelWindow {
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-picker"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      PickerView {
        anchors.fill: parent
        model: pickerModel
        iconSource: Apps.iconSource
        property bool held: Window.active
        onHeldChanged: pickerModel.keyboard = held
        Component.onDestruction: pickerModel.keyboard = false
      }
    }
  }
}
