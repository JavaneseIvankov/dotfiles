pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils as Utils

// The chosen theme. scripts/theme.sh writes which file it is; saving that file shows
// at once. shell.qml hands the values to components/Tokens.qml.
Singleton {
  id: root

  readonly property string file: choice.text().trim() // empty: as Tokens.qml has it
  readonly property var theme: {
    if (!file) return { values: {}, problems: [] };
    const read = Utils.Theme.parse(content.text());
    if (read.values.picture) read.values.picture = Utils.Format.fileUrl(read.values.picture.replace(/^~(?=\/)/, Quickshell.env("HOME")));
    return read;
  }
  onThemeChanged: if (theme.problems.length) console.warn(`theme: ${file}: ${theme.problems.join("; ")}`)

  function reload() {
    choice.reload();
    content.reload();
  }

  FileView {
    id: choice
    path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/theme`
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }

  FileView {
    id: content
    path: root.file
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }
}
