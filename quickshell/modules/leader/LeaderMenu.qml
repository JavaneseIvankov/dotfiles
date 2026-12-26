import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules
import qs.modules.leader
import qs.services

pragma ComponentBehavior: Bound

// The leader menu: hangs from the top centre, over the focused output. Typing must
// not wait for the picture: Super+E, e, b is often faster than that. So the keyboard
// goes to a surface of its own on every screen, that is always there.
Scope {
  id: root

  readonly property alias opened: leaderModel.opened
  readonly property alias model: leaderModel

  LeaderModel {
    id: leaderModel
    Component.onCompleted: setModel(Config.leader)
  }

  LeaderExecutor {
    id: leaderExecutor
    // At once, except that the menu must not be in a screenshot taken from it.
    onExecuted: (action, resolvedCommand) => {
      if (action?.kind === "screenshot") Commands.runWithout("shell-leader", resolvedCommand);
      else Commands.run(resolvedCommand);
    }
  }

  // Another screen can be the focused one, and only its surfaces get the keyboard.
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: catcher
      required property var modelData

      screen: modelData
      anchors.top: true
      anchors.left: true
      implicitWidth: 1
      implicitHeight: 1
      exclusiveZone: 0
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "shell-leader-keys"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: leaderModel.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      // Super may still be held after Super+E. Without this niri would take the
      // next letter as one of its own shortcuts.
      HoldsSuper {
        window: catcher
        onEscaped: root.pressKey("Escape")
      }

      LeaderKeys {
        id: keys
        property bool held: Window.active
        onHeldChanged: leaderModel.keyboard = held
        onKeyChosen: (key) => root.pressKey(key)
      }

      // The first letter can arrive just before Qt calls this window active, and is
      // then dropped, unless something in it has the focus already.
      Connections {
        target: leaderModel
        function onOpenedChanged() { if (leaderModel.opened) keys.forceActiveFocus(); }
      }
    }
  }

  WarmWindow {
    name: "shell-leader"
    turn: 2
    opened: leaderModel.opened
    keyboardFocus: WlrKeyboardFocus.None

    content: LeaderView {
      model: leaderModel
      onKeyChosen: (key) => root.pressKey(key)
    }
  }

  Connections {
    target: MenuRequests
    function onLeaderAsked() { root.shortcut(); }
  }

  // Super+E. While the menu is open the surface above gets that as the letter; when it
  // comes in here, niri took it just before that surface had the keyboard.
  function shortcut() {
    if (leaderModel.opened) pressKey(Config.leader.trigger.slice(-1));
    else open();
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
    if (hit) leaderExecutor.execute(hit.action, hit.command);
    return hit;
  }

  function state(): string {
    return leaderModel.stateJson();
  }
}
