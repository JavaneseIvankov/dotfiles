pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// CPU, memory and temperature, read from /proc and /sys without starting anything.
Singleton {
  id: root

  readonly property int highPercent: 85
  readonly property int highSeconds: 10
  readonly property int hotCelsius: 80

  // Set while the System tab is open. Nobody else looks when there is no bar.
  property bool watched: false
  property int cpu: 0
  property int memory: 0
  property int temperature: 0
  // Only after a while, so a short burst does not flash in the bar.
  property bool cpuHigh: false
  property bool memoryHigh: false
  readonly property bool hot: temperature >= hotCelsius

  property int samples: 0
  property var lastCpu: null
  property real cpuSince: 0
  property real memorySince: 0

  function sample() {
    stat.reload();
    meminfo.reload();
    thermal.reload();
    const now = Date.now();
    samples++;
    const next = Utils.Format.parseProcStat(stat.text());
    if (next && lastCpu) cpu = Utils.Format.cpuUsage(lastCpu, next);
    lastCpu = next;
    memory = Utils.Format.memoryPercent(Utils.Format.parseMeminfo(meminfo.text()));
    temperature = Math.round((Number(thermal.text()) || 0) / 1000);
    cpuSince = cpu > highPercent ? cpuSince || now : 0;
    memorySince = memory > highPercent ? memorySince || now : 0;
    cpuHigh = cpuSince > 0 && now - cpuSince >= highSeconds * 1000;
    memoryHigh = memorySince > 0 && now - memorySince >= highSeconds * 1000;
  }

  FileView { id: stat; path: "/proc/stat"; blockAllReads: true }
  FileView { id: meminfo; path: "/proc/meminfo"; blockAllReads: true }
  FileView { id: thermal; path: finder.path; blockAllReads: true; printErrors: false }

  // The number of the CPU's own sensor differs per boot.
  Process {
    id: finder
    property string path: Quickshell.env("SHELL_THERMAL") || ""
    running: path === ""
    command: ["sh", "-c", "for t in x86_pkg_temp TCPU acpitz; do f=$(grep -lx $t /sys/class/thermal/thermal_zone*/type | head -1); [ -n \"$f\" ] && { echo \"${f%type}temp\"; exit; }; done"]
    stdout: StdioCollector {
      onStreamFinished: finder.path = text.trim()
    }
  }

  Timer {
    // CPU use needs two readings: the first ones come quickly.
    interval: root.samples < 3 ? 400 : 3000
    running: root.watched || BarState.shown
    repeat: true
    triggeredOnStart: true
    // Use over a pause says nothing about now.
    onRunningChanged: {
      if (!running) return;
      root.samples = 0;
      root.lastCpu = null;
      root.cpu = 0;
      root.cpuSince = 0;
      root.memorySince = 0;
      root.cpuHigh = false;
      root.memoryHigh = false;
    }
    onTriggered: root.sample()
  }
}
