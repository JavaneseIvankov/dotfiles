pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  property int percent: 0

  Process {
    id: sampler
    command: ["sh", "-c", "cat /proc/meminfo"]
    stdout: StdioCollector {
      onStreamFinished: {
        var info = Utils.Format.parseMeminfo(text);
        if (info) root.percent = Utils.Format.memoryPercent(info);
      }
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
