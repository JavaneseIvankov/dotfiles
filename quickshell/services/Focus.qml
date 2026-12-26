pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// The one thing you do now, what is paused, and the tasks of the vault. It is kept in files,
// so that it is still there when the shell starts again. Tasks are read and written by
// scripts/tasks.sh; the rules are in utils/Focus.js, what can be typed in utils/Compose.js,
// and what the panel lists in utils/FocusPanel.js.
Singleton {
  id: root

  // Tests replace the program behind it.
  readonly property string control: Quickshell.env("SHELL_TASKS") || `${Quickshell.env("HOME")}/scripts/tasks.sh`

  // { name, id and path (of a task), since, began, minutes (0: no limit), vault (it is being
  // added there, and gets its id when that is done), parts (when its earlier stretches began) }
  property var now: null
  property var paused: [] // { name, id, path, spent, minutes, line, at, vault, parts }, the newest first
  property var closed: [] // { name, id, how: "done" or "cancelled", at } and its time as in `paused`, for when that was a mistake
  property var rest: null // a break of so long: { since, minutes }
  property real quiet: 0 // no questions until then
  // How it was before each of the last things that were done, the newest last, for undo():
  // { label, name, at, goesOn (what ran was not stopped by it), back (what the vault is told
  // then), task (as it was), made (one that was added) } and all of that.
  property var steps: []
  readonly property int mostSteps: 5
  // What started a while ago is not thrown away with its time, nor what came before it.
  readonly property var undoable: {
    const past = steps[steps.length - 1];
    return past && (past.label !== "start" || Utils.Focus.elapsed({ since: past.at }, at) < 10) ? past : null;
  }
  property var settings: Utils.Focus.DEFAULTS
  readonly property real at: Time.date.getTime()
  readonly property int elapsed: now ? Utils.Focus.elapsed(now, at) : 0
  readonly property string spent: now ? Utils.Focus.spent(now, at, settings.time) : ""
  readonly property bool over: now !== null && Utils.Focus.isOver(now, at)

  // Of today: { name, id ("" when only its time is kept), since, until, done, vault, void (it
  // was reset) }. Every day has a file of its own.
  property var log: []
  property string day: ""
  readonly property string yesterday: day ? Utils.Focus.dayBefore(day) : ""
  property var before: [] // the same of yesterday: a night does not end at midnight
  property var last: null // of those, also when that was before midnight
  property var owed: [] // time that the notes of the tasks do not have yet: utils/Focus.js
  // How long nothing has been chosen; -1 when that is no pause (any more), such as after a night.
  readonly property int between: !now && last ? Utils.Focus.pausedFor(last.until, at) : -1

  // A time as it is wanted: "42m" or "0:42".
  function length(minutes) {
    return Utils.Focus.length(minutes, settings.time);
  }

  // The last time you were gone for a while and came back, { since, until }, until you say what
  // that time was. What runs may have run on: `left` is when, as long as that is worth asking.
  property var away: null
  property real slept: 0 // the laptop did, or was off, and what ran ended then
  readonly property var left: Utils.Focus.left(state, at)

  property string front: "" // the title of the window in use, looked at now and then
  // For the rules.
  readonly property var state: ({ now: now, paused: paused, closed: closed, log: log, rest: rest, quiet: quiet, settings: settings, tasks: tasks, projects: projects,
    before: before, last: last, present: Presence.away ? 0 : Presence.since, away: away, slept: slept, front: front })

  // Until when the time is known to be right: the laptop may have slept since.
  property real seen: Date.now()

  // Answers since when, or 0 when there was nothing to write down.
  function note(done, until) {
    const from = Math.max(now?.began ?? 0, Utils.Focus.noted(state));
    if (!now || until <= from) return 0;
    // It may have ended before midnight.
    keepDays(before.concat(log, [Object.assign({ name: now.name, id: now.id, since: from, until: until, done: done }, now.vault ? { vault: true } : {})]));
    if (now.id) owe(now.id, [[from, until]], []);
    return from;
  }

  function keepLog(next) {
    log = next;
    book.setText(JSON.stringify(log) + "\n");
  }

  // Both days at once, after something in them was corrected.
  function keepDays(all) {
    const today = (one) => Utils.Focus.dayOf(one.until) >= day, old = all.filter((one) => !today(one));
    keepLog(all.filter(today));
    if (JSON.stringify(old) !== JSON.stringify(before)) {
      before = old;
      shelf.setText(JSON.stringify(before) + "\n");
    }
    last = all.reduce((found, one) => !found || one.until > found.until ? one : found, null);
  }

  // How long it was done, for what runs, waits or was closed.
  function count(one, minutes, less, more) {
    if (now && Utils.Focus.isOf(one, now)) keep(Utils.Focus.counted(now, minutes, less, more));
    const renew = (other) => other.spent !== undefined && Utils.Focus.isOf(one, other) ? Utils.Focus.counted(other, minutes, less, more) : other;
    paused = paused.map(renew);
    closed = closed.map(renew);
    keepRest();
  }

  // Time that has been, for something that was never started. `parts`: utils/Focus.js.
  function record(name, task, it, parts) {
    const was = snapshot("add", name, true), vault = !task && !!it && Utils.Focus.isForVault(it), id = task?.id ?? "";
    keepDays(Utils.Focus.mended(state, null, parts.map((one) => Object.assign({ name: name, id: id, since: one.since, until: one.until, done: false }, vault ? { vault: true } : {}))));
    count({ name: name, id: id }, Utils.Focus.sum(parts), 0, parts.map((one) => one.since));
    if (id) owe(id, parts.map((one) => [one.since, one.until]), []);
    if (vault) add(name, it);
    remember(was);
  }

  // An entry of the day becomes `next`, or is taken away without one. A removed one comes back
  // when `next` is the same.
  function mend(entry, next) {
    remember(snapshot(!next ? "remove" : entry.void ? "put back" : "change", entry.name, true));
    const minutes = Utils.Focus.minutesOf(entry), after = next ? Object.assign({ done: entry.done }, next) : null;
    keepDays(Utils.Focus.mended(state, entry, after));
    if (!entry.void) {
      count(entry, -minutes, entry.since, []);
      if (entry.id) owe(entry.id, [], [entry.since]);
    }
    if (!next) return;
    count(next, Utils.Focus.minutesOf(next), 0, [next.since]);
    if (next.id) owe(next.id, [[next.since, next.until]], [next.since]);
  }

  // Another day has another file.
  function turn(t) {
    const today = Utils.Focus.dayOf(t);
    if (day === today) return;
    steps = [];
    day = today;
    log = Utils.Focus.readLog(book.text());
    before = Utils.Focus.readLog(shelf.text());
    last = log[log.length - 1] ?? last;
  }

  function owe(id, add, drop) {
    owed = Utils.Focus.owe(owed, id, add, drop);
    keepRest();
    Qt.callLater(pay);
  }

  function keep(next) {
    now = next;
    file.setText(next ? JSON.stringify(next) + "\n" : "");
    if (next) pulse.setText(`${Date.now()}\n`);
  }

  function keepRest() {
    aside.setText(JSON.stringify({ paused: paused, closed: closed, rest: rest, quiet: quiet, settings: settings, owed: owed }) + "\n");
  }

  // `it` is what was read from the line, if anything was typed.
  function start(name, task, it) {
    const was = snapshot("start", name), t = Date.now(), next = Utils.Focus.begin(name, task, it || {}, state, t);
    stop("", Math.max(now?.began ?? 0, next.began));
    if (it && !task && Utils.Focus.isForVault(it)) {
      next.vault = true;
      add(name, it);
    }
    paused = paused.filter((one) => !Utils.Focus.same(one, next));
    away = null; // what came before is said, or does not matter
    rest = null;
    quiet = 0;
    keep(next);
    keepRest();
    remember(was);
  }

  // Its time stays, and so does a line about how to go on. `minutes`: how long the break is.
  function pause(line, minutes, at) {
    if (now) remember(snapshot("break", now.name));
    const t = at || Date.now();
    stop(line, t);
    rest = minutes ? { since: t, minutes: minutes } : null;
    keepRest();
  }

  // It ended when you went away. Or it went on without you, and that is all right.
  function pauseThen() {
    const then = left;
    if (then && now) pause("", 0, then.since);
    else if (then) mend(last, Object.assign({}, last, { until: then.since }));
    away = null;
  }

  function goneOn() {
    away = null;
    const next = Utils.Focus.reminder(state, Date.now());
    if (next) told = { moment: `${next.kind} ${next.moment}`, at: 0 }; // enough was asked for now
  }

  // The laptop slept or was off since then, or since a moment later: `then` is up to a minute old.
  function lapse(then) {
    slept = Math.max(then, now?.began ?? 0);
    stop("", slept);
    rest = null;
    steps = [];
    keepRest();
  }

  // What runs waits, from then on: something else may have taken its place a while ago.
  function stop(line, t) {
    if (!now) return;
    const from = note(false, t);
    paused = Utils.Focus.pausing(now, line, paused, t, from);
    keep(null);
  }

  function resume(one, it) {
    const was = snapshot("start", one.name), next = Utils.Focus.goOn(one, it, state, Date.now());
    stop("", Math.max(now?.began ?? 0, next.began));
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    away = null;
    rest = null;
    quiet = 0;
    keep(next);
    keepRest();
    remember(was);
  }

  // Out of the way, whether it is what runs, paused or only a task.
  function leave(name, id, done, ended) {
    const one = { name: name, id: id || "" }, t = ended || Date.now(), task = listed.find((other) => other.id === id);
    // Only the vault knows which day of it is done.
    remember(snapshot(done ? task?.every ? "finish, not in the vault" : "finish" : "cancel", name, !!now && !Utils.Focus.same(now, one), !id || done && task?.every ? [] : [["reset", id, name]]));
    let was = paused.find((other) => Utils.Focus.same(other, one));
    if (now && Utils.Focus.same(now, one)) {
      const from = note(done, t);
      was = Utils.Focus.pausing(now, "", [], t, from)[0];
      keep(null);
    }
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    // One that comes back is only done for this time.
    if (!done || !task?.every) closed = Utils.Focus.closing(one, done ? "done" : "cancelled", closed, Date.now(), Object.assign({ task: task }, was));
    keepRest();
    if (!id) return;
    gone = gone.concat([id]);
    ask([done ? "done" : "drop", id, name]);
  }

  function finish(name, id, ended) {
    leave(name, id, true, ended);
  }

  // It will not be done after all.
  function drop(name, id, ended) {
    leave(name, id, false, ended);
  }

  // What was finished or cancelled goes on: open in the vault, with the time it had. `one` is of `closed`.
  function startAgain(one, it) {
    const was = snapshot("start", one.name, false, one.id ? [[one.how === "done" ? "done" : "drop", one.id, one.name]] : []);
    putBack(one);
    if (one.id) ask(["reset", one.id, one.name]);
    const waits = paused.find((other) => Utils.Focus.same(other, one));
    if (waits) resume(waits, it);
    else start(one.name, tasks.find((task) => task.id === one.id) ?? null, it);
    remember(was);
  }

  // Before something is done, for undo().
  function snapshot(label, name, goesOn, back) {
    return { label: label, name: name, at: Date.now(), goesOn: !!goesOn, back: back || [], now: now, paused: paused, closed: closed, rest: rest, quiet: quiet, away: away, days: before.concat(log), under: steps };
  }

  // It is done. What it did on the way is a part of it, and not to be taken back on its own.
  function remember(was) {
    steps = was.under.concat([Object.assign({}, was, { under: null })]).slice(-mostSteps);
  }

  // As if the last thing had not been done. What ran goes on with the time it had then: what
  // passed since was no work. Answers when the stretch of the day began that came back, or 0.
  function undo() {
    if (!undoable) return 0;
    const all = before.concat(log), over = closed, { was, left } = Utils.Focus.takenBack(steps, Date.now());
    steps = left;
    paused = was.paused;
    closed = was.closed;
    rest = was.rest;
    quiet = was.quiet;
    away = was.away;
    keepDays(was.days);
    keep(was.now);
    Utils.Focus.turned(all, before.concat(log)).forEach((one) => owe(one.id, one.add, one.drop));
    was.back.forEach((words) => {
      if (words[0] === "reset") {
        const task = over.find((one) => one.id === words[1])?.task;
        gone = gone.filter((id) => id !== words[1]);
        if (task && !listed.includes(task)) listed = listed.filter((one) => one.id !== task.id).concat([task]); // until the vault answers
      } else if (words[0] !== "edit") gone = gone.concat([words[1]]);
      ask(words);
    });
    if (was.task) edited = Object.assign({}, edited, { [was.task.id]: was.task }); // until the vault answers
    if (was.made) unmake(was.made);
    keepRest();
    return was.days.find((one) => !one.void && !all.some((other) => !other.void && other.since === one.since && other.until === one.until && other.name === one.name))?.since ?? 0;
  }

  // The task that was added is cancelled: its note stays, and may have been written in since.
  // `known` are those with the same name that were there before.
  function unmake(made) {
    const one = listed.find((task) => task.title === made.title && !made.known.includes(task.id));
    if (one) {
      gone = gone.concat([one.id]);
      ask(["drop", one.id, one.title]);
    } else if (waiting.some((words) => words[0] === "add" && words[1] === made.title)) waiting = waiting.filter((words) => words[0] !== "add" || words[1] !== made.title);
    else if (doing[0] === "add" && doing[1] === made.title) unmade = unmade.concat([made]); // it gets its id now
  }

  function putBack(one) {
    const waits = Utils.Focus.reopened(one, state, Date.now());
    closed = closed.filter((other) => !Utils.Focus.same(other, one));
    gone = gone.filter((id) => id !== one.id);
    if (one.task && !listed.some((task) => task.id === one.id)) listed = listed.concat([one.task]); // until the vault answers
    if (waits) paused = [waits].concat(paused.filter((other) => !Utils.Focus.same(other, one))).slice(0, 5);
    keepLog(log.map((entry) => entry.done && Utils.Focus.isOf(entry, one) ? Object.assign({}, entry, { done: false }) : entry));
    keepRest();
  }

  // As if it had never begun. `found` is what utils/Focus.js says that changes.
  function reset(found) {
    const back = !found.id ? [] : found.status === "done" ? [["done", found.id, found.name]] : found.status === "cancelled" ? [["drop", found.id, found.name]]
      : found.status ? [["edit", found.id, found.name, "--set-status", "in_progress"]] : [];
    remember(snapshot("reset", found.name, !found.running, back));
    const one = { name: found.name, id: found.id };
    if (found.running) note(false, Date.now()); // the time has passed, but not for this
    const parts = Utils.Focus.stretches(one, state);
    if (found.running) {
      keep(null);
      rest = null;
    }
    // Of last night only what belongs to this count.
    keepDays(before.map((entry) => parts.includes(entry.since) && Utils.Focus.isOf(entry, one) ? Object.assign({}, entry, { void: true }) : entry)
      .concat(log.map((entry) => Utils.Focus.isOf(entry, one) ? Object.assign({}, entry, { void: true }) : entry)));
    if (one.id) owe(one.id, [], parts);
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    // Nothing else knows what is not in the vault.
    if (!one.id) {
      paused = Utils.Focus.pausing({ name: one.name, id: "", path: "", since: Date.now(), minutes: found.limit }, "", paused, Date.now());
      closed = closed.filter((other) => !Utils.Focus.same(other, one));
    }
    gone = gone.filter((id) => id !== one.id);
    keepRest();
    if (one.id && found.status) ask(["reset", one.id, one.name]);
  }

  // `found` is what utils/FocusPanel.js made of the changed line.
  function edit(task, found) {
    if (!found.said.length) return;
    const was = snapshot("change", found.task.title, true, task.id && found.flags.length ? [["edit", task.id, found.task.title].concat(Utils.Focus.reverting(task, found.flags))] : []);
    const old = { id: task.id, name: task.title }, name = found.task.title, vault = !task.id && Utils.Focus.isForVault(found.it);
    const more = Object.assign({ name: name }, found.task.minutes !== task.minutes ? { minutes: found.task.minutes } : {}, vault ? { vault: true } : {});
    const renew = (one) => Utils.Focus.same(one, old) ? Object.assign({}, one, more) : one;
    if (now) keep(renew(now));
    paused = paused.map(renew);
    keepRest();
    if (name !== old.name) keepLog(log.map((entry) => Utils.Focus.isOf(entry, old) ? Object.assign({}, entry, { name: name }) : entry));
    if (vault) add(name, found.it);
    else if (task.id && found.flags.length) {
      edited = Object.assign({}, edited, { [task.id]: found.task });
      ask(["edit", task.id, old.name].concat(found.flags));
    }
    remember(Object.assign(was, { task: task.id ? task : null, made: vault ? steps[steps.length - 1].made : null }));
  }

  function extend(minutes) {
    if (!now) return;
    remember(snapshot("more time", now.name, true));
    keep(Utils.Focus.extended(now, minutes, Date.now()));
  }

  function sooner(it) {
    if (!now) return;
    remember(snapshot("change", now.name, true));
    keep(Utils.Focus.sooner(now, it, state, Date.now()));
  }

  // This long from now on.
  function limit(minutes) {
    remember(snapshot("limit", now.name, true));
    keep(Object.assign({}, now, { minutes: Utils.Focus.elapsed(now, Date.now()) + minutes }));
  }

  function hush(minutes) {
    remember(snapshot("not working", "", true));
    quiet = Date.now() + minutes * 60000;
    rest = null;
    keepRest();
  }

  function set(name, value) {
    settings = Object.assign({}, settings, { [name]: value });
    keepRest();
  }

  // Whether what has this name and is no task is about to be one. Its time comes along, of last
  // night only what belongs to this count.
  function promise(title, vault) {
    const parts = Utils.Focus.stretches({ name: title, id: "" }, state);
    const mark = (one) => !one.id && one.name === title && !!one.vault !== vault ? Object.assign({}, one, { id: "", vault: vault }) : one;
    if (now && mark(now) !== now) keep(mark(now));
    paused = paused.map(mark);
    closed = closed.map(mark);
    keepDays(before.map((one) => parts.includes(one.since) ? mark(one) : one).concat(log.map(mark)));
    keepRest();
  }

  function add(title, it) {
    const was = snapshot("add", title, true);
    promise(title, true);
    ask(["add", title].concat(it ? Utils.Focus.details(it, Date.now()) : []));
    remember(Object.assign(was, { made: { title: title, known: listed.filter((task) => task.title === title).map((task) => task.id) } }));
  }

  function move(task, it) {
    const flags = Utils.Focus.moving(task, it, Date.now()), back = Utils.Focus.reverting(task, flags);
    remember(Object.assign(snapshot("move", task.title, true, back.length ? [["edit", task.id, task.title].concat(back)] : []), { task: task }));
    ask(["edit", task.id, task.title].concat(flags));
  }

  function park(text) {
    Quickshell.execDetached([control, "park", text]);
  }

  function open(path) {
    Commands.launch([control, "open", path], "", false);
  }

  // ------------------------------------------------------------------ the small card

  // What the card below the bar says for a minute, or null: utils/Focus.js.
  property var card: null
  property var told: ({ moment: "", at: 0 })

  // The same moment is only said once. During a call, or while something else is open, it
  // waits until that is over.
  function consider() {
    const t = Date.now(), found = Presence.away ? null : Utils.Focus.reminder(state, t), open = MenuRequests.current;
    const moment = found ? `${found.kind} ${found.moment}` : "";
    if (found && open?.name === "focus") told = { moment: moment, at: 0 }; // it is all in there
    else if (found && told.moment !== moment && !open && !Audio.micUsed) told = { moment: moment, at: t };
    if (!found || told.moment !== moment || open || Audio.micUsed || t - told.at >= 55000) {
      card = null;
      return;
    }
    if (found.kind === "ask") look();
    card = Utils.Focus.card(found.kind, state, t);
  }

  function act(name) {
    told = { moment: told.moment, at: 0 };
    card = null;
    if (name === "more") extend(10);
    else if (name === "break") pause("", 10);
    else if (name === "left") pauseThen();
    else if (name === "keep") goneOn();
    else if (name === "resume") resume(paused[0], null);
    else if (name === "rest") {
      rest = { since: rest.since, minutes: Utils.Focus.elapsed(rest, Date.now()) + 5 };
      keepRest();
    } else if (name === "quiet") hush(60);
    else if (name === "guess" || name === "since") {
      const one = Utils.Focus.guess(state), it = name === "since" ? { ago: Utils.Focus.offered(state, Date.now(), one) } : {};
      if (one.spent === undefined) start(one.title, one, it);
      else resume(one, it);
    } else if (name === "open") MenuRequests.toggle("focus");
  }

  function look() {
    const here = Niri.state.workspaces.find((one) => one.is_focused);
    front = Niri.state.windows.find((one) => one.id === here?.active_window_id)?.title ?? "";
  }

  // Each minute. When more than that has passed the laptop slept, or the clock was wrong:
  // that was no work.
  function tick() {
    const t = Date.now(), passed = t - seen, before = seen;
    seen = t;
    if (passed > 180000) {
      if (now) lapse(before);
      Presence.reset();
    } else if (passed < -60000) {
      if (now) keep(Object.assign({}, now, { since: now.since + passed, began: now.began + passed }));
      const back = (one) => Object.assign({}, one, { since: one.since + passed, until: one.until + passed });
      log = log.map(back);
      if (last) last = back(last);
      rest = null;
      quiet = 0;
      steps = [];
      away = null;
      Presence.reset();
    }
    turn(t);
    if (now) pulse.setText(`${t}\n`);
    consider();
  }

  Connections {
    target: Presence
    function onReturned(left) {
      root.tick(); // it may have slept
      root.away = Utils.Focus.back(root.away, left, root.settings, Date.now());
    }
  }

  onAtChanged: tick()
  onStateChanged: Qt.callLater(consider)
  Connections {
    target: Audio
    function onMicUsedChanged() { root.consider(); }
  }
  // The windows may be known only after the question is there. Once one is, the guess stays:
  // on the way to the card the pointer may bring another window forward.
  Connections {
    target: Niri
    function onStateChanged() { if (root.card?.kind === "ask" && !root.front) root.consider(); }
  }
  Connections {
    target: MenuRequests
    function onCurrentChanged() { root.consider(); }
  }

  // ------------------------------------------------------------------ the vault

  property var listed: [] // as the vault says
  property var gone: [] // done or dropped here, and the vault does not know yet
  property var edited: ({}) // by id, the same
  property var unmade: [] // added and taken back before it was there
  readonly property var tasks: listed.filter((task) => !gone.includes(task.id)).map((task) => edited[task.id] ?? task)
  property var projects: []
  property string status: "starting" // "ok", "failed"
  property real readAt: 0 // when `listed` was right
  property var waiting: [] // for the one at work
  property var doing: [] // what that is
  property var sent: null // the time that is being written
  property bool answered: false

  // The list shown meanwhile is the one from last time.
  function refresh() {
    look();
    if (!worker.running) ask(["list"]);
    pay();
  }

  // The time that was tracked, in the note of its task. What fails is tried again with the
  // next one, or when the panel is opened.
  function pay() {
    owed.filter((one) => ![doing].concat(waiting).some((words) => words[0] === "track" && words[1] === one.id)).forEach((one) => ask(["track", one.id]));
  }

  function ask(words) {
    waiting = waiting.concat([words]);
    work();
  }

  function work() {
    if (worker.running || !waiting.length) return;
    doing = waiting[0];
    waiting = waiting.slice(1);
    sent = doing[0] === "track" ? owed.find((one) => one.id === doing[1]) ?? null : null;
    if (doing[0] === "track" && !sent) return idle(); // it was reset meanwhile
    worker.command = [control, "--projects"].concat(doing, sent ? Utils.Focus.owedWords(sent) : []);
    answered = false;
    worker.running = true;
  }

  function idle() {
    doing = [];
    if (waiting.length) return void Qt.callLater(work);
    gone = [];
    edited = {};
  }

  // The vault knows best what a task is called and where its note is.
  function follow(found) {
    const renew = (one) => {
      const task = found.find((other) => one.vault ? other.title === one.name : one.id && other.id === one.id);
      if (!task || waiting.length && !one.vault || task.id === one.id && task.title === one.name && task.path === one.path) return one;
      return Object.assign({}, one, { name: task.title, id: task.id, path: task.path, vault: false });
    };
    const next = now ? renew(now) : null, others = paused.map(renew), days = before.concat(log);
    const entries = days.map((one) => {
      const same = renew(one);
      return same === one || same.id === one.id && same.name === one.name ? one : Object.assign({}, one, { name: same.name, id: same.id, vault: undefined });
    });
    if (entries.some((one, i) => one !== days[i])) keepDays(entries);
    entries.forEach((one, i) => { if (one.id && !days[i].id && !one.void) owe(one.id, [[one.since, one.until]], []); });
    const open = closed.map(renew).filter((one) => !one.id || gone.includes(one.id) || !found.some((task) => task.id === one.id));
    if (next !== now) keep(next);
    if (others.every((one, i) => one === paused[i]) && open.length === closed.length) return;
    paused = others;
    closed = open;
    keepRest();
  }

  Process {
    id: worker
    stdout: StdioCollector { id: answer }
    onExited: (code) => {
      root.answered = true;
      const words = root.doing;
      if (words[0] === "track") {
        if (code === 0) root.owed = Utils.Focus.paid(root.owed, root.sent);
        root.keepRest();
        if (code === 0) Qt.callLater(root.pay); // what came while it was being written
        return;
      }
      if (words[0] === "add" && code !== 0) root.promise(words[1], false);
      // It is not done after all, so its time waits.
      const refused = code !== 0 && ["done", "drop"].includes(words[0]) ? root.closed.find((one) => one.id === words[1]) : null;
      if (refused) root.putBack(refused);
      const found = code === 0 ? Utils.Focus.parseVault(answer.text) : null;
      if (found) {
        root.listed = found.tasks;
        root.readAt = Date.now();
        root.projects = found.projects;
        root.follow(found.tasks);
        const over = root.unmade;
        root.unmade = [];
        over.forEach((made) => root.unmake(made));
      }
      root.status = found ? "ok" : "failed";
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: {
      if (running) return;
      if (!root.answered) root.status = "failed";
      root.idle();
    }
  }

  component Kept: FileView {
    blockLoading: true
    blockAllReads: true // or right after the day has turned it still says what is in the file before
    printErrors: false
  }

  readonly property string folder: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell`
  Kept { id: file; path: `${root.folder}/now.json` }
  Kept { id: aside; path: `${root.folder}/focus.json` }
  Kept { id: book; path: root.day ? `${root.folder}/days/${root.day}.json` : "" }
  Kept { id: shelf; path: root.day ? `${root.folder}/days/${root.yesterday}.json` : "" }
  Kept { id: pulse; path: `${root.folder}/now.seen` } // until when it surely went on

  Component.onCompleted: {
    const t = Date.now(), others = Utils.Focus.readRest(aside.text(), t), alive = Number(pulse.text().trim());
    paused = others.paused;
    closed = others.closed;
    rest = others.rest;
    quiet = others.quiet;
    settings = others.settings;
    owed = others.owed;
    now = Utils.Focus.read(file.text());
    // Switched off meanwhile, maybe on another day.
    const off = now && alive >= now.began && t - alive > 180000;
    turn(off ? alive : t);
    if (off) lapse(alive);
    turn(t);
    refresh();
  }
}
