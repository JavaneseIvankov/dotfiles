import QtQuick
import Quickshell.Io
import "Format.js" as F

// waybar cpu: format "{usage}% ", tooltip false.
Module {
  id: root

  property var prevSample: null
  property int usage: 0

  text: F.cpuText(root.usage)

  property Process sampler: Process {
    id: sampler
    command: ["sh", "-c", "head -1 /proc/stat"]
    stdout: StdioCollector {
      onStreamFinished: {
        var cur = F.parseProcStat(text);
        if (!cur) return;
        if (root.prevSample) root.usage = F.cpuUsage(root.prevSample, cur);
        root.prevSample = cur;
      }
    }
  }

  property Timer poll: Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
