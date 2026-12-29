pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Dictation state and controls, through the script the other buttons use too.
Singleton {
  id: root

  readonly property string control: Quickshell.env("SHELL_DICTATION") || `${Quickshell.env("HOME")}/scripts/dictation-ctl`
  property string state: "idle" // idle | id | en | transcribing
  readonly property bool recording: state === "id" || state === "en"
  readonly property bool transcribing: state === "transcribing"
  readonly property bool busy: recording || transcribing
  readonly property string language: state === "en" ? "English" : state === "id" ? "Multilingual" : ""
  property bool single: false // only one instance here: it answers to both clicks
  property int seconds: 0

  onStateChanged: seconds = 0

  function toggle(language) {
    Quickshell.execDetached([root.control, "toggle", language]);
  }

  function cancel() {
    Quickshell.execDetached([root.control, "cancel"]);
  }

  Process {
    id: stream
    command: [root.control, "waybar"]
    running: BarState.enabled && !restart.running
    stdout: SplitParser {
      onRead: (line) => {
        try {
          const status = JSON.parse(line);
          root.state = status.alt || "idle";
          if (root.state === "idle") root.single = status.single === true;
        } catch (error) {
          console.warn("dictation: not a status: " + error);
        }
      }
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: {
      if (running || restart.running) return;
      root.state = "idle";
      if (BarState.enabled) restart.restart();
    }
  }

  Timer { id: restart; interval: 5000 }
  Timer { interval: 1000; repeat: true; running: root.recording; onTriggered: root.seconds++ }
}
