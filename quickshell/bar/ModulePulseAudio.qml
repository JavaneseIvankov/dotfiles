import QtQuick
import Quickshell
import Quickshell.Io
import "Format.js" as F

// waybar pulseaudio: format "{volume}% {icon} {format_source}",
// format-muted "\u{F075F} {format_source}", on-click pavucontrol.
Module {
  id: root

  property int volume: 0
  property bool muted: false
  property int sourceVolume: 0
  property bool sourceMuted: false

  text: F.pulseText({
    volume: root.volume,
    muted: root.muted,
    sourceVolume: root.sourceVolume,
    sourceMuted: root.sourceMuted
  })

  property Process sampler: Process {
    id: sampler
    // wpctl covers both PipeWire and pulseaudio-alsa sinks.
    command: ["sh", "-c",
      "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null; echo ---; "
      + "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var parts = String(text).split("---");
        var sink = F.parseWpctlVolume(parts[0]);
        if (sink) { root.volume = sink.volume; root.muted = sink.muted; }
        var src = F.parseWpctlVolume(parts.length > 1 ? parts[1] : "");
        if (src) { root.sourceVolume = src.volume; root.sourceMuted = src.muted; }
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

  MouseArea {
    anchors.fill: parent
    onClicked: Quickshell.execDetached(["pavucontrol"])
  }
}
