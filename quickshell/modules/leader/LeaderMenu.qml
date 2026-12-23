import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules.leader
import qs.services

pragma ComponentBehavior: Bound

// The leader menu: hangs from the top centre, over the focused output. Typing must
// not wait for the picture: Super+E, e, b is often faster than a window can open. So
// the keyboard goes to a surface that is always there, and the picture comes after.
Scope {
  id: root

  readonly property alias opened: leaderModel.opened
  readonly property alias model: leaderModel

  LeaderModel {
    id: leaderModel
    Component.onCompleted: setModel(Config.leader)
    onOpenedChanged: root.shown = false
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
      ShortcutInhibitor {
        window: catcher
        enabled: true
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

  // Making the picture takes longer than getting the keyboard, and would hold it up.
  property bool shown: false

  SequentialAnimation {
    running: leaderModel.opened
    PauseAnimation { duration: Tokens.leaderDelay }
    ScriptAction { script: root.shown = leaderModel.opened }
  }

  LazyLoader {
    active: leaderModel.opened && root.shown

    PanelWindow {
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      // Reserve nothing, but stay below a bar that does.
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-leader"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      LeaderView {
        anchors.fill: parent
        model: leaderModel
        onKeyChosen: (key) => root.pressKey(key)
      }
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
