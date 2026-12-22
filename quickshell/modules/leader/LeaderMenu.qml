import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.leader
import qs.services

pragma ComponentBehavior: Bound

// Leader menu surface: hangs from the top centre, over the focused output.
// Exists only while open, so it costs nothing the rest of the time.
Scope {
  id: root

  readonly property alias opened: leaderModel.opened
  readonly property alias model: leaderModel
  readonly property alias executor: leaderExecutor

  LeaderModel {
    id: leaderModel
    Component.onCompleted: setModel(Config.leader)
  }

  LeaderExecutor {
    id: leaderExecutor
    onExecuted: (action, resolvedCommand) => Commands.run(resolvedCommand)
  }

  LazyLoader {
    active: leaderModel.opened

    PanelWindow {
      id: window

      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      // Reserve nothing, but stay below a bar that does.
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-leader"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      // Super may still be held after Super+E. Without this niri would take the
      // next letter as one of its own shortcuts.
      ShortcutInhibitor {
        window: window
        enabled: true
      }

      LeaderView {
        anchors.fill: parent
        model: leaderModel
        onKeyChosen: (key) => root.pressKey(key)
      }
    }
  }

  function open() {
    leaderModel.open();
  }

  function close() {
    leaderModel.close();
  }

  function toggle() {
    leaderModel.toggle();
  }

  function pressKey(key) {
    var hit = leaderModel.handleKey(key);
    // The model has closed by now, so the menu is not in screenshots taken from it.
    if (hit) leaderExecutor.execute(hit.action, hit.command);
    return hit;
  }

  function state(): string {
    return leaderModel.stateJson();
  }
}
