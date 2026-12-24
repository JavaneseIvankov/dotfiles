import QtQuick
import QtTest
import qs.components
import qs.modules.picker
import "../../quickshell/utils/Focus.js" as Focus

// The one thing you do now: what is typed, how time is told, and which rows there are. The
// real panel and bar are tested with real keys in tests/focus-nested.sh.
TestCase {
  id: test
  name: "Focus"
  width: 1200
  height: 700
  visible: true
  when: windowShown

  readonly property real at: new Date(2026, 11, 24, 18, 20, 40).getTime()
  property var did: []
  property var now: null
  property var tasks: []

  readonly property var mode: ({
    name: "Now", hint: "a task", empty: "No tasks", filters: {}, keepOrder: true, asks: true, most: 0,
    rows: (filter, query) => Focus.rows(test.now, test.tasks, query, test.at),
    search: (query) => Focus.parse(query).name,
    actions: (row, query) => [{ key: "enter", label: "start", run: (chosen) => test.did.push([chosen.kind, chosen.label, chosen.minutes].join(" ")) },
      { key: "ctrl+s", label: "add", always: query !== "", off: query === "", run: () => test.did.push("add " + query) }]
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

  function task(title, day, priority) {
    return { id: title, title: title, day: day, priority: priority || "none", path: "/v/" + title + ".md" };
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
    tasks = [task("later", "2026-12-26"), task("some day", ""), task("urgent", "", "high"), task("today", "2026-12-24"), task("late", "2026-12-22")];
  }

  function test_whatIsTyped() {
    const parse = (text) => { const found = Focus.parse(text); return found.name + "|" + found.minutes; };
    compare(["shell 90m", "shell 1h", "shell 1h30m", "shell 1h30", "shell 2H", " shell  5m "].map(parse), ["shell|90", "shell|60", "shell|90", "shell|90", "shell|120", "shell|5"]);
    compare(["chapter 12", "run 5k", "shell90m", "90m later", "", "shell 0m", "shell 99h"].map(parse), ["chapter 12|0", "run 5k|0", "shell90m|0", "90m later|0", "|0", "shell 0m|0", "shell 99h|0"]);
    compare(parse("25m"), "|25", "only a limit, for the task chosen next");
  }

  function test_time() {
    const thing = { name: "x", since: at, minutes: 0 };
    const after = (minutes) => at + minutes * 60000;
    compare([0, 1, 42, 60, 605].map((m) => Focus.spent(thing, after(m))), ["0:00", "0:01", "0:42", "1:00", "10:05"]);
    compare(Focus.spent(thing, at + 30000), "0:01", "minutes as on the clock: 18:20 to 18:21");
    compare(Focus.spent(thing, at - 5000000), "0:00", "a clock that was set back");
    verify(!Focus.isOver(thing, after(9999)));
    const limited = { name: "x", since: at, minutes: 90 };
    compare([Focus.until(limited), Focus.until(thing)], ["until 19:50", ""]);
    compare([89, 90, 112].map((m) => Focus.spent(limited, after(m)) + Focus.isOver(limited, after(m))), ["1:29false", "1:30 of 1:30true", "1:52 of 1:30true"]);
  }

  function test_days() {
    compare(["2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-30", "2026-12-31", "2027-01-03", "", "soon"].map((day) => Focus.dayText(day, at)),
      ["2 days late", "1 day late", "today", "tomorrow", "Sat", "Wed", "31 Dec", "3 Jan", "", ""]);
    compare(Focus.dayText("2026-12-24T09:00", at), "today");
    const midnight = new Date(2026, 11, 25, 0, 0, 1).getTime();
    compare(Focus.dayText("2026-12-24", midnight), "1 day late");
  }

  function test_whatWasKept() {
    compare(Focus.read('{"name":"x","since":5,"minutes":25}'), { name: "x", id: "", path: "", since: 5, minutes: 25 });
    compare(["", "{", "null", "[]", '{"name":""}', '{"name":"x"}', '{"name":5,"since":5}'].map(Focus.read), Array(7).fill(null));
    compare([Focus.parseTasks(""), Focus.parseTasks("{}"), Focus.parseTasks('[{"id":"a","title":"b"},{"id":"a"},null]')], [null, null, [{ id: "a", title: "b" }]]);
  }

  function test_rows() {
    open();
    compare(shown(), ["late, 2 days late", "today, today", "later, Sat", "urgent", "some day"]);
    compare(model.items.map((row) => row.mark), ["needs", "", "", "", ""]);
    now = { name: "today", id: "today", since: at - 42 * 60000, minutes: 0 };
    compare(shown(), ["today, 0:42", "late, 2 days late", "later, Sat", "urgent", "some day"], "what runs is first, and only once");
    compare(findChild(view, "prompt").text, "Now");
    now = { name: "today", id: "today", since: at - 42 * 60000, minutes: 30 };
    model.select(0, false);
    compare([model.item.note, model.item.alert, model.item.minutes], ["0:42 of 0:30", true, 0]);
    type("25m");
    compare([model.item.note, model.item.alert, model.item.minutes], ["until 18:45", false, 25], "a new limit for what runs");
  }

  function test_typing() {
    open();
    type("late");
    compare(shown(), ["late, 2 days late", "later, Sat"], "a task with this name is not offered as something new");
    type("x 25m");
    compare(shown(), ["latex, until 18:45", "later, until 18:45"], "what is right before what is close");
    keyClick(Qt.Key_Return);
    compare(did, ["new latex 25", "closed"]);
    open();
    type("urg 1h");
    compare(shown(), ["urgent, until 19:20", "urg, until 19:20"]);
    keyClick(Qt.Key_Return);
    compare(did, ["task urgent 60", "closed"], "a limit for a task");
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
