pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// The one thing you do now, since when, and the tasks of the vault. What runs is kept in a
// file, so that it is still there when the shell starts again. Tasks are read and written
// by scripts/tasks.sh; the rules are in utils/Focus.js.
Singleton {
  id: root

  // Tests replace the program behind it.
  readonly property string control: Quickshell.env("SHELL_TASKS") || `${Quickshell.env("HOME")}/scripts/tasks.sh`

  property var now: null // { name, id and path (of a task), since, minutes (0: no limit) }
  readonly property real at: Time.date.getTime()
  readonly property string spent: now ? Utils.Focus.spent(now, at) : ""
  readonly property bool over: now !== null && Utils.Focus.isOver(now, at)

  property var log: [] // of today: { name, since, until, done }
  readonly property var last: log[log.length - 1] ?? null
  // How long nothing has been chosen.
  // 0 also when that is no pause any more, such as after a night.
  readonly property int between: !now && last ? Utils.Focus.pause(last.until, at) : 0

  function note(done) {
    if (!now) return;
    log = log.concat([{ name: now.name, since: now.since, until: Date.now(), done: done }]);
    book.setText(JSON.stringify(log) + "\n");
  }

  property var listed: [] // as the vault says
  property var finished: [] // done here, and the vault does not know yet
  readonly property var tasks: listed.filter((task) => !finished.includes(task.id))
  property string status: "starting" // "ok", "failed"
  property var waiting: [] // for the one at work
  property bool answered: false

  function keep(next) {
    now = next;
    file.setText(next ? JSON.stringify(next) + "\n" : "");
  }

  function start(name, task, minutes) {
    note(false);
    keep({ name: name, id: task?.id ?? "", path: task?.path ?? "", since: Date.now(), minutes: minutes || 0 });
  }

  // This long from now on.
  function limit(minutes) {
    keep(Object.assign({}, now, { minutes: Utils.Focus.elapsed(now, Date.now()) + minutes }));
  }

  function stop(done) {
    note(!!done);
    keep(null);
  }

  // Something that was only typed is just over.
  function finish(name, id) {
    if (now && (id ? now.id === id : now.name === name)) stop(true);
    if (!id) return;
    finished = finished.concat([id]);
    ask(["done", id, name]);
  }

  function add(title) {
    ask(["add", title]);
  }

  function open(path) {
    Commands.launch([control, "open", path], "", false);
  }

  // The list shown meanwhile is the one from last time.
  function refresh() {
    if (!worker.running) ask(["list"]);
  }

  function ask(words) {
    waiting = waiting.concat([words]);
    work();
  }

  function work() {
    if (worker.running || !waiting.length) return;
    worker.command = [control].concat(waiting[0]);
    waiting = waiting.slice(1);
    answered = false;
    worker.running = true;
  }

  Process {
    id: worker
    stdout: StdioCollector { id: answer }
    onExited: (code) => {
      root.answered = true;
      const list = code === 0 ? Utils.Focus.parseTasks(answer.text) : null;
      if (list) root.listed = list;
      root.status = list ? "ok" : "failed";
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: {
      if (running) return;
      if (!root.answered) root.status = "failed";
      if (root.waiting.length) Qt.callLater(root.work);
      else root.finished = [];
    }
  }

  FileView {
    id: file
    path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/now.json`
    blockLoading: true
    printErrors: false
  }

  FileView {
    id: book
    path: file.path.replace("now.json", "day.json")
    blockLoading: true
    printErrors: false
  }

  Component.onCompleted: {
    log = Utils.Focus.readLog(book.text(), Date.now());
    now = Utils.Focus.read(file.text());
    refresh();
  }
}
