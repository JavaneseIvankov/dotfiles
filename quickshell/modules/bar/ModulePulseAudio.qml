import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar pulseaudio: format "{volume}% {icon} {format_source}",
// format-muted "󰝟 {format_source}", on-click pavucontrol.
BarModule {
  text: Utils.Format.pulseText({
    volume: Audio.volume,
    muted: Audio.muted,
    sourceVolume: Audio.sourceVolume,
    sourceMuted: Audio.sourceMuted
  })

  MouseArea {
    anchors.fill: parent
    onClicked: Audio.openMixer()
  }
}
