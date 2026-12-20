import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar memory: format "{}% ".
BarModule {
  id: root

  text: Utils.Format.memoryText(Memory.percent)

}
