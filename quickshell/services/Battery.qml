pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import qs.utils 1.0 as Utils

Singleton {
  id: root

  readonly property var device: UPower.displayDevice
  readonly property bool present: !!device?.ready && device.isLaptopBattery
  readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
  readonly property bool plugged: !UPower.onBattery
  readonly property bool charging: device?.state === UPowerDeviceState.Charging
  readonly property bool low: present && !plugged && percent < 30
  readonly property bool critical: present && !plugged && percent < 15
  readonly property string remaining: {
    const seconds = charging ? device.timeToFull : plugged ? 0 : device?.timeToEmpty ?? 0;
    return seconds > 0 ? `${Utils.Format.duration(seconds)} ${charging ? "to full" : "left"}` : "";
  }
  readonly property string status: [charging ? "charging" : plugged ? "plugged in" : "", remaining].filter(Boolean).join(", ")
}
