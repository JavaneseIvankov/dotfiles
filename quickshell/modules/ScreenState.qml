import QtQuick
import Quickshell
import qs.modules.bar

pragma ComponentBehavior: Bound

// Per-output composition unit. ShellRoot instantiates one for each enabled screen.
Scope {
  id: screenState

  required property var modelData
  readonly property string output: modelData ? modelData.name : ""

  Bar {
    modelData: screenState.modelData
    output: screenState.output
  }
}
