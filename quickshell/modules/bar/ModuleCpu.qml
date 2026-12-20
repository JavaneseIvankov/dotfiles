import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar cpu: format "{usage}% ", tooltip false.
BarModule {
  id: root

  text: Utils.Format.cpuText(Cpu.usage)

}
