import QtQuick
import qs.services
import qs.utils as Utils

// What you do now, and what you could do. Also a panel of its own (Super+T). What a line
// means is in utils/Compose.js, what is listed for it in utils/FocusPanel.js.
//
// Enter means one thing at a time: in the list it starts the chosen row now, below an order
// it does what the sentence says, and in a list of its own (`page`) it changes the row. What
// runs is no row: it stands above the list with its own keys, break and finish, whatever row
// is chosen. All the rest that can be done with something is one step further, in "more".
Mode {
  id: root
  key: ".t"
  name: "Now"
  about: "The one thing you do, and your tasks"
  hint: step ? step.hint ?? "what is it called?" : Focus.now ? "another task" : "what are you doing?"
  empty: Focus.status === "ok" ? "No tasks. Type what you want to do" : Focus.status === "starting" ? "Looking for tasks…" : "The tasks cannot be read. Type what you want to do"
  keepOrder: true
  asks: true
  reads: true
  few: 6
  help: step ? "" : warns ? `Your tasks as of ${Utils.Focus.clock(Focus.readAt)}. They cannot be read now` : "50m   due fri 14:00   +project   / to filter   log   settings"
  warns: !step && Focus.status === "failed" && Focus.tasks.length > 0
  // The time-away prompt can survive a suspend that paused the running task.
  unpicked: !step && (Focus.now !== null || Focus.left !== null)
  readonly property var log: Focus.log.filter((one) => !one.void)
  day: step || !Focus.now && (Focus.between < 0 || !log.length) ? null : { log: log, gaps: gaps, at: Focus.at, length: Focus.length,
    now: Focus.now ? { name: Focus.now.name, since: Focus.now.began, text: Focus.spent + (Focus.now.minutes && !Focus.over ? ` of ${Focus.length(Focus.now.minutes)}` : ""), over: Focus.over, alone: Utils.Focus.isTimeOnly(Focus.now) } : null }
  // What was not tracked, the same way.
  readonly property var gaps: Utils.Focus.gaps(Focus.state, Focus.at, Activity.known)
  // Between two things: how many have waited meanwhile. They are in the sidebar.
  readonly property int waited: AiSessions.sessions.filter((one) => one.state === "needs" || Utils.Sessions.isNew(one)).length + Notifications.latest.length
  foot: Focus.now || step || !waited ? null : { text: `${waited} waiting for you`, key: "super+a", asks: "waiting" }

  function opened() {
    step = null;
    Focus.tick(); // the laptop may have slept until just now
    Focus.refresh();
    Activity.refresh();
  }

  function page(query) {
    return step ? "" : Utils.FocusPanel.page(query, Focus.state, Focus.at);
  }

  function rows(filter, query) {
    if (step?.list) return step.more.map((one) => ({ id: "choice:" + one.key, kind: "choice", label: one.title, note: one.unkeyed ? "" : one.key, mark: "", action: one }));
    if (step?.setting) return Utils.FocusPanel.setRows(step.setting, query, Focus.state, Focus.at);
    if (step?.stretch) return Utils.FocusPanel.mendRows(step.stretch, query, Focus.state, Focus.at);
    if (step) return step.found ? Utils.FocusPanel.resetRows(step.found, Focus.settings.time) : Utils.FocusPanel.editRows(step.task, step.text, query, Focus.state, Focus.at);
    return Utils.FocusPanel.rows(Focus.state, query, Focus.at, gaps).map((row, i) => !i && !query.trim() ? Object.assign({ section: "Next" }, row) : row);
  }

  // What only has an answer is searched, what is written there is not.
  readonly property bool written: !!step && !step.found && !step.list
  function search(query) { return step ? written ? "" : query : Utils.FocusPanel.wanted(query, Focus.state, Focus.at); }
  function reading(query) { return !step ? Utils.FocusPanel.reading(query, Focus.state, Focus.at) : !step.task ? [] : Utils.FocusPanel.editReading(step.task, step.text, query, Focus.state, Focus.at); }
  function marks(query) { return step?.stretch ? Utils.FocusPanel.stretchMarks(step.stretch, query, Focus.at) : !step ? Utils.FocusPanel.meaning(query, Focus.state, Focus.at).marks : !step.task ? [] : Utils.FocusPanel.changed(query, Focus.state, Focus.at).marks; }

  // The task as a line that can be changed.
  function editing(one) {
    const task = Utils.FocusPanel.editable(one, Focus.state);
    return { label: "Edit", task: task, text: Utils.FocusPanel.lineOf(task, Focus.state, Focus.at) };
  }

  // A stretch of the day, the same way.
  function mending(entry) {
    return { label: entry.gap ? "Not tracked" : "Edit", stretch: entry, text: Utils.FocusPanel.stretchLine(entry) };
  }

  function doubting(found) {
    return { label: `Reset \u201c${found.name}\u201d?`, question: true, found: found };
  }

  function setting(row) {
    return { label: row.label, hint: "", setting: row.name, text: row.value };
  }

  // How a row of the list starts; `it` is what was typed with it.
  function begin(row, it) {
    if (row.kind === "paused") Focus.resume(row.task, it);
    else if (row.kind === "again") Focus.startAgain(row.closed, it);
    else Focus.start(row.label, row.kind === "task" ? row.task : null, it);
  }

  // What Enter does with a row of this kind.
  function enter(row) {
    const act = (label, run, more) => Object.assign({ key: "enter", label: label, run: run }, more);
    const order = (run, more) => act("do it", run, more);
    switch (row?.kind) {
    case "paused":
    case "task":
    case "new":
    case "again":
      if (!row.order) return act("start now", (one) => begin(one, one.it), { afresh: true });
      return order((one) => one.kind === "paused" ? begin(one, one.it) : Focus.start(one.searched, null, one.it));
    case "here": return row.it.minutes ? act("set the limit", (one) => Focus.limit(one.it.minutes)) : act("it runs already", () => {}, { off: true });
    case "add": return order((one) => Focus.add(one.searched, one.it));
    case "move": return order((one) => Focus.move(one.task, one.it));
    case "more": return order((one) => Focus.extend(one.it.minutes));
    case "earlier": return order((one) => Focus.sooner(one.it));
    case "limit": return order((one) => Focus.limit(one.it.minutes));
    case "break": return order((one) => Focus.pause(one.it.line, one.it.minutes, ended(one)));
    case "done": return order((one) => Focus.finish(one.task.name, one.task.id, ended(one)), { stay: true, says: () => "" });
    case "drop": return order((one) => Focus.drop(one.task.name, one.task.id, ended(one)));
    case "record": return order((one) => Focus.record(one.searched, one.task, one.it, one.parts), { off: !row.parts.length });
    case "quiet": return order((one) => Focus.hush(one.it.minutes));
    case "set": return act(step ? "save" : "do it", (one) => Focus.set(one.it.name, one.it.value), { off: !!row.wrong });
    case "choice": return Object.assign({}, row.action, { key: "enter", label: "do it", sure: "" });
    case "park": return order((one) => Focus.park(one.it.title));
    case "stretch": return row.entry.void ? act("put it back", (one) => putBack(one.entry), { stay: true, says: () => "log", off: !isFree(row.entry) })
      : act("edit", null, { step: (one) => mending(one.entry) });
    case "gap": return act("say what it was", null, { step: (one) => mending(one.entry) });
    case "setting": return act("edit", null, { step: setting });
    case "reset": return act("reset\u2026", null, { step: (one) => doubting(one.found) });
    case "mend": return act("save", (one) => step.stretch.gap ? Focus.record(one.next.name, one.next.id ? { id: one.next.id } : null, null, [one.next]) : Focus.mend(step.stretch, one.next),
      { off: !row.next, shows: (one) => `stretch:${one.next.since}` });
    case "save": return act("save", (one) => Focus.edit(step.task, one.found), { off: !row.found.it.title });
    case "yes": return act("reset", (one) => Focus.reset(one.found));
    case "no": return act("keep it", () => {});
    case "project": return act("choose", () => {}, { stay: true, says: (one) => one.type });
    }
    return null;
  }

  // When it was over, if that was said: "done -20m".
  function ended(row) {
    return row.it?.ended && Focus.now ? Math.max(Focus.now.began, Date.now() - row.it.ended * 60000) : 0;
  }

  function isFree(entry) {
    const parts = Utils.Focus.free(entry, Focus.state, Focus.at);
    return parts.length === 1 && parts[0].since === entry.since && parts[0].until === entry.until;
  }

  function putBack(entry) {
    Focus.mend(entry, { name: entry.name, id: entry.id, since: entry.since, until: entry.until });
  }

  // What can be done with something of the list, or with what runs. Its key works without the
  // list that tells it. `title`: how it is called there. Break and finish are about what runs
  // as long as something does, so there the row has no key for that.
  function forThing(name, task, query) {
    const runs = !!Focus.now && Utils.Focus.same(Focus.now, { id: task.id, name: name }), found = Utils.Focus.resetting(task, Focus.state, Focus.at), out = [];
    const act = (key, title, rest) => out.push(Object.assign({ key: key, label: title.toLowerCase(), title: title }, rest));
    if (runs) act("+", "More time", { stay: true, says: () => "+", run: () => {} });
    if (Utils.FocusPanel.editable(task, Focus.state)) act(Config.keys.edit, "Edit", { step: () => editing(task) });
    if (task.path) act(Config.keys.go, "Go to note", { run: () => Focus.open(task.path) });
    if (!runs) act(Config.keys.finish, "Mark as done", { unkeyed: !!Focus.now, sure: "finish", stay: true, once: true, says: () => /^\s*\//.test(query) ? query : "", run: () => Focus.finish(name, task.id) });
    if (found) act(Config.keys.reset, "Reset", { step: () => doubting(found) });
    act(Config.keys.remove, "Cancel it", { sure: "cancel it", stay: true, once: true, run: () => Focus.drop(name, task.id) });
    return out;
  }

  // Those, and the one that shows them all. `shown`: with a button.
  function more(name, task, query, shown, rest) {
    const all = forThing(name, task, query);
    return all.filter((one) => one.key !== "+" && !one.unkeyed).map((one) => Object.assign({}, one, rest, { unsaid: true }))
      .concat([Object.assign({ key: "right", shown: "super+l", label: "more", step: () => ({ label: `Now \u203a ${name}`, hint: "", list: true, more: all }) }, rest, { unsaid: !shown })]);
  }

  // `above`: it is about what stands there, and not about the chosen row.
  function above(row, query) {
    const out = [], now = Focus.now, blank = query.trim() === "", about = { above: true, always: true };
    if (now) out.push(Object.assign({ key: Config.keys.break, label: "break", run: () => Focus.pause("", 0) }, about),
      Object.assign({ key: Config.keys.finish, label: "finish", stay: true, once: true, run: () => Focus.finish(now.name, now.id) }, about));
    if (Focus.left && blank) out.push(Object.assign({ key: Config.keys.since, label: `${now ? "pause" : "end"} at ${Utils.Focus.clock(Focus.left.since)}, when you left`, run: () => Focus.pauseThen() }, about));
    if (now && !row && blank) out.push(...more(now.name, now, query, true, about));
    return out;
  }

  // The last thing can be taken back from everywhere, and the ones before it after that. It
  // says which, with its name when that is not the one that is there, and there is room.
  property real returned: 0 // when the stretch of the day began that came back
  function undoing(query) {
    const past = Focus.undoable, typed = query.trim() !== "", listed = page(query) !== "";
    if (!past) return [];
    const name = past.name.length > 24 ? past.name.slice(0, 23) + "…" : past.name, named = name && (listed || !Focus.left) && (listed || past.name !== (Focus.now?.name ?? log[log.length - 1]?.name));
    return [Object.assign({ key: Config.keys.undo, label: `undo ${past.label}${named ? ` \u201c${name}\u201d` : ""}`, above: !typed, unsaid: typed && !listed, always: true, stay: true,
      run: () => root.returned = Focus.undo() }, listed ? { says: () => query, shows: (row) => root.returned ? `stretch:${root.returned}` : row?.id ?? "" } : {})];
  }

  function actions(row, query) {
    if (step) return doing(row, query);
    const out = doing(row, query).concat(page(query) ? [] : above(row, query)), at = out.findIndex((one) => one.above && one.key === "right"), undo = undoing(query);
    return at < 0 ? out.concat(undo) : out.slice(0, at).concat(undo, out.slice(at)); // "more" is the last one
  }

  function doing(row, query) {
    const first = enter(row), out = first ? [first] : [], typed = query.trim() !== "";
    if (step) {
      // The keys it tells work there as well, and so does the way back.
      if (step.list) return out.map((one) => Object.assign(one, { unsaid: true })).concat(step.more.filter((one) => !one.unkeyed).map((one) => Object.assign({}, one, { sure: "", always: true, unsaid: true })),
        { key: "left", always: true, unsaid: true, back: true });
      return !first || step.found ? out : out.concat([Object.assign({}, first, { key: "ctrl+s", unsaid: true })]);
    }
    // There Enter edits already, and the key for that does the same.
    if (page(query)) return !["stretch", "gap", "setting"].includes(row?.kind) || row.entry?.void ? out : out.concat([
      Object.assign({}, first, { key: Config.keys.edit, unsaid: true })], row.kind !== "stretch" ? [] : [
      { key: Config.keys.remove, label: "remove", stay: true, says: () => "log", run: (one) => Focus.mend(one.entry, null) }]);
    // Only what is typed is added, and only where that is the chosen row.
    if (row?.order) return row.kind === "add" ? out.concat([{ key: "ctrl+s", label: "only add", unsaid: true, run: (one) => Focus.add(one.searched, one.it) }]) : out;
    if (row?.kind === "new") out.push({ key: "ctrl+s", label: "only add", run: (one) => Focus.add(one.label, one.it) });
    const asked = !typed && Utils.Focus.isAsked(Focus.state, Focus.at), it = row?.it;
    if (row && ["task", "paused", "new"].includes(row.kind) && !it.ago) {
      const ago = Utils.Focus.offered(Focus.state, Focus.at, row.task);
      if (ago) out.push({ key: Config.keys.since, afresh: true, label: `since ${Utils.Focus.clock(Focus.at - ago * 60000)} (${Focus.length(ago)})`,
        run: (one) => begin(one, Object.assign({}, one.it, { ago: ago })) });
    }
    if (row?.kind === "again" && row.found) out.push({ key: Config.keys.reset, label: "reset", step: () => doubting(row.found) });
    if (asked) out.push({ key: Config.keys.no, label: "not working", always: true, run: () => Focus.hush(60) });
    return row?.task ? out.concat(more(row.label, row.task, query, !asked)) : out;
  }
}
