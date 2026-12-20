import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar mpd: format with stateIcon/flags/artist-album-title/times/position,
// format-stopped, format-disconnected. No mpc binary needed: speaks the MPD
// protocol directly over TCP; any failure degrades to "Disconnected".
BarModule {
  id: root

  text: Utils.Format.mpdText(Mpd.status)

}
