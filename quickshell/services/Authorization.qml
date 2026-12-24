pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

pragma ComponentBehavior: Bound

// Programs that need an administrator ask polkit, and polkit asks whoever registered
// for this session: only one can. Off until chosen, so that it does not get in the way
// of another one: scripts/polkit.sh use quickshell|other
// The password goes to polkit and nowhere else: never into a log or an IPC answer.
Singleton {
  id: root

  readonly property bool chosen: choice.text().trim() === "quickshell"
  readonly property var registration: agent.item
  readonly property bool registered: registration?.isRegistered ?? false

  // Quickshell 0.3.2 forgets an open request when a second one comes, and that program
  // would wait for ever. So they are all kept here. The newest has to be answered first:
  // when an older one ends, Quickshell throws away whichever it thinks is open.
  property var open: []
  readonly property var flow: open[open.length - 1] ?? null
  readonly property var newest: registration?.flow ?? null

  function settle() {
    const left = open.filter((one) => one?.isCompleted === false); // undefined: deleted by Quickshell
    if (newest && !newest.isCompleted && !left.includes(newest)) left.push(newest);
    open = left;
  }

  function refuse(one) {
    if (one?.isCompleted === false) one.cancelAuthenticationRequest();
  }

  // An older one that ends first (it was already being checked) makes Quickshell throw
  // the newest away without an answer. It still exists at this moment, so refuse it.
  property var before: null

  onNewestChanged: {
    const lost = before;
    before = newest;
    if (!newest) refuse(lost);
    // Any administrator may answer. If this user is one, it is their password.
    const me = newest?.identities.find((identity) => identity.string === Quickshell.env("USER"));
    if (me && newest.selectedIdentity !== me) newest.selectedIdentity = me;
    settle();
  }

  // Given up while requests are open: Quickshell only refuses the one it still knows.
  onRegistrationChanged: if (!registration) for (const one of open.slice()) refuse(one);

  Connections {
    target: root.flow
    function onIsCompletedChanged() { root.settle(); }
  }

  function reload() {
    choice.reload();
  }

  FileView {
    id: choice
    path: `${Quickshell.env("XDG_STATE_HOME") || `${Quickshell.env("HOME")}/.local/state`}/dotfiles-shell/polkit`
    blockLoading: true
    printErrors: false
  }

  LazyLoader {
    id: agent
    active: root.chosen

    PolkitAgent {}
  }
}
