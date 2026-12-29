import Quickshell
import Quickshell.Io

// A small file with something that was chosen, such as the bar or the theme. The scripts
// write it, so it is read again when it changes. What services/Focus.qml keeps is not read
// back like this: that would bring an old list over the one in memory.
FileView {
  required property string name

  path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/${name}`
  blockLoading: true
  watchChanges: true
  printErrors: false
  onFileChanged: reload()
}
