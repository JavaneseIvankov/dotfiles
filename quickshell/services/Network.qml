pragma Singleton

import Quickshell
import Quickshell.Networking

Singleton {
  id: root

  readonly property var device: Networking.devices.values.find((d) => d.connected) ?? null
  readonly property bool available: Networking.backend !== NetworkBackendType.None && Networking.devices.values.length > 0
  readonly property bool online: device !== null
  readonly property var wifi: device?.type === DeviceType.Wifi ? device.networks.values.find((n) => n.connected) ?? null : null
  readonly property string label: !online ? "offline"
    : wifi ? `${wifi.name}  ${Math.round(wifi.signalStrength * 100)}%`
    : device.type === DeviceType.Wifi ? "Wi-Fi" : "wired"

  function openSettings() {
    Commands.run("nm-connection-editor");
  }
}
