import QtQuick
import Quickshell
import qs.services
import qs.utils as Utils

// Says it when the battery runs out, whether there is a bar or not. As a critical message it
// comes through while something is being done, and it stays until it is closed.
Scope {
  id: root

  property int told: 100
  readonly property int percent: Battery.percent
  readonly property bool drains: Battery.present && !Battery.plugged

  onPercentChanged: Qt.callLater(consider)
  onDrainsChanged: Qt.callLater(consider)
  Component.onCompleted: consider()

  function consider() {
    if (Battery.present) told = Utils.Battery.known(percent, told);
    const level = drains ? Utils.Battery.warning(percent, told) : 0;
    if (!level) return;
    told = level;
    Quickshell.execDetached(["notify-send", "--urgency=critical", "--app-name=Battery", `Battery ${percent}%`, [Battery.remaining, "Plug in the charger"].filter(Boolean).join(". ")]);
  }
}
