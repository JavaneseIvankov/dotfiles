pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  // The kernel does not announce changes, so look only while someone watches.
  property bool watched: false
  property int percent: 0
  property bool available: false

  function set(value) {
    percent = Math.max(1, Math.min(100, Math.round(value)));
    writer.restart();
  }

  // Dragging a slider changes the value many times; write it a few times.
  Timer {
    id: writer
    interval: 40
    onTriggered: Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", `${root.percent}%`])
  }

  Process {
    id: reader
    running: true
    command: ["brightnessctl", "--class=backlight", "-m"]
    stdout: StdioCollector {
      onStreamFinished: {
        const match = /,(\d+)%,/.exec(text);
        root.available = !!match;
        if (match && !writer.running) root.percent = Number(match[1]);
      }
    }
  }

  Timer {
    interval: 1500
    running: root.watched
    repeat: true
    triggeredOnStart: true
    onTriggered: reader.running = true
  }
}
