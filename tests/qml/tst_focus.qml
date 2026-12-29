import QtQuick
import QtTest
import qs.components
import qs.modules.focus
import qs.modules.picker
import "../../quickshell/utils/Focus.js" as Focus
import "../../quickshell/utils/FocusPanel.js" as Panel
import "../../quickshell/utils/Battery.js" as Battery

// The one thing you do now: how time is told, when there is something to say, and which
// rows there are. What a line means is tested in tests/compose.test.mjs, the real panel
// and bar with real keys in tests/focus-nested.sh.
TestCase {
  id: test
  name: "Focus"
  width: 1200
  height: 700
  visible: true
  when: windowShown

  readonly property real at: new Date(2026, 11, 24, 18, 20, 40).getTime() // a Thursday
  property var did: []
  property var now: null
  property var paused: []
  property var tasks: []
  property real here: at // since when someone is
  readonly property var live: state({ now: now, paused: paused, tasks: tasks, present: here })

  readonly property var mode: ({
    name: "Now", hint: "a task", help: "50m", unpicked: test.now !== null, empty: "No tasks", filters: {}, keepOrder: true, asks: true, reads: true, most: 0,
    rows: (filter, query) => Panel.rows(test.live, query, test.at),
    search: (query) => Panel.wanted(query, test.live, test.at),
    reading: (query) => Panel.reading(query, test.live, test.at),
    marks: (query) => Panel.meaning(query, test.live, test.at).marks,
    actions: (row, query) => [{ key: "enter", label: "start", run: (chosen) => test.did.push([chosen.kind, chosen.label, chosen.it.minutes].join(" ")) },
      { key: "ctrl+s", label: "only add", always: query !== "", off: query === "", run: () => test.did.push("add " + query) }]
  })

  PickerModel {
    id: model
    only: test.mode
    items: mode.rows("", query)
    onCancelled: test.did.push("closed")
    onOpens: (what) => test.did.push("open " + what)
  }

  PickerView {
    id: view
    anchors.fill: parent
    model: model
  }

  BarButton {
    id: button
    height: Tokens.barHeight
    text: "a name that is quite long"
    strong: true
    note: "0:42"
  }

  DayStrip {
    id: strip
    y: 420
    width: 700
    height: implicitHeight
    onOpened: (entry) => test.did.push("chose " + entry.name)
  }

  FocusCard {
    id: card
    y: 600
    onChosen: (act) => test.did.push(act)
  }

  TimeLine {
    id: line
    y: 560
    width: 1200
  }

  function state(more) {
    return Object.assign({ now: null, paused: [], rest: null, quiet: 0, settings: Focus.DEFAULTS, tasks: [], projects: ["Thesis"], last: null, present: at, front: "" }, more);
  }

  function task(title, day, priority) {
    return { id: title, title: title, day: day, priority: priority || "none", path: "/v/" + title + ".md" };
  }

  function thing(name, minutes, limit) {
    return { name: name, id: "", path: "", since: at - minutes * 60000, began: at - minutes * 60000, minutes: limit || 0, vault: false };
  }

  function aside(name, spent, line) {
    return { name: name, id: name, path: "", spent: spent, minutes: 0, line: line || "", at: at };
  }

  function after(minutes) {
    return at + minutes * 60000;
  }

  function open() {
    model.request = { name: "focus", lines: 8 };
    findChild(view, "input").forceActiveFocus();
    waitForRendering(view);
    did = [];
  }

  function type(text) {
    for (const letter of text) keyClick(letter);
  }

  function shown() {
    return model.matches.map((match) => [model.items[match.index].label, model.items[match.index].note].filter(Boolean).join(", "));
  }

  function init() {
    model.request = null;
    now = null;
    here = at;
    paused = [];
    did = [];
    tasks = [task("later", "2026-12-26"), task("some day", ""), task("urgent", "", "high"), task("today", "2026-12-24"), task("late", "2026-12-22")];
  }

  function test_time() {
    const open = { name: "x", since: at, minutes: 0 };
    compare([0, 1, 42, 60, 605].map((m) => Focus.spent(open, after(m))), ["0m", "1m", "42m", "1h", "10h 5m"]);
    compare([0, 1, 42, 60, 605].map((m) => Focus.spent(open, after(m), "clock")), ["0:00", "0:01", "0:42", "1:00", "10:05"]);
    compare(Focus.spent(open, at + 30000), "1m", "minutes as on the clock: 18:20 to 18:21");
    compare(Focus.spent(open, at - 5000000), "0m", "a clock that was set back");
    verify(!Focus.isOver(open, after(9999)));
    const limited = { name: "x", since: at, minutes: 90 };
    compare([Focus.until(limited), Focus.until(open)], ["until 19:50", ""]);
    const pause = (minutes, ago) => Focus.breakText(minutes === null ? null : { since: after(-ago), minutes: minutes }, ago, at, "words");
    compare([pause(10, 0), pause(10, 9), pause(10, 12), pause(null, 3)], ["break until 18:30", "break until 18:21", "break 12m", "break 3m"], "until when, as long as that is to come");
    compare([89, 90, 112].map((m) => Focus.spent(limited, after(m)) + Focus.isOver(limited, after(m))), ["1h 29mfalse", "1h 30m of 1h 30mtrue", "1h 52m of 1h 30mtrue"]);
    compare(Focus.spent(limited, after(112), "clock"), "1:52 of 1:30");
    compare([0, 120, 121].map((m) => Focus.pausedFor(at, after(m))), [0, 120, -1], "after a night it is no pause any more");
    compare([5, 59, 60, 90].map(Focus.told), ["5 min", "59 min", "1h", "1h 30m"]);
  }

  function test_days() {
    compare(["2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-30", "2026-12-31", "2027-01-03", "", "soon"].map((day) => Panel.dayText(day, at)),
      ["2 days late", "1 day late", "today", "tomorrow", "Sat", "Wed", "31 Dec", "3 Jan", "", ""]);
    compare(Panel.dayText("2026-12-24T09:00", at), "today");
    const midnight = new Date(2026, 11, 25, 0, 0, 1).getTime();
    compare(Panel.dayText("2026-12-24", midnight), "1 day late");
  }

  function test_whatWasKept() {
    compare(Focus.read('{"name":"x","since":5,"minutes":25}'), { name: "x", id: "", path: "", since: 5, began: 5, minutes: 25, vault: false, parts: [] }, "also from before there were pauses");
    compare(["", "{", "null", "[]", '{"name":""}', '{"name":"x"}', '{"name":5,"since":5}'].map(Focus.read), Array(7).fill(null));
    compare([Focus.parseVault(""), Focus.parseVault("[]"), Focus.parseVault('{"tasks":[{"id":"a","title":"b"},{"id":"a"},null],"projects":["P",5]}')], [null, null, { tasks: [{ id: "a", title: "b" }], projects: ["P"] }]);
    const nothing = { paused: [], closed: [], rest: null, quiet: 0, settings: Focus.DEFAULTS, owed: [] };
    compare(["", "{", "null", "[]", '{"paused":5,"rest":{},"quiet":"x","settings":{"every":-1,"ask":"x","time":5}}'].map((text) => Focus.readRest(text, at)), Array(5).fill(nothing));
    const kept = Focus.readRest(JSON.stringify({ paused: [aside("a", 5, "go on"), Object.assign(aside("old", 5), { at: at - 9 * 86400000 })], rest: { since: at, minutes: 5 }, quiet: after(5), settings: { every: 0, time: "clock" } }), at);
    compare([kept.paused.map((one) => one.name + one.spent + one.line).join(), kept.rest.minutes, kept.quiet, kept.settings], ["a5go on", 5, after(5), { every: 0, ask: 20, away: 15, limit: 50, time: "clock", watch: true }]);
    compare([false, true, "no", 0].map((given) => Focus.readRest(JSON.stringify({ settings: { watch: given } }), at).settings.watch), [false, true, true, true]);
    compare(Focus.readRest(JSON.stringify({ quiet: after(-1) }), at).quiet, 0);
  }

  function test_beginningAndGoingOn() {
    const begin = (typed, more, task) => { const it = state(more); const next = Focus.begin("x", task || null, Panel.meaning(typed, it, at), it, at); return [(at - next.since) / 60000, next.minutes].join(); };
    compare(begin("x"), "0,50", "the usual limit");
    compare(begin("x 25m"), "0,25");
    compare(begin("x -20m 25m"), "20,45", "25 minutes from now");
    compare(begin("x", {}, { id: "a", path: "", minutes: 90 }), "0,90", "what the task says");
    compare(begin("x", { settings: { every: 10, ask: 20, limit: 0 } }), "0,0", "no limit wanted");
    // Always from now. What it most likely was is only offered.
    const offer = (more, one) => Focus.offered(state(more), at, one);
    compare([begin("x", { present: after(-30) }), begin("x now", { present: after(-30) })], ["0,50", "0,50"]);
    compare([offer({ present: after(-30) }), offer({ present: after(-19) }), offer({ present: after(-60), last: { until: after(-25) } }), offer({ present: after(-600) })], [30, 0, 25, 180], "since you are here or the last one was done");
    // Never within what counts already; what was taken back leaves its time free.
    compare(begin("x -60m", { last: { until: after(-25) } }), "25,50");
    compare(begin("x -60m", { last: { until: after(-25), void: true }, log: [{ until: after(-25), void: true }, { until: after(-40) }] }), "40,50");
    // The time goes on where it was, and there is some left to work.
    const on = (spent, limit, typed) => { const it = state(); const next = Focus.goOn(Object.assign(aside("x", spent), { minutes: limit }), typed ? Panel.meaning(typed, it, at) : null, it, at); return [(at - next.since) / 60000, next.began === at, next.minutes].join(); };
    compare([on(20, 50), on(45, 50), on(20, 0), on(20, 50, "x 15m")], ["20,true,50", "45,true,95", "20,true,0", "20,true,35"]);
    // Forgotten to go on: that is only offered as well, and never from before the pause.
    const back = (typed, more, ago) => { const it = state(more), one = Object.assign(aside("x", 20), { minutes: 50, at: after(-(ago ?? 40)) }), next = Focus.goOn(one, typed === null ? null : Panel.meaning(typed, it, at), it, at);
      return [(at - next.since) / 60000, (at - next.began) / 60000, next.minutes].join(); };
    const here = { present: after(-90), last: { until: after(-40) } }, aside40 = Object.assign(aside("x", 20), { at: after(-40) });
    compare([back(null, here), back("", here), back("go on", here), back("x", here), back("go on now", here)], Array(5).fill("20,0,50"), "each way to say it");
    compare([back("x 10m ago", here), back("go on from 18:10", here), back("x 10m ago 15m", here)], ["30,10,50", "30,10,50", "30,10,45"]);
    compare(back("x 60m ago", here), "60,40,110", "what was before the pause it has already");
    compare([offer(here, aside40), offer({ present: after(-25), last: null }, aside40), offer({ present: after(-90) }, aside40)], [40, 25, 40]);
    // A break that was planned is no work.
    const rested = (minutes) => Object.assign({ rest: { since: after(-40), minutes: minutes } }, here);
    compare([offer(rested(15)), offer(rested(30)), offer(rested(60))], [25, 0, 0]);
    // What is typed is said before Enter.
    const waits = (more) => state(Object.assign({ paused: [aside40] }, here, more)), order = (typed, more) => Panel.rows(waits(more), typed, at).map((row) => row.label).join();
    compare([order("go on"), order("go on now"), order("go on 10m ago 25m"), order("go on 60m ago"), order("go on", { now: thing("y", 5) })],
      ["Go on with x from now", "Go on with x from now", "Go on with x since 18:10, until 18:45", "Go on with x since 17:40", ""]);
    compare([Panel.reading("x", waits(), at).join(), Panel.reading("x 10m ago", waits(), at).join()], ["", "since 18:10"]);
    const list = ["a", "b", "c", "d", "e"].map((name) => aside(name, 1)), next = Focus.pausing(thing("C", 12), "fig 3", list, at);
    compare(next.map((one) => one.name + one.spent + one.line), ["C12fig 3", "a1", "b1", "d1", "e1"], "the same one once, by name as it has no id");
    compare(Focus.pausing(thing("z", 1), "", list, at).length, 5);
    compare([Focus.extended(thing("x", 20, 30), 10, at).minutes, Focus.extended(thing("x", 40, 30), 10, at).minutes], [40, 50]);
  }

  function test_beganSooner() {
    // Four things: what is typed, how long it ran, when the last one ended, and from before the pause.
    const moved = (typed, ran, last, before) => { const now = Object.assign(thing("x", ran), { since: after(-ran - (before || 0)) }), it = state({ now: now, last: last === undefined ? null : { until: after(-last) } });
      const next = Focus.sooner(now, Panel.meaning(typed, it, at), it, at); return [(at - next.began) / 60000, (at - next.since) / 60000].join(); };
    compare([moved("-10m", 5), moved("-10m", 5, undefined, 20), moved("-18:00", 5), moved("-18:18", 5)], ["15,15", "15,35", "20,20", "2,2"]);
    compare([moved("-30m", 5, 12), moved("-17:00", 5, 12), moved("-10m", 5, 5), moved("-10m", 20, 5)], ["12,12", "12,12", "5,5", "20,20"], "never within what was noted before");
    const row = (typed, last) => { const one = Panel.rows(state({ now: thing("x", 5), last: last }), typed, at)[0]; return [one.kind, one.label, one.note].join(); };
    compare([row("-10m"), row("-18:00"), row("-10m", { until: after(-8) })], ["earlier,x began at 18:05, so it is 15m now,", "earlier,x began at 18:00, so it is 20m now,", "earlier,x began at 18:12, so it is 8m now,"]);
  }

  // A day: "a" as a task from 17:20 to 17:50, and something else from 17:50 to 18:00.
  function dayWith(more) {
    const entry = (name, id, from, to) => ({ name: name, id: id, since: after(-from), until: after(-to), done: false });
    return state(Object.assign({ log: [entry("a", "a", 60, 30), entry("relax", "", 30, 20)], before: [], tasks: [task("a"), task("chapter 2")], closed: [{ name: "gone", id: "gone", how: "done", at: at }] }, more));
  }

  function test_correctingTheDay() {
    const day = dayWith(), ago = (then) => Math.round((Math.floor(at / 60000) * 60000 - Math.floor(then / 60000) * 60000) / 60000), minutes = (parts) => parts.map((one) => `${ago(one.since)}-${ago(one.until)}`).join();
    const free = (from, to, more, except) => minutes(Focus.free({ since: after(-from), until: after(-to) }, Object.assign({}, day, more), at, except));
    compare([free(90, 70), free(90, 40), free(50, 25), free(25, 10), free(90, 10), free(20, 0)], ["90-70", "90-60", "", "20-10", "90-60,20-10", "20-0"]);
    compare(free(50, 25, {}, day.log[0]), "50-30", "it is not in its own way");
    compare(free(20, 0, { now: thing("x", 5) }), "20-5", "what runs has its time");
    compare(free(60, 20, { log: day.log.map((one) => Object.assign({ void: true }, one)) }), "60-20", "what was removed has none");
    // Time that has been, for anything there is.
    const said = (typed, more) => Panel.rows(Object.assign({}, day, more), typed, at).map((row) => [row.kind, row.label, row.note].join());
    compare(said("17:00-17:20"), ["record,Add 17:00 to 17:20 (20m) to \u201ca\u201d,", "record,Add 17:00 to 17:20 (20m) to \u201cchapter 2\u201d,", "record,Add 17:00 to 17:20 (20m) to \u201cgone\u201d,"]);
    compare(said("relax 17:00-17:20").pop(), "record,Add 17:00 to 17:20 (20m) to \u201crelax\u201d,time only");
    compare(said("mail 17:00-17:30 +thesis").pop(), "record,Add 17:00 to 17:20 (20m) to \u201cmail\u201d,the rest is taken", "it will be a task");
    compare(said("mail 17:20-17:40").pop(), "record,Not for \u201cmail\u201d, there is something else then,");
    compare(Panel.reading("mail 17:00-17:20", Object.assign({}, day, { present: after(-60) }), at), [], "it does not begin now");
    // What there is, and last night.
    const removed = Object.assign({}, day.log[1], { void: true });
    const all = dayWith({ log: [day.log[0], removed], before: [{ name: "late", id: "", since: after(-700), until: after(-690) }, { name: "long ago", id: "", since: after(-900), until: after(-800) }] });
    compare(Panel.rows(all, "log", at).map((row) => [row.section, row.label, row.note].join()),
      ["Today,relax,removed \u00b7 17:50 to 18:00", ",a,17:20 to 17:50 \u00b7 30m", "Yesterday,late,time only \u00b7 06:40 to 06:50 \u00b7 10m"]);
    // One as a line.
    compare(Panel.stretchLine(day.log[0]), "a 17:20-17:50 ");
    const mend = (typed) => Panel.mendRows(day.log[0], typed, day, at).map((row) => [row.label, row.note, row.next ? row.next.id + minutes([row.next]) : "-"].join("; "));
    compare(mend("a 17:20-17:50 "), ["a; nothing changed; -"]);
    compare(mend("a 17:10-17:40"), ["a; 17:10 to 17:40 \u00b7 30m; a70-40"]);
    compare(mend("a 17:30-18:00"), ["a; 17:30 to 17:50 \u00b7 20m, the rest is taken; a50-30"]);
    compare(mend("chapter 17:20-17:50"), ["chapter; time only \u00b7 17:20 to 17:50 \u00b7 30m; 60-30", "chapter 2; 17:20 to 17:50 \u00b7 30m; chapter 260-30"], "or was it this");
    compare(mend("Gone 17:20-17:50"), ["gone; 17:20 to 17:50 \u00b7 30m; gone60-30"]);
    compare([mend("a"), mend(" 17:20-17:50")].map((rows) => rows[0].split(";")[0]), ["From when to when?", "What is it called?"]);
    compare([mend("a 17:20-18:30"), mend("a 17:20-17:10"), mend("17:20-18:30")], [["a; 18:30 is still to come; -"], ["a; 17:10 is not after 17:20; -"], ["From when to when?; 18:30 is still to come; -"]], "and never yesterday");
    const night = { name: "a", id: "a", since: after(-60 - 1440), until: after(-30 - 1440), done: false };
    compare(Panel.mendRows(night, "a 23:50-00:20", dayWith({ log: [], before: [night] }), at)[0].note, "23:50 to 00:20 \u00b7 30m");
    const early = Object.assign({}, night, { since: new Date(2026, 11, 24, 0, 10).getTime(), until: new Date(2026, 11, 24, 0, 40).getTime() });
    compare(Panel.mendRows(early, "a 23:50-00:40", dayWith({ log: [early] }), at)[0].note, "yesterday 23:50 to 00:40 \u00b7 50m", "another day is said");
    // Both days with it.
    const names = (list) => list.map((one) => one.name + (one.void ? "!" : "")).join();
    compare(names(Focus.mended(all, day.log[0], null)), "long ago,late,a!,relax!");
    compare(names(Focus.mended(all, day.log[0], { name: "b", since: after(-5), until: at })), "long ago,late,relax!,b");
    compare(names(Focus.mended(all, null, [{ name: "b", since: after(-100), until: after(-90) }])), "long ago,late,b,a,relax!");
    // What runs and what waits count along.
    const waits = Object.assign(aside("a", 30), { parts: [after(-60)] }), runs = Object.assign(thing("a", 5), { since: after(-35), parts: [after(-60)] });
    compare([Focus.counted(waits, -30, after(-60), []), Focus.counted(waits, 20, 0, [after(-80)]), Focus.counted(waits, -10, after(-300), [])].map((one) => one.spent + ":" + one.parts.length), ["0:0", "50:2", "30:1"]);
    compare([Focus.counted(runs, -30, after(-60), []), Focus.counted(runs, 20, 0, [after(-80)])].map((one) => (at - one.since) / 60000 + ":" + one.parts.length), ["5:0", "55:2"]);
    // In the vault the old one goes and the new one comes, also when only its end changed.
    const owed = Focus.owe(Focus.owe([], "a", [], [1]), "a", [[1, 200000]], [1]);
    compare(owed, [{ id: "a", add: [[1, 200000]], drop: [1] }]);
    const again = Focus.owe(owed, "a", [[1, 300000]], [1]);
    compare(Focus.paid(again, owed[0]), [{ id: "a", add: [[1, 300000]], drop: [1] }], "changed once more while it was written");
    compare(Focus.paid(owed, owed[0]), []);
    // Over since a while.
    const busy = { now: thing("x", 42, 50) };
    compare(["done -20m", "drop", "pause -18:00", "break 15m -10m: fig 3", "done -60m"].map((typed) => said(typed, busy)[0]),
      ["done,Finish x at 18:00, with 22m,", "drop,Cancel x,", "break,Pause x at 18:00, with 22m,", "break,Take a break for 15 min since 18:10, and pause x at 32m,next: fig 3", "done,Finish x at 17:38, with 0m,"]);
    compare(Focus.dayBefore("2027-01-01"), "2026-12-31");
  }

  // What was not tracked, in minutes ago. "a" was 60 to 30 ago, and "relax" 30 to 20.
  function test_whatWasNotTracked() {
    const ago = (then) => Math.round((Math.floor(at / 60000) * 60000 - Math.floor(then / 60000) * 60000) / 60000), entry = (name, from, to, more) => Object.assign({ name: name, id: "", since: after(-from), until: after(-to) }, more);
    const gaps = (more, known) => Focus.gaps(dayWith(more), at, known === undefined ? null : known.map((one) => ({ since: after(-one[0]), until: after(-one[1]), here: one[2] }))).map((one) => `${ago(one.since)}-${ago(one.until)}`).join();
    compare([gaps(), gaps({ log: [] }), gaps({ log: [], now: thing("x", 30) })], ["20-0", "", ""], "nothing is missing before the first thing");
    compare(gaps({ log: [entry("a", 200, 100), entry("b", 90, 60)], now: thing("x", 20) }), "60-20", "ten minutes are no gap");
    compare(gaps({ log: [entry("a", 100, 60), entry("b", 50, 40, { void: true })] }), "40-0", "what was removed has a line of its own");
    compare(gaps({ log: [entry("a", 700, 600)], present: after(-30) }), "30-0", "after a night only since you are here");
    compare(gaps({ log: [entry("a", 700, 600), entry("b", 10, 0)], present: after(-30) }), "", "nobody knows about ten hours");
    compare(gaps({ log: [entry("b", 20, 0)], before: [entry("y", 900, 840), entry("z", 700, 650), entry("w", 610, 600)] }), "650-610", "last night, and not the evening before");
    // Who asks ActivityWatch knows when you were here.
    const day = { log: [entry("a", 700, 600), entry("b", 200, 180)] };
    compare(gaps(day, [[720, 590, true], [590, 240, false], [240, 100, true], [100, 40, false], [40, 32, true], [32, 27, false], [27, 0, true]]), "720-700,240-200,180-100,40-0", "also before the first thing, and going to the door is no end");
    compare(gaps(day, []), "180-0", "it was not running");
    compare(gaps(Object.assign({ present: after(-20) }, day), [[600, 200, false], [180, 50, false], [50, 3, true]]), "50-0", "it hears of the last minutes later");
    compare(gaps({ log: [entry("a", 300, 100)], present: after(-20) }, [[300, 95, true], [20, 0, true]]), "20-0", "it is silent while the laptop sleeps");
    compare(gaps({ log: [entry("a", 100, 0)], present: after(-190) }, [[190, 0, true]]), "190-100", "or is off for the night");
    compare(gaps({ log: [entry("a", 400, 350)] }, [[250, 0, true]]), "350-0", "since it came it knows, and before that nobody");
    compare(gaps({ log: [entry("a", 400, 350)] }, [[400, 200, true]]), "350-200", "it stopped long ago");
    compare([gaps({ log: [entry("a", 400, 181)], present: after(-250) }), gaps({ log: [entry("a", 400, 181)], present: after(-90) })], ["181-0", "90-0"], "you never left");
    // A gap that has no beginning has the same one for an hour: it is the row that is chosen.
    const starts = [0, 1, 2].map((minutes) => Focus.gaps(dayWith({ log: [entry("a", 100, 60)] }), after(minutes), [{ since: after(-900), until: after(2), here: true }])[0].since);
    compare(starts, Array(3).fill(starts[0]));
    // As a line of the log, and what it can be.
    const it = dayWith(), rows = Panel.rows(it, "log", at, Focus.gaps(it, at, null)), hole = rows[0].entry;
    compare(rows.map((row) => [row.section, row.kind, row.label, row.note, !!row.faint].join()), ["Today,gap,not tracked,18:00 to 18:20 \u00b7 20m,true", ",stretch,relax,time only \u00b7 17:50 to 18:00 \u00b7 10m,false", ",stretch,a,17:20 to 17:50 \u00b7 30m,false"]);
    const line = Panel.stretchLine(hole), fill = (typed) => Panel.mendRows(hole, typed, it, at).map((row) => [row.label, row.note, row.next ? row.next.id + ago(row.next.since) + "-" + ago(row.next.until) : "-"].join("; "));
    compare(line, "18:00-18:20 ");
    compare(fill(line), ["What was it?; type it, or choose; -", "a; 18:00 to 18:20 \u00b7 20m; a20-0", "chapter 2; 18:00 to 18:20 \u00b7 20m; chapter 220-0", "gone; 18:00 to 18:20 \u00b7 20m; gone20-0"]);
    compare(fill(line + "chap"), ["chap; time only \u00b7 18:00 to 18:20 \u00b7 20m; 20-0", "chapter 2; 18:00 to 18:20 \u00b7 20m; chapter 220-0"]);
    compare(fill("18:05-18:15 a")[0], "a; 18:05 to 18:15 \u00b7 10m; a15-5");
  }

  // You left what runs alone. `away` is from so long ago to so long ago.
  function test_backAgain() {
    const away = (from, to) => ({ since: after(-from), until: after(-to) }), busy = (more) => state(Object.assign({ now: thing("x", 100, 50) }, more));
    const left = (it, more) => { const found = Focus.left(busy(Object.assign({ away: it }, more)), at); return found ? Math.round((at - found.since) / 60000) : 0; };
    compare([left(away(60, 2)), left(away(60, 59)), left(away(90, 60)), left(null), left(away(60, 2), { now: null })], [60, 60, 0, 0, 0], "for an hour");
    compare([left(away(100, 2)), left(away(120, 2)), left(away(99, 2))], [0, 0, 99], "it had begun by then");
    compare(left(away(60, 2), { settings: Object.assign({}, Focus.DEFAULTS, { away: 0 }) }), 0, "never");
    // On battery the laptop sleeps before you are back, and that ended it.
    const x = { name: "x", id: "", since: after(-100), until: after(-45) }, slept = (more) => left(away(60, 2), Object.assign({ now: null, last: x, slept: x.until, paused: [{ name: "x", id: "", spent: 55, at: x.until }] }, more));
    compare([slept(), slept({ slept: 0 }), slept({ last: Object.assign({}, x, { void: true }) }), slept({ last: Object.assign({}, x, { since: after(-60) }) }), slept({ paused: [] }), slept({ present: after(-20) })], [60, 0, 0, 0, 0, 0],
      "but not when you stopped it, took it back, began it then, closed it, or are asked what you do");
    const back = (was, from, wait) => { const it = Focus.back(was, after(-from), Object.assign({}, Focus.DEFAULTS, wait === undefined ? {} : { away: wait }), at); return it ? [Math.round((at - it.since) / 60000), Math.round((at - it.until) / 60000)].join() : ""; };
    compare([back(null, 14), back(null, 15), back(null, 600, 0), back(away(60, 30), 5)], ["", "15,0", "", "60,30"]);
    compare([back(away(600, 20), 18), back(away(600, 60), 18)], ["600,0", "18,0"], "two minutes at the door were no coming back");
    // It is said first, and after that what else there is.
    const kind = (it) => { const found = Focus.reminder(busy({ away: it }), at); return found ? [found.kind, Math.floor(at / 60000) - found.moment].join() : ""; };
    compare([kind(away(60, 0)), kind(away(60, 4)), kind(away(60, 5)), kind(null)], ["away,0", "away,4", "over,0", "over,0"]);
    const said = Focus.card("away", busy({ away: away(60, 0) }), at);
    compare([said.text, said.actions.map((one) => one.label + "=" + one.act).join()], ["Away since 17:20", "pause then=left,keep it=keep"]);
  }

  function test_aGapInTheLine() {
    strip.log = [dayWith().log[0]];
    strip.at = at;
    strip.now = null;
    strip.gaps = [{ since: after(-30), until: at }];
    waitForRendering(strip);
    const name = () => [findChild(strip, "name").text, findChild(strip, "kind").text, findChild(strip, "time").text].join();
    compare(name(), "a,,30m", "nothing is said about it");
    const gap = findChild(strip, "gap0"), place = gap.mapToItem(strip, gap.width / 2, gap.height - strip.band / 2);
    mouseMove(strip, place.x, place.y);
    compare(name(), "not tracked,,30m", "only when it is pointed at");
    mouseClick(strip, place.x, place.y);
    compare(did, ["chose not tracked"]);
    mouseMove(strip, 1, 1);
    strip.gaps = [{ since: after(-200), until: after(-100) }];
    compare(findChild(strip, "gap0"), null, "the line begins with the first thing");
    strip.gaps = [];
  }

  function test_theDayAsALine() {
    strip.log = dayWith().log;
    strip.at = at;
    waitForRendering(strip);
    compare(findChild(strip, "kind").text, "time only", "the last one");
    const block = (at) => { const one = findChild(strip, "block" + at); return one.mapToItem(strip, one.width / 2, one.height - strip.band / 2); };
    let place = block(0);
    mouseMove(strip, place.x, place.y);
    compare(findChild(strip, "kind").text, "", "the one below the pointer");
    mouseClick(strip, place.x, place.y);
    place = block(1);
    mouseClick(strip, place.x, place.y);
    compare(did, ["chose a", "chose relax"], "a low one is as easy to hit");
  }

  function test_theTimeOfATask() {
    const entry = (id, from, to, more) => Object.assign({ name: "n " + id, id: id, since: after(from), until: after(to) }, more);
    // By its id, whatever it is called now; a name only counts between two that are no task.
    const of = (one, other) => Focus.isOf(one, other);
    compare([of(entry("a", 0, 1), { id: "a", name: "other" }), of(entry("", 0, 1), { id: "", name: "n " }), of(entry("", 0, 1), { id: "a", name: "n " }), of({ name: "old" }, { id: "a", name: "old" })], [true, true, false, true]);
    compare([Focus.isTimeOnly({ id: "" }), Focus.isTimeOnly({ id: "", vault: true }), Focus.isTimeOnly({ id: "a" }), Focus.isTimeOnly({})], [true, false, false, false]);
    // What the vault does not know yet.
    let owed = Focus.owe([], "a", [[1, 60001], [70000, 129999]], []);
    compare(owed, [{ id: "a", add: [[1, 60001]], drop: [] }], "less than a minute is a slip");
    compare(Focus.owe([], "a", [[1, 2]], []), []);
    owed = Focus.owe(Focus.owe(owed, "b", [[5, 90000]], []), "a", [[200000, 300000]], []);
    const sent = owed.find((one) => one.id === "a");
    compare(Focus.owedWords(sent), ["add", "1970-01-01T00:00:00.001Z", "1970-01-01T00:01:00.001Z", "add", "1970-01-01T00:03:20.000Z", "1970-01-01T00:05:00.000Z"]);
    const more = Focus.owe(owed, "a", [[400000, 500000]], []);
    compare(Focus.paid(more, sent), [{ id: "b", add: [[5, 90000]], drop: [] }, { id: "a", add: [[400000, 500000]], drop: [] }], "what came meanwhile stays");
    compare(Focus.owe(owed, "a", [], [1, 200000]).pop(), { id: "a", add: [], drop: [1, 200000] }, "a reset takes back what is not written, and what may be");
    compare(Focus.owedWords({ add: [], drop: [1] }), ["drop", "1970-01-01T00:00:00.001Z"]);
    compare(Focus.readRest(JSON.stringify({ owed: [{ id: "a", add: [[1, 2], [3], "x"], drop: [4, null] }, { id: "" }, null] }), at).owed, [{ id: "a", add: [[1, 2]], drop: [4] }]);
    // A pause keeps when its stretches began, also over midnight.
    const first = Focus.pausing(Object.assign(thing("x", 30), { id: "x" }), "", [], at, after(-30))[0];
    const next = Focus.goOn(first, null, state(), after(5)), second = Focus.pausing(next, "", [], after(9), after(5))[0];
    compare(second.parts, [after(-30), after(5)]);
    compare(Focus.stretches({ id: "x", name: "x" }, state({ paused: [second], log: [entry("x", 5, 9), entry("x", -90, -80), entry("x", -70, -60, { void: true }), entry("y", 1, 2)] })), [after(-30), after(5), after(-90)]);
    compare([Focus.dayOf(new Date(2026, 0, 2, 23, 59).getTime()), Focus.dayOf(new Date(2026, 0, 3, 0, 0).getTime())], ["2026-01-02", "2026-01-03"]);
    // Said where it is chosen and where it waits; a task has no sign.
    const note = (typed, more) => Panel.rows(state(more), typed, at)[0].note;
    compare([note("cable"), note("cable 25m"), note("cable +thesis"), note("cable !")], ["time only", "time only, until 18:45", "new task", "new task"]);
    const label = Object.assign(aside("x", 5), { id: "" });
    compare([note("", { paused: [label] }), note("", { paused: [aside("x", 5)] })], ["paused \u00b7 time only \u00b7 5m", "paused \u00b7 5m"]);
  }

  function test_whenThereIsSomethingToSay() {
    const said = (more) => { const found = Focus.reminder(state(more), at); return found ? found.kind + (Math.floor(at / 60000) - found.moment) : ""; };
    compare([49, 50, 53, 60, 61].map((m) => said({ now: thing("x", m, 50) })), ["", "over0", "over3", "over0", "over1"], "at the limit, and each ten minutes after it");
    compare(said({ now: thing("x", 300) }), "", "no limit");
    compare(said({ now: thing("x", 60, 50), settings: { every: 0, ask: 20, limit: 50 } }), "", "not wanted");
    compare([19, 20, 25, 40].map((m) => said({ present: after(-m) })), ["", "ask0", "ask5", "ask0"]);
    compare(said({ present: after(-30), last: { until: after(-10) } }), "", "something was done until just now");
    compare(said({ present: 0 }), "", "nobody is here");
    compare(said({ present: after(-30), quiet: after(5) }), "", "not working");
    compare(said({ present: after(-30), quiet: after(-10) }), "", "and it does not ask at once when that is over");
    compare(said({ present: after(-30), settings: { every: 10, ask: 0, limit: 50 } }), "");
    const rest = (m) => said({ rest: { since: after(-m), minutes: 15 }, last: { until: after(-m) }, present: after(-1) });
    compare([14, 15, 26, 74].map(rest), ["", "back0", "back1", "back9"]);
    compare(said({ rest: { since: after(-80), minutes: 15 }, last: { until: after(-80) }, present: after(-30) }), "ask10", "an hour later it is no break any more");
  }

  function test_theBatteryRunsOut() {
    compare([60, 16, 15, 14, 6, 5, 1, 0].map((percent) => Battery.warning(percent, 100)), [0, 0, 15, 15, 15, 5, 5, 0]);
    compare([15, 9, 5, 4].map((percent) => Battery.warning(percent, 15)), [0, 0, 5, 5]);
    compare([Battery.warning(4, 5), Battery.warning(16, 5)], [0, 0], "each only once");
    compare([Battery.known(14, 15), Battery.known(20, 15), Battery.known(21, 15), Battery.known(90, 5), Battery.known(60, 100)], [15, 15, 100, 100, 100], "charged meanwhile");
  }

  function test_whatIsInFront() {
    const guess = (front, more) => { const found = Focus.guess(state(Object.assign({ front: front, tasks: [task("Write thesis chapter 2"), task("Groceries"), task("Fix the bug")] }, more))); return found ? found.title || found.name : ""; };
    compare(["thesis-chapter-2.tex - nvim", "Groceries list", "thesis.pdf", "", "Bug hunting", "Write a letter"].map((front) => guess(front)), ["Write thesis chapter 2", "Groceries", "", "", "", ""]);
    compare(guess("api refactor", { paused: [aside("Refactor api tests", 5)] }), "", "half of the long words at least, and two");
    compare(guess("refactor tests", { paused: [aside("Refactor api tests", 5)] }), "Refactor api tests");
  }

  function test_theCard() {
    const say = (kind, more) => { const found = Focus.card(kind, state(more), at); return [found.text].concat(found.actions.map((one) => one.label + "=" + one.act)).join(); };
    compare(say("over", { now: thing("x", 50, 50) }), "Time is up,+10 min=more,break 10m=break");
    compare(say("over", { now: thing("x", 61, 50) }), "11 min over,+10 min=more,break 10m=break");
    compare(say("back", { paused: [aside("x", 5)] }), "Break is over,go on=resume,+5 min=rest");
    compare(say("back"), "Break is over,+5 min=rest");
    compare(say("ask"), "Doing what?,not working=quiet");
    compare(say("ask", { tasks: [task("Groceries")], front: "groceries", present: after(-30) }), "Groceries?,start now=guess,since 17:50=since,not working=quiet");
    card.card = Focus.card("over", state({ now: thing("x", 61, 50) }), at);
    waitForRendering(card);
    verify(card.implicitHeight <= Tokens.barHeight, "one line");
    verify(card.implicitWidth < 340, `it is ${card.implicitWidth} wide`);
    ["more", "break", "open"].forEach((act) => mouseClick(findChild(card, "act-" + act)));
    compare(did, ["more", "break", "open"]);
    card.card = Focus.card("ask", state({ tasks: [task("Compare every kind of bread in the whole town")], front: "compare bread kind whole town" }), at);
    waitForRendering(card);
    verify(findChild(card, "text").truncated, "a long name gives way");
    verify(card.implicitWidth < 700, `it is ${card.implicitWidth} wide`);
  }

  function test_theLine() {
    const show = (minutes, limit, chosen) => {
      line.minutes = minutes; line.limit = limit; line.chosen = chosen !== false;
      return ["line", "over"].map((name) => { const part = findChild(line, name); return part.visible ? part.width : 0; }).concat(findChild(line, "mark").visible).join();
    };
    compare(show(30, 0), "300,0,false", "two hours are the whole width");
    compare(show(30, 60), "300,0,true");
    compare(show(75, 60), "600,150,true", "orange from the limit on");
    compare(show(150, 60), "0,300,false", "in the third hour it begins again");
    compare(show(150, 180), "300,0,true");
    compare([show(20, 0, false), findChild(line, "line").height], ["200,0,false", Tokens.border], "a pause is thinner");
    verify(findChild(line, "line").height < line.height && line.height <= 4, "thin itself");
  }

  function test_rows() {
    open();
    compare(shown(), ["late, 2 days late", "today, today", "later, Sat", "urgent", "some day"]);
    compare(model.items.map((row) => row.mark), ["needs", "", "", "", ""]);
    paused = [aside("later", 25, "fig 3"), aside("api", 5)];
    compare(shown(), ["later, fig 3 \u00b7 paused \u00b7 25m", "api, paused \u00b7 5m", "late, 2 days late", "today, today", "urgent", "some day"], "what waits for you is first, and only once");
    compare(findChild(view, "prompt").text, "Now");
    // What runs is no row, and is only found to say that.
    now = Object.assign(thing("api tests", 42, 50), { id: "api" });
    paused = [];
    compare(shown(), ["late, 2 days late", "today, today", "later, Sat", "urgent", "some day"]);
    type("api");
    compare([shown().join("; "), model.items[model.matches[0].index].kind], ["api tests, running; api, time only", "here"]);
    type(" tests");
    compare(shown(), ["api tests, running"], "there is no second one with that name");
    type(" 25m");
    compare(shown(), ["api tests, until 18:45"], "but it can get another limit");
    keyClick(Qt.Key_U, Qt.ControlModifier);
    type("25m");
    compare([shown().join(), model.item.kind, model.item.it.minutes], ["End api tests at 18:45, 25 min from now", "limit", 25], "a new limit for what runs");
  }

  // Enter must not begin anything before a row is chosen.
  function chosen() {
    return [model.selected, model.item?.label ?? ""].join();
  }

  function test_nothingIsChosenAtFirst() {
    now = thing("x", 5);
    open();
    compare(chosen(), "-1,");
    keyClick(Qt.Key_Return);
    compare(did, []);
    keyClick(Qt.Key_Down);
    compare(chosen(), "0,late");
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Up);
    compare(chosen(), "0,late");
    keyClick(Qt.Key_Up);
    compare(chosen(), "-1,", "up from the first row lets go of it");
    keyClick(Qt.Key_Up);
    compare(chosen(), "-1,", "and stays there");
    keyClick(Qt.Key_Return);
    compare(did, []);
    keyClick(Qt.Key_Down);
    compare(chosen(), "0,late");
    keyClick(Qt.Key_L);
    compare(chosen(), "0,late", "what is typed is about a row");
    keyClick(Qt.Key_Backspace);
    keyClick(Qt.Key_Backtab);
    compare(model.selected >= 0, true);
    open();
    compare(chosen(), "-1,", "each time it is opened");
    now = null;
    compare(chosen(), "0,late", "nothing runs any more");
    now = thing("x", 5);
    compare(chosen(), "-1,");
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_P, Qt.ControlModifier);
    compare(chosen(), "-1,", "the other keys for up");
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_K, Qt.ControlModifier);
    compare(chosen(), "-1,");
    tasks = tasks.concat([task("sooner", "2026-12-20")]);
    compare(chosen(), "-1,", "the list changed meanwhile");
    keyClick(Qt.Key_Down);
    compare(chosen(), "0,sooner");
  }

  // Elsewhere up goes no further than the first row, and Enter is about that one.
  function test_upStaysOnTheFirstRow() {
    open();
    keyClick(Qt.Key_Up);
    compare(chosen(), "0,late", "nothing runs");
    keyClick(Qt.Key_Return);
    compare(did, ["task late 0", "closed"]);
    now = thing("x", 5);
    open();
    type("late");
    keyClick(Qt.Key_Up);
    compare(chosen(), "0,late", "something is typed");
  }

  function test_typing() {
    open();
    type("late");
    compare(shown(), ["late, 2 days late", "later, Sat"], "a task with this name is not offered as something new");
    type("x 25m");
    compare(shown(), ["latex, time only, until 18:45", "later, until 18:45"], "what is right before what is close");
    compare(findChild(view, "reading").text, "25 min");
    keyClick(Qt.Key_Return);
    compare(did, ["new latex 25", "closed"]);
    open();
    type("urg 1h");
    compare(shown(), ["urgent, until 19:20", "urg, time only, until 19:20"]);
    keyClick(Qt.Key_Return);
    compare(did, ["task urgent 60", "closed"], "a limit for a task");
  }

  function test_onlySome() {
    const task = (id, day, more) => Object.assign({ id: id, title: id, day: day, due: day, priority: "none", projects: [], tags: [], contexts: [] }, more);
    const all = [task("figure two", "2026-12-20", { projects: ["My Thesis"], priority: "highest" }), task("proposal", "2026-12-24", { projects: ["Work"], tags: ["mail"] }),
      task("chapter", "2026-12-27", { projects: ["My Thesis"] }), task("slides", "2026-12-30", { priority: "high" }), task("someday", "")];
    const live = (more) => Object.assign(state({ tasks: all, projects: ["My Thesis", "Work", "Empty"] }), more);
    const some = (typed, more) => Panel.rows(live(more), typed, at).map((row) => row.label);
    compare(some("/+thesis "), ["figure two", "chapter"]);
    compare(some("/+thesis !"), ["figure two"]);
    compare(some("/!"), ["figure two", "slides"], "also the highest");
    compare(some("/#mail"), ["proposal"]);
    for (const late of ["/late", "/ Overdue"]) compare(some(late), ["figure two"]);
    for (const today of ["/today", "/tonight"]) compare(some(today), ["figure two", "proposal"], "and what is late");
    compare(some("/this week"), ["figure two", "proposal", "chapter"]);
    compare([some("/next week"), some("/next week !")], [["slides"], ["slides"]], "from Monday to Sunday, not one day");
    compare([some("/this month").length, some("/next month")], [4, []]);
    compare(some("/27 dec"), ["chapter"], "only that day");
    compare(some("/+work late"), []);
    compare(some("/nothing"), all.map((one) => one.title), "a name is searched, and never new");
    compare(Panel.rows(live(), "/thesis", at)[0].others, ["my thesis"], "in the projects too");
    compare(Panel.rows(live(), "/", at).map((row) => [row.label, row.note, row.type].join()), ["late,1 task,/late ", "today,2 tasks,/today ", "this week,3 tasks,/this week ", "next week,1 task,/next week ",
      "high priority,2 tasks,/! ", "My Thesis,2 tasks,/+my-thesis ", "Work,1 task,/+work "]);
    compare(Panel.rows(live(), "/+e", at)[1].type, "/+my-thesis ");
    compare(some("/+thesis ", { now: { id: "chapter", name: "chapter", since: at, minutes: 50 } }), ["figure two"], "what runs is not in the list");
    compare(Panel.reading("/+thesis late", live(), at), ["only My Thesis, late"]);
    compare(Panel.meaning("/+thesis late", live(), at).marks.sort((a, b) => a[0] - b[0]), [[0, 1], [1, 8], [9, 13]]);
    compare([Panel.wanted("/late", live(), at), Panel.wanted("/+thesis chap", live(), at)], ["", "chap"]);
    compare(Panel.rows(live(), "/+thesis 20m", at)[0].it.minutes, 20, "it can be started with a limit");
    // Without the slash nothing is left out.
    for (const typed of ["+thesis", "!", "late", "today"]) verify(some(typed).length >= all.length, typed);
    compare(Panel.rows(live(), "tomorrow", at)[0].kind, "move");
  }

  function test_orders() {
    const first = (typed, more) => { const row = Panel.rows(state(more), typed, at)[0]; return row ? [row.kind, row.label, row.note].join() : ""; };
    const busy = { now: thing("thesis", 42, 50) };
    compare(first("+", busy), "more,Give thesis 10 min more, until 18:38,");
    compare(first("+25m", busy), "more,Give thesis 25 min more, until 18:53,");
    compare(first("break 15m", busy), "break,Take a break for 15 min, until 18:35,");
    compare(first("pause: fix figure 3", busy), "break,Pause thesis, with 42m,next: fix figure 3");
    compare([first("pause"), first("done"), first("break 15m"), first("break 15m -5m")], ["", "", "break,Take a break for 15 min, until 18:35,", "break,Take a break for 15 min, until 18:35,"], "nothing runs");
    compare(first("done", busy), "done,Finish thesis, with 42m,");
    const clock = Object.assign({}, Focus.DEFAULTS, { time: "clock" });
    compare(first("done", Object.assign({ settings: clock }, busy)), "done,Finish thesis, with 0:42,", "as it is wanted");
    compare(first("drop", busy), "drop,Cancel thesis,");
    compare(first("go on", { paused: [aside("api", 5, "the tests")] }), "paused,Go on with api from now,the tests");
    compare(first("not working 2 hours"), "quiet,Ask nothing until 20:20,");
    compare([first("remind me every 5m"), first("ask after off"), first("usually 45m"), first("time format 1:20")], ["set,Remind me every 5 min past the limit,now 10 min", "set,Never ask what I do,now 20 min", "set,Use 45 min as the limit when none is said,now 50 min", "set,Write times as 1:20,now 1h 20m"]);
    for (const settings of [Focus.DEFAULTS, { every: 0, ask: 0, away: 0, limit: 0, time: "clock", watch: false }])
      compare(Panel.rows(state({ settings: settings }), "settings", at).map((row) => Panel.setRows(row.name, row.value, state(), at)[0].wrong), Array(6).fill(false), "what is there at first is understood");
    const value = (name, typed) => { const row = Panel.setRows(name, typed, state(), at)[0]; return [row.label, row.note, row.wrong].join(); };
    compare([value("every", "5m"), value("every", " 5 "), value("ask", "off"), value("time", "1:20"), value("watch", "off")], ["Remind me every 5 min past the limit,now 10 min,false", "Remind me every 5 min past the limit,now 10 min,false",
      "Never ask what I do,now 20 min,false", "Write times as 1:20,now 1h 20m,false", "Do not use ActivityWatch,now on,false"]);
    compare([["every", ""], ["every", "soon"], ["limit", "tomorrow"], ["watch", "5m"], ["time", "off"]].map((one) => value(one[0], one[1])), ["Type a time like 10m, or off,now 10 min,true", "Type a time like 10m, or off,now 10 min,true",
      "Type a time like 50m, or off,now 50 min,true", "Type on or off,now on,true", "Type 42m or 1:20,now 1h 20m,true"], "and never something to start");
    compare(Panel.rows(state(), "settings", at).map((row) => row.note), ["10 min", "20 min", "15 min", "50 min", "1h 20m", "on"]);
    compare([first("away after 30m"), first("away after off"), first("activitywatch off")], ["set,Ask what to do with the time when I was away for 30 min,now 15 min", "set,Never ask about the time I was away,now 15 min", "set,Do not use ActivityWatch,now on"]);
    compare(["log", "settings", "reset", "late", "log in"].map((typed) => Panel.page(typed, state(), at)), ["Log", "Settings", "Reset", "", ""]);
    compare(first("> kitty font"), "park,Keep \u201ckitty font\u201d in the inbox,");
    compare(first("buy cable tomorrow at 2pm"), "add,Add \u201cbuy cable\u201d as a new task, due tomorrow 14:00,");
    compare(first("buy cable start tomorrow"), "add,Add \u201cbuy cable\u201d as a new task, scheduled tomorrow,");
    compare(Panel.rows(state(), "buy cable tomorrow", at).map((row) => row.kind + !!row.order), ["addtrue", "newtrue"], "a last day does not say when to begin");
    compare(Panel.rows(state(), "buy cable start tomorrow", at).map((row) => row.kind), ["add"]);
    compare(first("late tomorrow", { tasks: tasks }), "move,Move \u201clate\u201d to tomorrow,due", "a task that is there gets the new day");
    const planned = Object.assign(task("late", "2026-12-22"), { due: "", scheduled: "2026-12-22" }), both = Object.assign({}, planned, { due: "2026-12-23" });
    compare(first("late tomorrow", { tasks: [planned] }), "move,Move \u201clate\u201d to tomorrow,scheduled", "the day it has is the one that moves");
    compare(first("late tomorrow", { tasks: [both] }), "move,Move \u201clate\u201d to tomorrow,due");
    compare(first("late start tomorrow due saturday", { tasks: [both] }), "move,Move \u201clate\u201d to scheduled tomorrow, due Sat,");
    compare(first("late due tomorrow", { tasks: [planned] }), "move,Move \u201clate\u201d to tomorrow,due");
    const moving = (one, typed) => Focus.moving(one, Panel.meaning(typed, state(), at), at).join(" ");
    compare([moving(planned, "late tomorrow"), moving(both, "late tomorrow !"), moving(planned, "late start tomorrow due 14:00 30m +thesis")],
      ["--set-scheduled 2026-12-25", "--due 2026-12-25 --set-priority high", "--due 2026-12-25T14:00 --set-scheduled 2026-12-25 --duration 30 --add-project Thesis"]);
  }

  function full(more) {
    return Object.assign(task("Read chapter 4", "2026-12-26"), { due: "2026-12-28T14:00", scheduled: "2026-12-26", status: "todo", minutes: 80, every: "", projects: ["Thesis"], tags: ["deep"], contexts: ["home"], priority: "high" }, more);
  }

  function test_aTaskAsALine() {
    const line = (more) => Panel.lineOf(full(more), state(), at);
    compare(line(), "Read chapter 4 +thesis #deep @home ! 1h 20m scheduled 26 dec due 28 dec 14:00 ");
    const bare = { due: "", scheduled: "", minutes: 0, projects: [], tags: [], contexts: [], priority: "none" };
    const named = (title, more) => line(Object.assign({ title: title }, bare, more));
    compare([named("x"), named("x", { due: "2026-12-24" }), named("x", { due: "2026-12-20" }), named("x", { every: "every week on Monday", scheduled: "2026-12-25" }), named("x", { priority: "medium" })],
      ["x ", "x due today ", "x due 2026-12-20 ", "x every monday scheduled tomorrow ", "x medium priority "]);
    compare([named("friday report"), named("report friday"), named("call at 14:00", { due: "2026-12-24" }), named("fix #12"), named('the 5" screen', { due: "2026-12-24" })],
      ["friday report ", '"report friday" ', '"call at 14:00" due today ', '"fix #12" ', '"the 5\u201d screen" due today '], "a name is never read as something else");
    // Whatever it is, a line that was not touched changes nothing.
    const odd = [full(), full(bare), full({ every: "every month on the 5th" }), full({ every: "every 2 weeks" }), full({ title: 'Read "Dune" on friday' }), full({ title: "the 5\" screen +1 @x" }), full({ projects: ["Thesis", "Unknown one"] }),
      full({ contexts: ["at home"] }), full({ due: "2025-01-02", scheduled: "2028-02-29T09:00" }), full({ title: "done" }), full({ title: "50m" }), full({ priority: "lowest" }), full({ title: "due", due: "2026-12-24" })];
    odd.forEach((one) => { const text = Panel.lineOf(one, state(), at); compare(Panel.changes(one, text, text, state(), at).flags, [], text); });
  }

  function test_changingATask() {
    const change = (typed, more) => { const one = full(more), found = Panel.changes(one, Panel.lineOf(one, state(), at), typed, state(), at); return [found.flags.join(" "), found.said.join(", ")]; };
    compare(change("Read chapter 5 +thesis #deep @home ! 1h 20m scheduled 26 dec due 28 dec 14:00"), ["--set-title=Read chapter 5", "new name"]);
    compare(change("Read chapter 4 +thesis #deep @home ! 1h 20m scheduled 26 dec due 28 dec"), ["--due 2026-12-28T", "due Mon"], "the time goes too");
    compare(change("Read chapter 4 +thesis #deep @home ! 1h 20m due tomorrow"), ["--clear-scheduled --due 2026-12-25T", "not scheduled, due tomorrow"]);
    compare(change("Read chapter 4 #far 30m every monday scheduled 26 dec due 28 dec 14:00"),
      ["--recurrence every week on Monday --duration 30 --set-priority none --remove-project Thesis --remove-tag deep --add-tag far --remove-context home", "every Monday, 30 min, no priority, not Thesis, not #deep, #far, not @home"]);
    compare(change("Read chapter 4 +thesis #deep @home ! scheduled 26 dec due 28 dec 14:00 "), ["--clear-duration", "no limit"]);
    const planned = { due: "" };
    compare(change("Read chapter 4 +thesis #deep @home ! 1h 20m tomorrow", planned), ["--set-scheduled 2026-12-25", "scheduled tomorrow"], "it keeps the day it has");
    const one = full(), found = Panel.changes(one, Panel.lineOf(one, state(), at), "Read it due tomorrow", state(), at).task;
    compare([found.title, found.due, found.scheduled, found.day, found.minutes, found.projects.length, found.id], ["Read it", "2026-12-25", "", "2026-12-25", 0, 0, one.id], "shown before the vault answers");
    const rows = (typed) => Panel.editRows(one, Panel.lineOf(one, state(), at), typed, state(), at).map((row) => [row.kind, row.label, row.note].join());
    compare([rows(Panel.lineOf(one, state(), at)), rows("  "), rows("done")].map((all) => all[0].split(",")[0] + all[0].split(",")[1]), ["saveRead chapter 4", "saveWhat is it called?", "savedone"], "and no order");
    compare(rows("Read chapter 4 +"), ["project,Thesis,project"]);
    compare(Panel.editReading(full({ every: "every month on the 5th" }), Panel.lineOf(full({ every: "every month on the 5th" }), state(), at), "x due 26 dec", state(), at), ["every month on the 5th"], "what cannot be typed is at least said");
    compare([Panel.editable({ id: "nobody", name: "x" }, state()), Panel.editable(thing("x", 5, 50), state()).minutes, Panel.editable({ id: one.id }, state({ tasks: [one] })).title], [null, 50, one.title]);
    compare(Panel.changes({ id: "", title: "x", minutes: 0 }, "x ", "x due tomorrow", state(), at).said, ["due tomorrow", "to the vault"]);
  }

  function test_goingBackToTheStart() {
    const entry = (name, from, to, more) => Object.assign({ name: name, since: after(from), until: after(to), done: false }, more);
    const log = [entry("api", -100, -70), entry("api", -60, -50), entry("api", -200, -190, { void: true })];
    const busy = state({ now: Object.assign(thing("api", 42, 50), { id: "api" }), tasks: [Object.assign(task("api"), { status: "in_progress" }), task("new")], log: log });
    const reset = (one, where) => { const found = Focus.resetting(one, where, at); return found ? [found.minutes, found.status, found.running, found.limit].join() : null; };
    compare(reset({ id: "api", name: "api" }, busy), "42,in progress,true,50");
    compare(reset({ id: "new", title: "new" }, busy), null, "there is nothing to go back from");
    compare(reset({ id: "api", title: "api" }, state({ tasks: [task("api")], log: log })), "40,,false,0", "what today says, without what was reset before");
    compare(reset({ id: "b", name: "b" }, state({ closed: [{ id: "b", name: "b", how: "cancelled", at: at }] })), "0,cancelled,false,0");
    compare([reset(Object.assign(aside("x", 0), { id: "" }), state({ paused: [Object.assign(aside("x", 0), { id: "" })] })), reset(aside("x", 5), state({ paused: [aside("x", 5)] }))], [null, "5,,false,0"]);
    compare(Panel.resetRows(Focus.resetting({ id: "api", name: "api" }, busy, at)).map((row) => row.kind + " " + row.note), ["no ", "yes 42m \u2192 0m, in progress \u2192 open, stops"], "Enter twice keeps it");
    const closed = [{ id: "b", name: "buy cable", how: "done", at: at }, { id: "new", name: "new", how: "done", at: at }];
    const list = (typed, more) => Panel.rows(state(Object.assign({ closed: closed, tasks: [task("new")], paused: [aside("later", 25)] }, more)), typed, at).map((row) => [row.kind, row.label, row.note].join());
    compare(list("reset"), ["reset,later,25m", "reset,buy cable,done"], "not what is open again already");
    verify(list("buy").includes("again,buy cable,done") && !list("").join().includes("buy cable") && !list("buy tomorrow").join().includes("again"), "found by its name only");
    compare(list("buy cable").filter((row) => row.startsWith("new"))[0], "new,buy cable,time only", "and the same can be done once more");
    compare(Focus.closing({ name: "b", id: "b" }, "cancelled", closed, at).map((one) => one.id + one.how), ["bcancelled", "newdone"]);
    const kept = Focus.readRest(JSON.stringify({ closed: closed.concat([{ name: "old", at: at - 9 * 86400000 }, null, { name: 5 }]) }), at).closed;
    compare(kept.map((one) => one.name), ["buy cable", "new"]);
    compare(list("buy", { paused: [], tasks: [] }).slice(0, 2), ["new,buy,time only", "again,buy cable,done"], "what is done is never first");
    // Finished by mistake: its time waits, as it was with its pauses, and Reset is still there.
    const was = Focus.pausing(Object.assign(thing("api", 80, 90), { id: "api", parts: [after(-200)] }), "", [], at, after(-60))[0];
    const over = Focus.closing({ name: "api", id: "api" }, "done", [], at, was), again = Focus.readRest(JSON.stringify({ closed: over }), at).closed[0];
    const row = Panel.rows(state({ closed: [again] }), "api", at).filter((one) => one.kind === "again")[0];
    compare([row.kind, row.note, row.closed.name, row.found.status], ["again", "done \u00b7 1h 20m", "api", "done"]);
    const waits = Focus.reopened(again, state({ closed: [again] }), at);
    compare([waits.name, waits.id, waits.spent, waits.minutes, waits.parts, waits.at], ["api", "api", 80, 90, [after(-200), after(-60)], at]);
    compare(Focus.stretches({ id: "api", name: "api" }, state({ closed: [again] })), [after(-200), after(-60)], "Reset takes all of it back");
    compare(Focus.closing({ name: "api" }, "done", [again], at, null).map((one) => one.id), ["", "api"], "another one with that name is not the task");
    compare(Focus.reopened(closed[0], state(), at), null, "it never ran");
    compare(Focus.reopened({ id: "api", name: "api", how: "done", at: at }, state({ log: log }), at).spent, 40, "from before its time was kept with it");
    compare(Focus.reopened({ id: "", name: "relax", how: "done", at: at, spent: 0 }, state(), at).name, "relax", "nothing else knows it");
  }

  function test_whatTheNotesHearOfAnUndo() {
    const entry = (id, from, to, more) => Object.assign({ name: "n", id: id, since: from, until: to }, more);
    const day = [entry("a", 1, 100000), entry("b", 200000, 400000), entry("", 500000, 700000)];
    compare(Focus.turned(day, day), []);
    compare(Focus.turned(day, day.slice(1)), [{ id: "a", add: [], drop: [1] }]);
    compare(Focus.turned(day.slice(1), day), [{ id: "a", add: [[1, 100000]], drop: [1] }]);
    compare(Focus.turned(day, [day[0], Object.assign({ void: true }, day[1])]), [{ id: "b", add: [], drop: [200000] }], "taken back");
    compare(Focus.turned(day, [day[0], entry("b", 200000, 300000), day[2]]).map((one) => [one.id, one.add.length, one.drop.length].join()), ["b,0,1", "b,1,1"], "with another end");
  }

  // What ran when a step was taken back goes on without the time that passed since, also for the
  // steps before it.
  function test_stepsBack() {
    const x = thing("x", 60), step = (label, ago, more) => Object.assign({ label: label, name: "x", at: after(-ago), goesOn: false, now: x, days: [], paused: [], away: { since: 1, until: 2 } }, more);
    const told = (one) => [one.now ? `${Focus.elapsed(one.now, at)}m since ${Focus.elapsed({ since: one.now.began }, at)}` : "nothing", one.days.map((entry) => Focus.minutesOf(entry)).join("+")].join(", ");
    let out = Focus.takenBack([step("finish", 20)], at);
    compare([told(out.was), out.left.length, out.was.away, out.was.now.parts], ["40m since 0, 40", 0, null, [x.began]]);
    compare(out.was.now.minutes, x.minutes);
    compare(told(Focus.takenBack([step("limit", 20, { goesOn: true })], at).was), "60m since 60, ", "it never stopped");
    compare(told(Focus.takenBack([step("finish", 0.5)], at).was), "60m since 60, ", "at once");
    compare(told(Focus.takenBack([step("start", 20, { now: null })], at).was), "nothing, ");
    // A change, an earlier start, and then finished 20 minutes ago by mistake.
    const late = Object.assign({}, x, { since: after(-50), began: after(-50) });
    out = Focus.takenBack([step("change", 40, { goesOn: true, now: late }), step("change", 30, { goesOn: true, now: late }), step("finish", 20)], at);
    compare([told(out.was), out.left.map(told)], ["40m since 0, 40", ["30m since 0, 30", "30m since 0, 30"]]);
    out = Focus.takenBack(out.left, at);
    compare([told(out.was), out.left.map(told)], ["30m since 0, 30", ["30m since 0, 30"]], "the gap is there once");
    // Before a break it is about another stretch.
    out = Focus.takenBack([step("change", 55, { goesOn: true }), step("break", 50), step("finish", 20)], at);
    compare(out.left.map(told), ["60m since 60, ", "60m since 60, "]);
    const day = [{ name: "y", id: "", since: after(-90), until: after(-45), done: false }];
    compare(told(Focus.takenBack([step("finish", 20, { days: day })], at).was), "40m since 0, 45+25", "never twice at the same time");
  }

  function test_takingBackAChange() {
    const was = { id: "a", title: "Send it", due: "2026-12-24", scheduled: "2026-12-23T09:00", minutes: 30, every: "", priority: "high", projects: ["Thesis"], tags: ["read"], contexts: [], day: "2026-12-23" };
    const back = (typed, task) => { const one = task || was, line = Panel.lineOf(one, state(), at); return Focus.reverting(one, Panel.changes(one, line, typed, state(), at).flags).join(" "); };
    compare(back("Send all +thesis #read ! 30m scheduled 2026-12-23 09:00 due today"), "--set-title=Send it");
    compare(back("Send it #new 45m due tomorrow 14:00"), "--set-scheduled 2026-12-23T09:00 --due 2026-12-24T --duration 30 --set-priority high --add-project Thesis --add-tag read --remove-tag new");
    const bare = Object.assign({}, was, { due: "", scheduled: "", minutes: 0, priority: "none", projects: [], tags: [] });
    compare(back("Send it every monday 20m due friday ! @home", bare), "--clear-scheduled --clear-due --clear-recurrence --clear-duration --set-priority none --remove-context home");
    compare(back("Send it", Object.assign({}, bare, { every: "every day" })), "--clear-scheduled --recurrence every day");
    // Another day from the list: what it had already is not taken away.
    const moved = (typed) => Focus.reverting(was, Focus.moving(was, Panel.meaning(typed, state(), at), at)).join(" ");
    compare(moved("send tomorrow +thesis #new"), "--due 2026-12-24 --remove-tag new");
  }

  // Into something that belongs to a row, and back to that row.
  QtObject {
    id: stepping
    property var step: null
    property string name: "Now"
    property bool keepOrder: true
    property bool reads: true
    readonly property var filters: ({})
    property var names: ["a", "b", "c"]
    function rows() { return step?.list ? step.more.map((one) => ({ id: one.id, label: one.id, action: one })) : step ? [{ id: "yes", label: "Yes, reset it" }, { id: "no", label: "No" }] : names.map((name) => ({ id: name, label: name + " task" })); }
    function search(query) { return step && !step.list ? "" : query; }
    function reading() { return []; }
    function marks() { return []; }
    function more(row) {
      const gone = (did) => (one) => { test.did.push(did + " " + row.id); stepping.names = stepping.names.filter((name) => name !== row.id); };
      return { label: `Now \u203a ${row.id}`, list: true, more: [{ id: "edit", key: "super+e", step: () => ({ label: "Edit", text: row.label, moves: row.id, names: ["a", "b", "c"] }) }, { id: "note", key: "super+g", run: () => test.did.push("note " + row.id) },
        { id: "done", key: "super+f", stay: true, says: () => "", run: gone("done") }, { id: "plus", key: "+", stay: true, says: () => "+", run: () => {} }] };
    }
    function actions(row, query) {
      return step?.list ? [Object.assign({}, row?.action, { key: "enter" })].concat(step.more, { key: "left", always: true, back: true }) : step?.moves ? [{ key: "enter", label: "save", shows: () => step.moves, run: () => stepping.names = step.names }]
        : step ? [{ key: "enter", label: "reset", run: (row) => test.did.push(row.id) }]
        : [{ key: "enter", label: "start", afresh: true, run: (row) => test.did.push("start " + row.id) }, { key: "right", label: "more", step: more }, { key: "super+r", label: "reset", step: (row) => ({ label: `Reset ${row.id}?`, question: true }) },
          { key: "super+e", label: "edit", step: (row) => ({ label: "Edit", text: row.label }) },
          { key: "super+m", label: "move", step: () => ({ label: "Move", moves: "z", names: ["a", "c", "z"] }) }, { key: "super+g", label: "gone", step: () => ({ label: "Gone", moves: "?", names: ["a", "c"] }) },
          { key: "super+f", label: "finish", sure: "finish", stay: true, once: true, run: (row) => { test.did.push("finish " + row.id); stepping.names = stepping.names.filter((name) => name !== row.id); } },
          { key: "super+x", label: "cancel it", sure: "cancel it", stay: true, once: true, run: (row) => test.did.push("cancel " + row.id) }];
    }
  }

  // What runs stands above the list, and the keys are about it until a task is chosen.
  function test_thePointerLeavesWhatRunsAlone() {
    tasks = [task("a"), task("b"), task("c")];
    now = thing("x", 5);
    open();
    const list = findChild(view, "list"), row = (i) => (i + 0.5) * Tokens.rowHeight;
    compare([model.selected, model.matches.length], [-1, 3]);
    [0, 1, 2].forEach((i) => mouseMove(list, 50, row(i)));
    compare(model.selected, -1);
    mouseClick(list, 50, row(1), Qt.RightButton);
    compare([model.selected, model.item.label, did.length], [1, "b", 0]);
    mouseClick(list, 50, row(1), Qt.RightButton);
    compare(model.selected, -1, "once more lets go of it");
    mouseWheel(list, 50, row(1), 0, -120);
    compare(model.selected, -1);
    mouseClick(list, 50, row(2));
    compare(did.slice(0, 1), ["task c 0"], "a click still begins it");
  }

  function test_aStepAndBack() {
    model.only = stepping;
    model.items = Qt.binding(() => stepping.rows());
    open();
    type("task");
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_R, Qt.MetaModifier);
    compare([findChild(view, "prompt").text, model.text, model.item.id, findChild(view, "hint").visible, did.length], ["Reset b?", "", "yes", false, 0]);
    keyClick(Qt.Key_Escape);
    compare([model.text, model.item.id, did.length, findChild(view, "prompt").text], ["task", "b", 0, "Now"], "Esc goes back, and does not close");
    waitForPolish(Window.window); // the buttons are where they were
    mouseClick(findChild(view, "button-press:super+r"));
    waitForPolish(Window.window);
    mouseClick(findChild(view, "button-press:enter"));
    compare([did.join(), model.item.id, model.text], ["yes", "b", "task"], "so does the answer, and the mouse is enough");
    keyClick(Qt.Key_E, Qt.MetaModifier);
    compare([findChild(view, "input").text, findChild(view, "input").cursorPosition], ["b task", 6], "ready to be changed");
    keyClick(Qt.Key_E, Qt.MetaModifier);
    compare([did.join(), model.text], ["yes", "b task"], "again: what is being typed is not lost to the leader menu");
    mouseClick(view, 5, 600);
    compare(did.slice(-1)[0], "closed", "a click beside it closes all of it");
    stepping.step = null;
    model.only = Qt.binding(() => test.mode);
    model.items = Qt.binding(() => test.mode.rows("", model.query));
  }

  // All that can be done with a row, one step further, and back.
  function test_moreOfARow() {
    const at = () => [model.step?.label ?? "", model.text, model.item?.id].join();
    listed();
    type("task");
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Left);
    keyClick(Qt.Key_Right);
    compare(at(), ",task,b", "inside the text it moves in the text");
    keyClick(Qt.Key_Right);
    compare(at(), "Now \u203a b,,edit");
    keyClick(Qt.Key_Left);
    compare(at(), ",task,b");
    keyClick(Qt.Key_Right);
    keyClick(Qt.Key_Return);
    compare(at(), "Edit,b task,yes");
    keyClick(Qt.Key_Escape);
    compare(at(), "Now \u203a b,,edit", "Esc is one step");
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_Return);
    compare([at(), did.length], [",task,b", 0], "what is done goes back all the way");
    keyClick(Qt.Key_L, Qt.MetaModifier);
    type("do");
    compare(at(), "Now \u203a b,do,done");
    keyClick(Qt.Key_Left);
    compare(at(), "Now \u203a b,do,done", "inside the text it moves in the text");
    keyClick(Qt.Key_H, Qt.MetaModifier);
    compare(at(), ",task,b");
    keyClick(Qt.Key_L, Qt.MetaModifier);
    type("do");
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_Return);
    compare([at(), did.join(), model.meant], [",,a", "done b", false], "the list stays, Enter hit twice begins nothing, and what was typed is gone");
    keyClick(Qt.Key_Right);
    keyClick(Qt.Key_Plus, Qt.ShiftModifier);
    compare(at(), ",+,", "the key it tells works there as well");
    listed();
    keyClick(Qt.Key_Right);
    keyClick(Qt.Key_G, Qt.MetaModifier);
    compare(did, ["note a", "closed"], "what is done elsewhere closes the panel");
    unlisted();
  }

  // Its keys go on while something is typed, so it is still there.
  function test_whatRunsStaysInSight() {
    const about = { log: [], gaps: [], at: at, length: Focus.length, now: { name: "thesis", since: after(-20), text: "20m", over: false, alone: false } };
    let page = "";
    model.only = Object.assign({}, mode, { unpicked: true, day: about, page: () => page, actions: () => [{ key: "super+b", label: "break", above: true, always: true, run: () => test.did.push("break") }] });
    open();
    const day = findChild(view, "day"), full = day.height;
    compare([day.visible, findChild(view, "running").visible], [true, true]);
    type("la");
    compare([day.visible, findChild(view, "running").visible, findChild(day, "name").text, day.height < full], [true, false, "thesis", true]);
    waitForPolish(Window.window);
    mouseClick(findChild(view, "above-press:super+b"));
    compare(did, ["break", "closed"]);
    page = "Log";
    type("t");
    compare(day.visible, false, "a list of its own is not about that");
    model.only = Object.assign({}, model.only, { page: () => "", day: Object.assign({}, about, { now: null }) });
    compare(day.visible, false, "nothing runs");
    model.only = Qt.binding(() => test.mode);
  }

  function listed() {
    stepping.names = ["a", "b", "c"];
    model.only = stepping;
    model.items = Qt.binding(() => stepping.rows());
    open();
  }

  function unlisted() {
    stepping.step = null;
    stepping.names = ["a", "b", "c"];
    model.only = Qt.binding(() => test.mode);
    model.items = Qt.binding(() => test.mode.rows("", model.query));
  }

  // What was changed can be somewhere else in the list, and is what the next key is about.
  function test_whatWasChangedStaysChosen() {
    listed();
    keyClick(Qt.Key_Down);
    model.act("press:super+m");
    keyClick(Qt.Key_Return);
    compare([model.selected, model.item.id], [2, "z"]);
    listed();
    keyClick(Qt.Key_Down);
    model.act("press:super+g");
    keyClick(Qt.Key_Return);
    compare([model.selected, model.item.id], [1, "c"], "it is gone: what has its place, not the first one");
    unlisted();
  }

  // The first row is only there for Enter. Nobody chose it, so it is not finished at once.
  function test_theFirstRowIsNotFinishedAtOnce() {
    const note = () => findChild(findChild(view, "list").itemAtIndex(model.selected), "note").text;
    const later = () => model.struck = null; // more than half a second
    listed();
    model.act("press:super+f");
    compare([did.length, note()], [0, "super+f again to finish"]);
    model.act("press:super+f");
    compare(did.length, 0, "a key that was hit twice");
    later();
    model.act("press:super+x");
    compare([did.length, note()], [0, "super+x again to cancel it"], "another key asks for itself");
    later();
    keyClick(Qt.Key_Down);
    compare([model.armed, note()], ["", ""]);
    model.act("press:super+f");
    compare(did, ["finish b"], "this one was chosen");
    later();
    model.act("press:super+f");
    compare(did, ["finish b", "finish c"], "and goes on from there");
    listed();
    model.act("press:super+f");
    later();
    model.act("press:super+f");
    compare(did, ["finish a"], "twice is meant");
    listed();
    type("c");
    model.act("press:super+x");
    compare(did, ["cancel c"], "so is what is typed");
    keyClick(Qt.Key_Backspace);
    later();
    model.act("press:super+x");
    compare(did, ["cancel c"], "and not when it is typed no more");
    listed();
    mouseClick(findChild(view, "list"), 50, Tokens.rowHeight / 2, Qt.RightButton);
    model.act("press:super+f");
    compare(did, ["finish a"], "the mouse chooses too");
    unlisted();
    // What ran is finished, and then the first row is selected by itself.
    now = thing("x", 5);
    open();
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Up);
    compare([model.selected, model.meant], [-1, false]);
    now = null;
    compare([model.selected, model.meant], [0, false]);
  }

  function test_adding() {
    open();
    const add = findChild(view, "button-press:ctrl+s");
    verify(add.visible && !add.enabled, "said, but there is nothing to add yet");
    keyClick(Qt.Key_S, Qt.ControlModifier);
    compare(did, []);
    type("buy cable 2m");
    keyClick(Qt.Key_S, Qt.ControlModifier);
    compare(did, ["add buy cable 2m", "closed"], "every letter that was typed");
    const details = (typed) => { const it = state(); return Focus.details(Panel.meaning(typed, it, at), at).join(" "); };
    compare(details("read paper tomorrow 09:00 +Thesis #read !! 45m"), "--due 2026-12-25T09:00 --project Thesis --tag read --priority highest --duration 45");
    compare(details("pay the bill start tomorrow due monday"), "--due 2026-12-28 --scheduled 2026-12-25");
    compare(details("run every day"), "--scheduled 2026-12-24 --recurrence every day");
    compare(details("just a name"), "");
    tasks = [];
    open();
    compare(findChild(view, "empty").text, "No tasks");
    keyClick(Qt.Key_Return);
    compare(did, []);
  }

  function test_nameAndTimeInTheBar() {
    const about = findChild(button, "note");
    const full = button.width;
    verify(about.visible && !Qt.colorEqual(about.color, Tokens.attention));
    button.maximumTextWidth = 60;
    tryVerify(() => button.width < full, 1000, "the name gives way");
    verify(!about.truncated, "the time does not");
    button.alert = true;
    verify(Qt.colorEqual(about.color, Tokens.attention) && Qt.colorEqual(button.tone, Tokens.tx), "it is the time that is over");
    compare(findChild(button, "alert").visible, true);
    button.note = "";
    verify(Qt.colorEqual(button.tone, Tokens.attention));
  }
}
