import QtQuick
import Quickshell
import qs.modules
import qs.modules.picker
import qs.services

pragma ComponentBehavior: Bound

// Apps, windows, clipboard and every other list that used to be fuzzel's. Hangs from
// the top centre over the focused output.
Scope {
  id: root

  required property var leader
  required property var sidebar
  readonly property bool opened: MenuRequests.current !== null && MenuRequests.current.name !== "calendar"
  readonly property alias model: pickerModel
  // Installed apps come from the shell itself, everything else with the request.
  readonly property bool apps: request.name === "apps"
  // While closed it holds what Super+D shows, drawn already.
  readonly property var request: opened ? MenuRequests.current : MenuRequests.launcher
  onOpenedChanged: if (!opened) pickerModel.reset()

  // The one thing you do now, and the tasks: a mode of the launcher with its own panel.
  readonly property bool focus: request.name === "focus"
  onFocusChanged: if (focus) Modes.focus.opened()

  // Super+Shift+T: the ".p" of the launcher, on its own.
  readonly property bool park: request.name === "park"
  onParkChanged: if (park) Modes.park.opened()

  PickerModel {
    id: pickerModel
    request: root.request
    late: MenuRequests.late
    keys: Config.keys
    modes: root.apps ? Modes.all : []
    only: root.focus ? Modes.focus : root.park ? Modes.park : null
    chips: root.apps && Modes.style === "chips"
    items: mode ? mode.rows(filter, mode.asks ? query : "") : root.apps ? Apps.rows
      : (request?.items || []).map((item) => ({ label: item[0], icon: item[1] || "" }))
    onCancelled: MenuRequests.cancel()
    onAsked: (what) => {
      MenuRequests.cancel();
      root.sidebar.toggleByKey(what);
    }
    onOpens: (what) => MenuRequests.shortcut(what)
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
  readonly property string mode: opened && apps ? pickerModel.key : ""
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

  WarmWindow {
    name: "shell-picker"
    turn: 1
    opened: root.opened
    onKeyboardChanged: pickerModel.keyboard = keyboard
    onEscaped: pickerModel.act("cancel")

    content: PickerView {
      model: pickerModel
      shown: root.opened
      heldCounts: Config.held === "super"
      iconSource: Apps.iconSource
    }
  }
}
