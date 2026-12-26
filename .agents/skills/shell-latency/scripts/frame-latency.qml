import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules
import qs.modules.picker

pragma ComponentBehavior: Bound

// The root of a shell that only measures; see frame-latency.sh. To measure another panel,
// put its view in `Look` and what opens it in `steps`. It must not use a service that
// owns something of the desktop, such as Notifications.
ShellRoot {
  id: root

  readonly property bool warm: Quickshell.env("HOW") === "warm"
  property var current: null
  readonly property var launcher: ({ name: "apps", lines: 15, search: "" }) // always the same object
  readonly property var windows: Array.from({ length: 9 }, (_, i) => ({ label: `Window number ${i} (kitty)`, icon: "kitty" }))

  // They come in one by one. A binding on them would start over each time, and one read
  // too early is empty: then everything looks fast.
  property var apps: []
  Connections {
    target: DesktopEntries
    function onApplicationsChanged() { reading.restart(); }
  }
  Timer {
    id: reading
    interval: 400
    running: true
    onTriggered: {
      root.apps = DesktopEntries.applications.values.map((app) => ({ id: app.id, label: app.name, icon: app.icon, count: 0, others: [] }));
      if (root.apps.length) steady.restart();
    }
  }

  Component.onCompleted: Tokens.theme = JSON.parse(Quickshell.env("THEME"))

  PickerModel {
    id: pickerModel
    request: root.current ?? root.launcher
    items: request.name === "apps" ? root.apps : request.due ? [] : root.windows
  }

  component Look: PickerView {
    id: look
    property var win: Window.window
    model: pickerModel
    shown: root.current !== null
    iconSource: (icon) => !icon ? "" : icon[0] === "/" ? "file://" + icon : Quickshell.iconPath(icon, true)
    Connections {
      target: look.win
      function onFrameSwapped() { if (look.win.width > 1) root.drawn(); }
    }
  }

  WarmWindow {
    name: "latency-test"
    turn: 0
    opened: root.warm && root.current !== null
    onOpenedChanged: if (!opened) pickerModel.reset()
    keyboardFocus: WlrKeyboardFocus.None
    content: root.warm ? look : null
  }
  Component { id: look; Look {} }

  LazyLoader {
    active: !root.warm && root.current !== null

    PanelWindow {
      anchors { top: true; bottom: true; left: true; right: true }
      exclusiveZone: 0
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "latency-test"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      Look { anchors.fill: parent; opacity: 0.004 }
    }
  }

  property string what: ""
  property real began: 0
  property var times: ({})
  function start(name) { what = name; began = Date.now(); }
  function drawn() {
    if (!what) return;
    (times[what] = times[what] ?? []).push(Date.now() - began);
    what = "";
  }

  property int step: 0
  property int round: 0
  readonly property var steps: [
    () => { root.start("the launcher opens"); root.current = root.launcher; },
    () => { root.start("a letter is typed"); pickerModel.textReplaced("a"); },
    () => { root.what = ""; root.current = null; },
    () => { root.start("a list opens, without its rows"); root.current = { name: "switch", lines: 15, rows: 9, due: true }; },
    () => { root.start("its rows come"); root.current = { name: "switch", lines: 15, prompt: "SWITCH:", index: true }; },
    () => { root.what = ""; root.current = null; },
  ]
  Timer {
    id: steady
    interval: 300
    repeat: true
    onTriggered: {
      root.steps[root.step]();
      root.step = (root.step + 1) % root.steps.length;
      if (root.step || ++root.round < 9) return;
      stop();
      console.warn(`RESULT ${root.apps.length} apps`); // console.log is not printed
      for (const name in root.times) {
        const [first, ...rest] = root.times[name];
        rest.sort((a, b) => a - b);
        console.warn(`RESULT ${name}: median ${rest[rest.length >> 1]} ms, worst ${rest[rest.length - 1]}, the very first ${first}`);
      }
      settle.start();
    }
  }
  Timer { id: settle; interval: 1500; onTriggered: console.warn("RESULT done") }
}
