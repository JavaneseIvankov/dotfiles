import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
pragma ComponentBehavior: Bound


// waybar tray: SNI items, 10px spacing, ~21px icons.
// Quickshell 0.3.2 ships the SystemTray service (Quickshell.Services.SystemTray),
// so real tray icons render here; nothing is faked when the tray is empty.
Row {
  id: root

  spacing: 10
  visible: SystemTray.items.values.length > 0

  Repeater {
    model: SystemTray.items

    delegate: Image {
      id: trayIcon

      required property var modelData

      width: 21
      height: 21
      sourceSize.width: 21
      sourceSize.height: 21
      fillMode: Image.PreserveAspectFit
      source: Quickshell.iconPath(trayIcon.modelData.icon, true)

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: (mouse) => {
          if (mouse.button === Qt.LeftButton) trayIcon.modelData.activate();
          else if (mouse.button === Qt.MiddleButton) trayIcon.modelData.secondaryActivate();
        }
      }
    }
  }
}
