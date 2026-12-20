import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar temperature: format "{temperatureC}\u00b0C {icon}", critical-threshold 80.
BarModule {
  id: root

  text: Utils.Format.temperatureText(Temperature.celsius)
  // waybar/style.css defines no colour for the temperature module, so the
  // critical threshold stays a computed state only (format-critical is
  // commented out in config.niri.jsonc).
  readonly property bool critical: Utils.Format.temperatureCritical(Temperature.celsius, Temperature.criticalThreshold)

}
