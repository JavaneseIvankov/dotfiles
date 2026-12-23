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

  // When it was last changed here, and when the answer on its way was asked for.
  property real changedAt: 0
  property real askedAt: 0

  function set(value) {
    percent = Math.max(1, Math.min(100, Math.round(value)));
    changedAt = Date.now();
    if (!writer.running) writer.start();
  }

  function read() {
    if (reader.running) return;
    askedAt = Date.now();
    reader.running = true;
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
        // An answer from before the last change, or while it is being written, is old.
        if (match && (!root.changedAt || root.askedAt >= root.changedAt + 200)) root.percent = Number(match[1]);
      }
    }
  }

  Timer {
    interval: 1500
    running: root.watched
    repeat: true
    triggeredOnStart: true
    onTriggered: root.read()
  }
}
