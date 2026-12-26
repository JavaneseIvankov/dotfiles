import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services

pragma ComponentBehavior: Bound

// The window of what a key opens. Making one and its first picture takes a tenth of a
// second or more. So this one is always there, as a single clear pixel, with all that it
// shows already drawn beside that pixel, and only has to grow.
Scope {
  id: root

  required property string name
  required property bool opened
  property int breadth: 0 // this wide at the right edge, instead of the whole screen
  property int reserved: 0 // this much of it other windows make room for
  property int layer: WlrLayer.Overlay
  property int keyboardFocus: WlrKeyboardFocus.Exclusive
  property bool keepsContent: true // or it is made each time, where most of it changes anyway
  property bool keyboard: false // whether typing reaches it
  // One after the other when the shell starts, so that it can answer in between.
  required property int turn
  property bool seen: false // its first picture is on the screen
  required property Component content

  // Only on the screen that has the focus: a window cannot go to another one, so there
  // is a new one when the focus does.
  property var screens: []
  readonly property var wanted: Niri.focusedScreen
  readonly property bool lost: screens.length > 0 && !Array.from(Quickshell.screens).includes(screens[0])
  onLostChanged: if (lost) Qt.callLater(follow)
  onWantedChanged: if (screens.length && (!opened || lost)) follow()
  onOpenedChanged: {
    seen = false;
    if (opened) hiding.stop();
    if (!opened || !screens.length) follow();
  }

  SequentialAnimation {
    id: starting
    running: true
    PauseAnimation { duration: root.turn * Tokens.warmDelay }
    ScriptAction { script: if (!root.screens.length) root.follow() }
  }

  function follow() {
    if (screens[0] !== (wanted ?? undefined)) screens = wanted ? [wanted] : [];
  }

  // Something must not have it in its picture of the screen: really gone for a moment.
  Connections {
    target: Commands
    function onHidden(name) { if (name === root.name) hiding.restart(); }
  }

  PauseAnimation {
    id: hiding
    duration: Tokens.hiddenTime
  }

  Variants {
    model: root.screens

    PanelWindow {
      id: window
      required property var modelData
      readonly property bool grown: width > 1

      screen: modelData
      visible: !hiding.running
      anchors.top: true
      anchors.left: root.breadth === 0
      anchors.bottom: root.opened
      anchors.right: root.opened || root.breadth > 0
      implicitWidth: root.opened && root.breadth ? root.breadth : 1
      implicitHeight: 1
      // Nothing reserved, but it stays below a bar that does.
      exclusiveZone: root.opened ? root.reserved : 0
      color: "transparent"
      mask: root.opened ? null : nothing
      WlrLayershell.namespace: root.name
      WlrLayershell.layer: root.layer
      WlrLayershell.keyboardFocus: root.opened ? root.keyboardFocus : WlrKeyboardFocus.None

      Region { id: nothing }

      // While it has the keyboard, Super is its own as well (specs/keymaps.md 5.2.2).
      // Super+Escape gives that back to niri, also when the shell hangs. Quickshell then
      // sets `enabled` to false for good, so it is not a binding but set each time.
      ShortcutInhibitor {
        readonly property bool wanted: root.opened && root.keyboardFocus !== WlrKeyboardFocus.None
        window: window
        onWantedChanged: enabled = wanted
        Component.onCompleted: enabled = wanted
      }

      // At the size it will have, so that growing changes nothing in it.
      Loader {
        id: inside
        x: root.opened ? 0 : window.width
        width: root.breadth || (window.grown ? window.width : window.modelData.width)
        height: window.grown ? window.height : window.modelData.height
        focus: true
        active: root.keepsContent || root.opened
        sourceComponent: root.content

        property bool held: Window.active
        onHeldChanged: root.keyboard = held
        readonly property var place: Window.window // not there yet when it is made
        onPlaceChanged: if (place && root.opened) forceActiveFocus()
        Component.onDestruction: root.keyboard = false
      }

      Connections {
        target: inside.Window.window
        enabled: root.opened && !root.seen
        function onFrameSwapped() { root.seen = window.grown; }
      }

      // The first letter can arrive just before Qt calls this window active, and is
      // then dropped, unless something in it has the focus already.
      Connections {
        target: root
        function onOpenedChanged() { if (root.opened) inside.forceActiveFocus(); }
      }
    }
  }
}
