import QtQuick
import QtTest
import qs.components
import qs.modules.picker
import "../../quickshell/utils/Modes.js" as Modes

// The prefixes of the launcher, with made-up modes. The real ones are tested with real
// keys in tests/modes-nested.sh.
TestCase {
  id: test
  name: "Modes"
  width: 1500
  height: 700
  visible: true
  when: windowShown

  property var did: []
  property var agentList: []
  property string style: "inline"

  readonly property var agents: ({
    key: ".a", name: "Agents", hint: "session", empty: "No AI sessions", filters: { "!": "need you" }, keepOrder: true, asks: false, most: 0,
    rows: (filter) => Modes.agentRows(test.agentList, filter, () => "6m"),
    search: (query) => query,
    actions: () => [{ key: "enter", label: "go there", run: (row) => test.did.push("jump " + row.id) }, { key: "alt+1", label: "copy", stay: true, run: (row) => test.did.push("copy " + row.id) }]
  })
  readonly property var commands: ({
    key: ".e", name: "Commands", hint: "", empty: "", filters: {}, keepOrder: false, asks: false, most: 0,
    rows: () => [{ id: "lock", label: "Lock" }, { id: "off", label: "Power Off", danger: true }],
    search: (query) => query,
    actions: () => [{ key: "enter", label: "run", run: (row) => test.did.push("run " + row.id) }]
  })
  readonly property var sums: ({
    key: "=", name: "Calculate", hint: "12*3", empty: "Not a sum yet", filters: {}, keepOrder: false, asks: true, most: 0,
    rows: (filter, query) => Modes.calculate(query) === null ? [] : [{ id: "result", label: Modes.calculate(query) }],
    search: () => "",
    actions: () => [{ key: "enter", label: "copy", run: (row) => test.did.push("copy " + row.label) }]
  })
  readonly property var list: ({
    key: ".", name: "Modes", hint: "a letter", empty: "", filters: {}, keepOrder: false, asks: false, most: 0,
    rows: () => [agents, commands, sums].map((mode) => ({ id: mode.key, label: `${mode.key} ${mode.name}` })),
    search: (query) => query,
    actions: () => [{ key: "enter", label: "search it", type: (row) => row.id + (row.id[0] === "." ? " " : "") }]
  })
  readonly property var jobs: ({
    key: ".j", name: "Jobs", hint: "", empty: "", filters: {}, keepOrder: true, asks: false, most: 0,
    rows: () => [{ id: "a", label: "write" }, { id: "b", label: "water" }],
    search: (query) => query,
    actions: () => [{ key: "enter", label: "start", afresh: true, run: (row) => test.did.push("start " + row.id) },
      { key: "alt+d", label: "done", stay: true, once: true, says: () => "", run: (row) => test.did.push("done " + row.id) }]
  })
  readonly property var all: [list, agents, commands, sums, jobs]

  PickerModel {
    id: model
    modes: test.all
    chips: test.style === "chips"
    items: mode ? mode.rows(filter, mode.asks ? query : "") : [{ label: "Calendar", icon: "" }, { label: ".config editor", icon: "" }]
    onPicked: (code, index, text) => test.did.push([code, index, text].join(" "))
    onCancelled: test.did.push("closed")
  }

  PickerView {
    id: view
    anchors.fill: parent
    model: model
  }

  function session(id, state, title) {
    return { id: id, name: id, state: state, title: title || "", agent: "claude", detail: state === "needs" ? "Which one?" : "", since: 1, unread: false };
  }

  function open(style, search) {
    test.style = style;
    model.request = { name: "apps", lines: 15, search: search || "" };
    findChild(view, "input").forceActiveFocus();
    waitForRendering(view);
    did = [];
  }

  function type(text) {
    for (const letter of text) keyClick(letter);
  }

  function shown() {
    return model.matches.map((match) => model.items[match.index].label);
  }

  function init() {
    model.request = null;
    agentList = [session("api-refactor", "needs", "Split the client"), session("docs", "working"), session("fix-login", "done")];
  }

  function test_grammar() {
    const parse = (text, locked) => { const s = Modes.parse(text, test.all, locked || ""); return [s.key, s.filter, s.query].join("|"); };
    compare(parse(""), "||");
    compare(parse("fire"), "||fire");
    compare(parse("."), ".||");
    compare(parse(". ag"), ".||ag");
    compare(parse(".a"), ".a||");
    compare(parse(".a fix it"), ".a||fix it");
    compare(parse(".a!"), ".a|!|");
    compare(parse(".a! x"), ".a|!|x");
    compare(parse(".a? x"), "||.a? x", "not a filter of this mode");
    compare(parse(".ap"), "||.ap", "more letters: ordinary text");
    compare(parse(".config"), "||.config");
    compare(parse(".z"), "||.z", "no such mode");
    compare(parse(" .a"), "|| .a", "a space first: ordinary text");
    compare(parse("x .a"), "||x .a");
    compare(parse("=2*3"), "=||2*3");
    compare(parse("fix", ".a"), ".a||fix");
    compare(parse("! fix", ".a"), ".a|!|fix");
    compare(parse("fix", ".a!"), ".a|!|fix");
    compare(parse(".e lock", ".a"), ".e||lock", "another prefix goes there directly");
    compare(Modes.parse(".a", [], "").key, "", "without modes nothing changes");
    compare([".a", ".a ", ".a! x", ".", ". ", "=", ".ap "].map((text) => Modes.finished(text, test.all)), ["", ".a", ".a!", "", "", "=", ""]);
  }

  function test_whatIsParked() {
    const text = JSON.stringify([["try another font", "a", "2026-12-28"], ["call home", "b", "2026-12-27"], ["buy a lamp", "c", "2026-12-20"], ["old one", "d", ""]]
      .map(([title, path, day]) => ({ title: title, path: path, day: day })));
    compare(Modes.parkedRows(text, "", "2026-12-28").map((row) => row.note), ["today", "yesterday", "8 days", ""]);
    compare(Modes.parkedRows(text, "font", "2026-12-28").map((row) => row.path), ["a"]);
    compare(Modes.parkedRows("", "", "2026-12-28"), []);
  }

  function test_calculator() {
    const sum = Modes.calculate;
    compare(["12*(3+4)", "0.1+0.2", "80+10%", "50%", "2^3^2", "-3+5", "10/4", "200*15%", "-2^2"].map(sum), ["84", "0.3", "88", "0.5", "512", "2", "2.5", "30", "-4"]);
    compare(["", "2+", "(2", "2)", "1/0", "abc", "2 3 x", "Qt.quit()", "1.2.3"].map(sum), Array(9).fill(null));
  }

  function test_rowsFromWhatTheShellKnows() {
    const at = (secs) => ({ secs: secs, nanos: 0 });
    const rows = Modes.windowRows([{ id: 1, title: "old", app_id: "a", workspace_id: 1, focus_timestamp: at(5) }, { id: 2, title: "now", app_id: "b", workspace_id: 1, focus_timestamp: at(9) },
      { id: 3, title: "before", app_id: "c", workspace_id: 2, focus_timestamp: at(8) }], [{ id: 1, idx: 1, is_focused: true, active_window_id: 2 }, { id: 2, idx: 2, name: "web" }], { 1: "notes" });
    compare(rows.map((row) => row.label + ", " + row.note), ["before (c), workspace web", "notes (a), workspace 1", "now (b), here"]);
    compare(Modes.aliases("!session niri:/a\n7|mail|x\nbad\n", "niri:/a"), { 7: "mail|x" });
    compare(Modes.aliases("!session niri:/old\n7|mail\n", "niri:/a"), {}, "ids of an earlier session");
    const tree = { kind: "submenu", key: null, label: "Leader", children: [{ kind: "action", key: "n", label: "Notifications", command: "n" },
      { kind: "submenu", key: "p", label: "Power", children: [{ kind: "submenu", key: "o", label: "Danger Layer (Critical)", children: [{ kind: "action", key: "r", label: "Reboot", command: "reboot" }] }] }] };
    compare(Modes.commandRows(tree, "super+e").map((row) => [row.label, row.note, row.danger].join(", ")),
      ["Notifications, super+e n, false", "Power › Danger Layer › Reboot, super+e p o r, true"]);
    compare(Modes.folderRows("  12.5 /home/me/code\n   4 /home/me\n1 /etc x\nbad\n", "/home/me").map((row) => row.label), ["~/code", "~", "/etc x"]);
    compare([Modes.amount("volume 40"), Modes.amount("vol"), Modes.amount("volume 400"), Modes.amount("40%")],
      [{ words: "volume", number: 40 }, { words: "vol", number: -1 }, { words: "volume 400", number: -1 }, { words: "", number: 40 }]);
  }

  function test_whatIsTypedRightComesFirst() {
    agentList = [session("npm run build", "needs"), session("old notes", "done")];
    open("inline", ".a old");
    compare(shown(), ["old notes", "npm run build"]);
    model.request = { name: "apps", lines: 15, search: ".a " };
    compare(shown(), ["npm run build", "old notes"], "else the order of the list");
  }

  function test_groups() {
    const items = [["a", 1], ["b", 1], ["a", 2], ["a", 3], ["b", 2]].map(([group, n]) => ({ group: group, label: group + n }));
    const matches = items.map((_, i) => ({ index: i, spans: [] }));
    compare(Modes.grouped(matches, items, 2).map((match) => match.heading + ":" + items[match.index].label), ["a:a1", ":a2", "b:b1", ":b2"]);
    matches[2].exact = true;
    compare(Modes.grouped(matches, items, 2).map((match) => items[match.index].label), ["a2"], "only close ones go when one is right");
  }

  function test_inline() {
    open("inline");
    type(".");
    compare(shown(), [".a Agents", ".e Commands", "= Calculate"]);
    type("a");
    compare([model.key, shown().length, findChild(view, "prompt").text], [".a", 3, "Agents"]);
    verify(!findChild(view, "chip").visible && !findChild(view, "strip").visible);
    compare(findChild(view, "hint").visible, true);
    type("! ap");
    compare([model.text, shown(), findChild(view, "prompt").text], [".a! ap", ["api-refactor"], "Agents · need you"]);
    compare(findChild(view, "preview").text, "Split the client\n\nWhich one?");
    keyClick(Qt.Key_1, Qt.AltModifier);
    keyClick(Qt.Key_Return);
    compare(did, ["copy api-refactor", "jump api-refactor", "closed"]);
  }

  function test_ordinaryTextIsLeftAlone() {
    open("inline");
    type(".config");
    compare([model.key, shown()], ["", [".config editor"]]);
    keyClick(Qt.Key_Return);
    compare(did, ["0 1 .config"], "exactly as without modes");
  }

  function test_chips() {
    open("chips");
    type(".a");
    compare([model.key, model.locked, model.text], [".a", "", ".a"]);
    type(" ");
    compare([model.key, model.locked, model.text, findChild(view, "input").text], [".a", ".a", "", ""]);
    verify(findChild(view, "chip").visible);
    type("doc");
    compare(shown(), ["docs"]);
    for (let i = 0; i < 3; i++) keyClick(Qt.Key_Backspace);
    compare(model.key, ".a", "still there without text");
    keyClick(Qt.Key_Backspace);
    compare([model.key, model.locked, shown().length], ["", "", 2]);
    type(".a");
    keyClick(Qt.Key_Tab);
    type(".e ");
    compare([model.locked, model.text], [".e", ""], "from one to the other");
    type("=2*4");
    compare([model.locked, model.text, shown()], ["=", "2*4", ["8"]]);
    mouseClick(findChild(view, "mode-.a"));
    compare([model.locked, model.text, shown().length], [".a", "", 3]);
  }

  function test_theListOfModes() {
    open("inline");
    mouseClick(findChild(view, "modes"));
    compare(model.key, ".");
    type(" comm");
    keyClick(Qt.Key_Return);
    compare([model.key, model.text], [".e", ".e "]);
    compare(did, []);
  }

  function test_dangerNeedsEnterTwice() {
    open("inline", ".e power");
    keyClick(Qt.Key_Return);
    compare([did, model.armed], [[], "off"]);
    type("x");
    keyClick(Qt.Key_Backspace);
    compare(model.armed, "", "typing takes it back");
    keyClick(Qt.Key_Tab);
    compare(did, [], "Tab runs nothing");
    keyClick(Qt.Key_Return);
    keyClick(Qt.Key_Return);
    compare(did, ["run off", "closed"]);
  }

  function test_nothingBeginsByAccident() {
    const after = (then) => { open("inline", ".j "); model.act("press:alt+d"); then(); return did.join(", "); };
    compare(after(() => model.act("press:alt+d")), "done a", "hit twice");
    compare(after(() => model.act("execute")), "done a", "right after another key");
    compare(after(() => { type("wat"); model.act("execute"); }), "done a, start b, closed", "who typed a name means it");
    compare(after(() => { model.act("next"); model.act("execute"); }), "done a, start b, closed", "who chose a row, too");
    compare(after(() => { wait(520); model.act("execute"); }), "done a, start a, closed", "a moment later");
  }

  function test_enterMeansTheSameRowWhenTheListChanges() {
    open("inline", ".a ");
    keyClick(Qt.Key_Down);
    compare(model.item.id, "docs");
    agentList = [session("new-one", "needs"), session("another", "needs")].concat(agentList);
    compare([model.item.id, model.selected], ["docs", 3]);
    agentList = agentList.filter((one) => one.id !== "docs");
    keyClick(Qt.Key_Up);
    verify(model.item !== undefined);
  }

  function test_nothingThere() {
    agentList = [];
    open("inline", ".a ");
    compare(findChild(view, "empty").text, "No AI sessions");
    keyClick(Qt.Key_Return);
    compare(did, [], "and Enter does nothing");
    agentList = [session("one", "done")];
    type("zzzz");
    compare(findChild(view, "empty").text, "No match");
  }
}
