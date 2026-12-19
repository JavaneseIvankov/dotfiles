import QtQuick
import Quickshell.Io
import "Format.js" as F

// waybar memory: format "{}% ".
Module {
  id: root

  property int percent: 0

  text: F.memoryText(root.percent)

  property Process sampler: Process {
    id: sampler
    command: ["sh", "-c", "cat /proc/meminfo"]
    stdout: StdioCollector {
      onStreamFinished: {
        var info = F.parseMeminfo(text);
        if (!info) return;
        root.percent = F.memoryPercent(info);
      }
    }
  }

  property Timer poll: Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
