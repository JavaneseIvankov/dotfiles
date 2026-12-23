import QtQuick
import Quickshell
import qs.modules.bar

pragma ComponentBehavior: Bound

// Per-output composition unit. ShellRoot instantiates one for each enabled screen.
Scope {
  id: screenState

  required property var modelData
  required property var leader
  required property var picker
  required property var sidebar
  readonly property string output: modelData ? modelData.name : ""

  Bar {
    modelData: screenState.modelData
    output: screenState.output
    leader: screenState.leader
    picker: screenState.picker
    sidebar: screenState.sidebar
  }
}
