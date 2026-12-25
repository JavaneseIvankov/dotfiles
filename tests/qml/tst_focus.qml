import QtQuick
import QtTest
import qs.components
import qs.modules.focus
import qs.modules.picker
import "../../quickshell/utils/Focus.js" as Focus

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
  readonly property var live: state({ now: now, paused: paused, tasks: tasks })

  readonly property var mode: ({
    name: "Now", hint: "a task", help: "50m", empty: "No tasks", filters: {}, keepOrder: true, asks: true, reads: true, most: 0,
    rows: (filter, query) => Focus.rows(test.live, query, test.at),
    search: (query) => Focus.wanted(query, test.live, test.at),
    reading: (query) => Focus.reading(query, test.live, test.at),
    marks: (query) => Focus.meaning(query, test.live, test.at).marks,
    actions: (row, query) => [{ key: "enter", label: "start", run: (chosen) => test.did.push([chosen.kind, chosen.label, chosen.it.minutes].join(" ")) },
      { key: "ctrl+s", label: "only add", always: query !== "", off: query === "", run: () => test.did.push("add " + query) }]
  })

  PickerModel {
    id: model
    only: test.mode
    items: mode.rows("", query)
    onCancelled: test.did.push("closed")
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
    compare([89, 90, 112].map((m) => Focus.spent(limited, after(m)) + Focus.isOver(limited, after(m))), ["1h 29mfalse", "1h 30m of 1h 30mtrue", "1h 52m of 1h 30mtrue"]);
    compare(Focus.spent(limited, after(112), "clock"), "1:52 of 1:30");
    compare([0, 120, 121].map((m) => Focus.pause(at, after(m))), [0, 120, -1], "after a night it is no pause any more");
    compare([5, 59, 60, 90].map(Focus.told), ["5 min", "59 min", "1h", "1h 30m"]);
  }

  function test_days() {
    compare(["2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-30", "2026-12-31", "2027-01-03", "", "soon"].map((day) => Focus.dayText(day, at)),
      ["2 days late", "1 day late", "today", "tomorrow", "Sat", "Wed", "31 Dec", "3 Jan", "", ""]);
    compare(Focus.dayText("2026-12-24T09:00", at), "today");
    const midnight = new Date(2026, 11, 25, 0, 0, 1).getTime();
    compare(Focus.dayText("2026-12-24", midnight), "1 day late");
  }

  function test_whatWasKept() {
    compare(Focus.read('{"name":"x","since":5,"minutes":25}'), { name: "x", id: "", path: "", since: 5, began: 5, minutes: 25, vault: false }, "also from before there were pauses");
    compare(["", "{", "null", "[]", '{"name":""}', '{"name":"x"}', '{"name":5,"since":5}'].map(Focus.read), Array(7).fill(null));
    compare([Focus.parseVault(""), Focus.parseVault("[]"), Focus.parseVault('{"tasks":[{"id":"a","title":"b"},{"id":"a"},null],"projects":["P",5]}')], [null, null, { tasks: [{ id: "a", title: "b" }], projects: ["P"] }]);
    const nothing = { paused: [], rest: null, quiet: 0, settings: Focus.DEFAULTS };
    compare(["", "{", "null", "[]", '{"paused":5,"rest":{},"quiet":"x","settings":{"every":-1,"ask":"x","time":5}}'].map((text) => Focus.readRest(text, at)), Array(5).fill(nothing));
    const kept = Focus.readRest(JSON.stringify({ paused: [aside("a", 5, "go on"), Object.assign(aside("old", 5), { at: at - 9 * 86400000 })], rest: { since: at, minutes: 5 }, quiet: after(5), settings: { every: 0, time: "clock" } }), at);
    compare([kept.paused.map((one) => one.name + one.spent + one.line).join(), kept.rest.minutes, kept.quiet, kept.settings], ["a5go on", 5, after(5), { every: 0, ask: 20, limit: 50, time: "clock" }]);
    compare(Focus.readRest(JSON.stringify({ quiet: after(-1) }), at).quiet, 0);
  }

  function test_beginningAndGoingOn() {
    const begin = (typed, more, task) => { const it = state(more); const next = Focus.begin("x", task || null, Focus.meaning(typed, it, at), it, at); return [(at - next.since) / 60000, next.minutes].join(); };
    compare(begin("x"), "0,50", "the usual limit");
    compare(begin("x 25m"), "0,25");
    compare(begin("x -20m 25m"), "20,45", "25 minutes from now");
    compare(begin("x", {}, { id: "a", path: "", minutes: 90 }), "0,90", "what the task says");
    compare(begin("x", { settings: { every: 10, ask: 20, limit: 0 } }), "0,0", "no limit wanted");
    // After the question what you do, it most likely began back then.
    compare(begin("x", { present: after(-30) }), "30,50");
    compare(begin("x sekarang", { present: after(-30) }), "0,50");
    compare(begin("x", { present: after(-19) }), "0,50", "too short to ask");
    compare(begin("x", { present: after(-60), last: { until: after(-25) } }), "25,50", "since the last one was done");
    // The time goes on where it was, and there is some left to work.
    const on = (spent, limit, typed) => { const it = state(); const next = Focus.goOn(Object.assign(aside("x", spent), { minutes: limit }), typed ? Focus.meaning(typed, it, at) : null, it, at); return [(at - next.since) / 60000, next.began === at, next.minutes].join(); };
    compare([on(20, 50), on(45, 50), on(20, 0), on(20, 50, "x 15m")], ["20,true,50", "45,true,95", "20,true,0", "20,true,35"]);
    const list = ["a", "b", "c", "d", "e"].map((name) => aside(name, 1)), next = Focus.pausing(thing("C", 12), "fig 3", list, at);
    compare(next.map((one) => one.name + one.spent + one.line), ["C12fig 3", "a1", "b1", "d1", "e1"], "the same one once, by name as it has no id");
    compare(Focus.pausing(thing("z", 1), "", list, at).length, 5);
    compare([Focus.extended(thing("x", 20, 30), 10, at).minutes, Focus.extended(thing("x", 40, 30), 10, at).minutes], [40, 50]);
  }

  function test_whenThereIsSomethingToSay() {
    const said = (more) => { const found = Focus.due(state(more), at); return found ? found.kind + (Math.floor(at / 60000) - found.moment) : ""; };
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

  function test_whatIsInFront() {
    const guess = (front, more) => { const found = Focus.guess(state(Object.assign({ front: front, tasks: [task("Write thesis chapter 2"), task("Groceries"), task("Fix the bug")] }, more))); return found ? found.title || found.name : ""; };
    compare(["thesis-chapter-2.tex - nvim", "Groceries list", "thesis.pdf", "", "Bug hunting", "Write a letter"].map((front) => guess(front)), ["Write thesis chapter 2", "Groceries", "", "", "", ""]);
    compare(guess("api refactor", { paused: [aside("Refactor api tests", 5)] }), "", "half of the long words at least, and two");
    compare(guess("refactor tests", { paused: [aside("Refactor api tests", 5)] }), "Refactor api tests");
  }

  function test_theCard() {
    const say = (kind, more) => { const found = Focus.card(kind, state(more), at); return [found.text].concat(found.actions.map((one) => one.label + "=" + one.act)).join(); };
    compare(say("over", { now: thing("x", 50, 50) }), "Time is up,+10 min=more,break=break");
    compare(say("over", { now: thing("x", 61, 50) }), "11 min over,+10 min=more,break=break");
    compare(say("back", { paused: [aside("x", 5)] }), "Break is over,go on=resume,+5 min=rest");
    compare(say("back"), "Break is over,+5 min=rest");
    compare(say("ask"), "Doing what?,not working=quiet");
    compare(say("ask", { tasks: [task("Groceries")], front: "groceries" }), "Groceries?,yes=guess,not working=quiet");
    card.card = Focus.card("over", state({ now: thing("x", 61, 50) }), at);
    waitForRendering(card);
    verify(card.implicitHeight <= Tokens.barHeight, "one line");
    verify(card.implicitWidth < 340, `it is ${card.implicitWidth} wide`);
    ["more", "break", "open"].forEach((act) => mouseClick(findChild(card, "act-" + act)));
    compare(did, ["more", "break", "open"]);
    card.card = Focus.card("ask", state({ tasks: [task("Compare every kind of bread in the whole town")], front: "compare bread kind whole town" }), at);
    waitForRendering(card);
    verify(card.implicitWidth < 520 && findChild(card, "text").truncated, "a long name gives way");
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
    compare(shown(), ["later, fig 3 \u00b7 25m", "api, 5m", "late, 2 days late", "today, today", "urgent", "some day"], "what waits for you is first, and only once");
    now = Object.assign(thing("today", 42), { id: "today" });
    compare(shown().slice(0, 4), ["today, 42m", "later, fig 3 \u00b7 25m", "api, 5m", "late, 2 days late"]);
    compare(findChild(view, "prompt").text, "Now");
    paused = [];
    now = Object.assign(thing("today", 42, 30), { id: "today" });
    model.select(0, false);
    compare([model.item.note, model.item.alert], ["42m of 30m", true]);
    type("25m");
    compare([shown().join(), model.item.kind, model.item.it.minutes], ["today, until 18:45", "limit", 25], "a new limit for what runs");
  }

  function test_typing() {
    open();
    type("late");
    compare(shown(), ["late, 2 days late", "later, Sat"], "a task with this name is not offered as something new");
    type("x 25m");
    compare(shown(), ["latex, new, until 18:45", "later, until 18:45"], "what is right before what is close");
    compare(findChild(view, "reading").text, "25 min");
    keyClick(Qt.Key_Return);
    compare(did, ["new latex 25", "closed"]);
    open();
    type("urg 1h");
    compare(shown(), ["urgent, until 19:20", "urg, new, until 19:20"]);
    keyClick(Qt.Key_Return);
    compare(did, ["task urgent 60", "closed"], "a limit for a task");
  }

  function test_orders() {
    const first = (typed, more) => { const row = Focus.rows(state(more), typed, at)[0]; return row ? [row.kind, row.label, row.note].join() : ""; };
    const busy = { now: thing("thesis", 42, 50) };
    compare(first("+", busy), "more,10 min more,until 18:38");
    compare(first("+25m", busy), "more,25 min more,until 18:53");
    compare(first("break 15m", busy), "break,Break for 15 min,until 18:35");
    compare(first("jeda: fix figure 3", busy), "break,Pause,next: fix figure 3");
    compare(first("beres", busy), "done,thesis,42m");
    const clock = Object.assign({}, Focus.DEFAULTS, { time: "clock" });
    compare(first("beres", Object.assign({ settings: clock }, busy)), "done,thesis,0:42", "as it is wanted");
    compare(first("ga jadi", busy), "drop,thesis,forgotten");
    compare(first("lanjut", { paused: [aside("api", 5, "the tests")] }), "paused,api,the tests \u00b7 5m");
    compare(first("santai 2 jam"), "quiet,Not working,no questions until 20:20");
    compare(first("ingetin tiap 5m"), "set,Remind past the limit, every,10 min \u2192 5 min");
    compare(Focus.rows(state(), "atur", at).map((row) => row.note), ["10 min", "20 min", "50 min", "1h 20m \u2192 1:20"]);
    compare(Focus.rows(state({ settings: clock }), "atur", at).map((row) => [row.kind, row.note, row.it.value].join()).pop(), "set,1:20 \u2192 1h 20m,words", "Enter takes the other one");
    compare(first("> kitty font"), "park,kitty font,to the inbox");
    compare(first("beli kabel besok jam 2 siang"), "add,beli kabel,new, tomorrow 14:00");
    compare(first("late besok", { tasks: tasks }), "move,late,\u2192 tomorrow", "a task that is there gets the new day");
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
    const details = (typed) => { const it = state(); return Focus.details(Focus.meaning(typed, it, at), at).join(" "); };
    compare(details("read paper besok 09:00 +Thesis #read !! 45m"), "--scheduled 2026-12-25T09:00 --project Thesis --tag read --priority highest --duration 45");
    compare(details("bayar listrik due monday"), "--due 2026-12-28");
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
