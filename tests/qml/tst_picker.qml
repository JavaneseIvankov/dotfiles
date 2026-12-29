import QtQuick
import QtTest
import qs.components
import qs.modules.picker
import "../../quickshell/utils/Match.js" as Match
import "../../quickshell/utils/PickerKeys.js" as PickerKeys
import "../../quickshell/utils/ShellConfig.js" as ShellConfig

TestCase {
  id: test
  name: "Picker"
  width: 1200
  height: 700
  visible: true
  when: windowShown

  property var did: []

  PickerModel {
    id: model
    onPicked: (code, index, text) => test.did.push([code, index, text].join(" "))
    onCancelled: test.did.push("cancelled")
    onForgotten: (index) => test.did.push("forget " + index)
    onOpens: (what) => test.did.push("open " + what)
  }

  PickerView {
    id: view
    anchors.fill: parent
    model: model
  }

  function open(labels, options) {
    model.items = labels.map((label) => typeof label === "string" ? { label: label, icon: "" } : label);
    model.request = Object.assign({ name: "test" }, options);
    view.forceActiveFocus();
    findChild(view, "input").forceActiveFocus();
    waitForRendering(view);
    did = [];
  }

  function shown() {
    return model.matches.map((match) => model.items[match.index].label);
  }

  function find(labels, query, counts) {
    const items = labels.map((label, i) => ({ label: label, count: counts ? counts[i] : 0 }));
    return Match.filter(items, query, false).map((match) => labels[match.index]);
  }

  function init() {
    model.request = null;
    model.keys = ShellConfig.KEYS;
    model.only = null;
  }

  function test_superPressedAgain() {
    open(["alpha", "beta", "gamma"]);
    keyPress(Qt.Key_Meta); // it was not held any more
    keyClick(Qt.Key_J, Qt.MetaModifier);
    keyClick(Qt.Key_J, Qt.MetaModifier);
    keyClick(Qt.Key_K, Qt.MetaModifier);
    compare(model.selected, 1);
    for (const key of [Qt.Key_H, Qt.Key_2, Qt.Key_F, Qt.Key_Return, Qt.Key_Tab]) keyClick(key, Qt.MetaModifier);
    compare(did, [], "nothing at all, also not to the window below");
    compare(model.text, "");
    compare(model.selected, 1);
    keyClick(Qt.Key_T, Qt.MetaModifier);
    keyClick(Qt.Key_A, Qt.MetaModifier | Qt.ShiftModifier);
    compare(did, ["open focus", "open system"]);
    keyRelease(Qt.Key_Meta);
    keyClick(Qt.Key_B);
    compare(model.text, "b", "typing goes on");
  }

  // The panel opens before its rows are known.
  function test_rowsComeLater() {
    open([], { name: "switch", rows: 6, due: true });
    compare(view.rows, 6, "as large as it was last time");
    compare(findChild(view, "empty").visible, false, "not empty, only early");
    keyClick(Qt.Key_B); keyClick(Qt.Key_E); keyClick(Qt.Key_Return);
    compare(did, []);
    model.items = [{ label: "alpha", icon: "" }, { label: "beta", icon: "" }];
    model.request = { name: "switch" };
    compare(model.text, "be", "what was typed stays");
    tryCompare(test, "did", ["0 1 be"]);

    open([], { name: "switch", rows: 1, due: true });
    keyClick(Qt.Key_Return); keyClick(Qt.Key_Down);
    model.items = [{ label: "alpha", icon: "" }, { label: "beta", icon: "" }];
    model.request = { name: "switch" };
    wait(20);
    compare(did, [], "Enter alone does not choose what nobody has seen");
    compare(model.selected, 0);
    model.request = { name: "switch" };
    compare(model.text, "", "the question after it starts empty");

    open([], { name: "switch", rows: 1, due: true });
    keyClick(Qt.Key_A); keyClick(Qt.Key_Return);
    model.request = { name: "apps" };
    wait(20);
    compare(did, [], "something else took its place");
    open([], { name: "switch", rows: 1, due: true });
    keyClick(Qt.Key_Escape);
    compare(did, ["cancelled"]);
  }

  function test_order() {
    compare(find(["Firefox", "Foot"], "oo"), ["Foot"]);
    compare(find(["b", "a", "c"], "", [1, 5, 1]), ["a", "b", "c"], "most used first, else as given");
    compare(find(["Notcode", "VS Code", "Code"], "code"), ["Code", "VS Code", "Notcode"], "start of a word, then earlier");
    compare(find(["Code B", "Code A"], "code", [1, 9]), ["Code A", "Code B"], "then the most used");
    compare(find(["Terminal emulator", "Terminal"], "term"), ["Terminal", "Terminal emulator"], "then the shorter name");
    compare(find(["Firefox", "Fire station"], "fire fox"), ["Firefox"], "every word has to match");
  }

  function test_oneMistake() {
    compare(find(["Firefox", "Files"], "firfox"), ["Firefox"]);
    compare(find(["Firefox"], "fierfox"), [], "two are too many");
    compare(find(["Files"], "fx"), [], "and short words have to be right");
    compare(find(["Thundar one", "The thunder"], "thunder"), ["The thunder", "Thundar one"], "exact ones first");
  }

  function test_otherNames() {
    const items = [{ label: "Loupe", others: ["org.gnome.loupe", "image viewer"], count: 9 }, { label: "Image Tool", others: [], count: 0 }];
    compare(Match.filter(items, "image", false).map((m) => m.index), [1, 0], "a match in the name comes first");
    compare(Match.filter(items, "viewer", false).map((m) => m.index), [0]);
  }

  function test_keepsOrder() {
    open(["zoom a", "a"], { keepOrder: true });
    model.text = "a";
    compare(shown(), ["zoom a", "a"]);
  }

  function test_markup() {
    compare(Match.markup("a<b (x)", [{ start: 0, length: 1 }], "red", "grey"), '<font color="red"><b><u>a</u></b></font>&lt;b<font color="grey">&nbsp;(x)</font>');
    compare(Match.markup("ab (cd)", [{ start: 1, length: 3 }], "red", "grey"), 'a<font color="red"><b><u>b&nbsp;(</u></b></font><font color="grey">cd)</font>');
  }

  function test_keys() {
    compare(PickerKeys.action(Qt.Key_Return, Qt.ShiftModifier), "execute-input");
    compare([PickerKeys.action(Qt.Key_S, Qt.ControlModifier), PickerKeys.action(Qt.Key_Tab, 0)], ["save", "next-wrap"], "neither runs anything");
    const deeper = (key, modifiers, atEnd) => PickerKeys.action(key, modifiers, atEnd, ["right", "left", "+"], !atEnd);
    compare([deeper(Qt.Key_Right, 0, true), deeper(Qt.Key_Left, 0, false), deeper(Qt.Key_Right, 0, false), deeper(Qt.Key_Left, 0, true), deeper(Qt.Key_Right, Qt.ControlModifier, true)], ["press:right", "press:left", "", "", "right-word"], "inside the text an arrow moves in it");
    compare([deeper(Qt.Key_Plus, Qt.ShiftModifier, true), PickerKeys.action(Qt.Key_Plus, Qt.ShiftModifier, true, [])], ["press:+", ""]);
    compare(PickerKeys.action(Qt.Key_Backtab, Qt.ShiftModifier), "previous-wrap");
    compare(["next", "delete-left", "next-wrap"].map(PickerKeys.repeats), [true, true, true], "held");
    compare(["press:alt+d", "execute", "custom-1", "cancel", "forget", "save"].map(PickerKeys.repeats), [false, false, false, false, false, false], "the next row takes the place of this one");
    compare(PickerKeys.action(Qt.Key_A, 0), "");
    compare(PickerKeys.action(Qt.Key_D, Qt.AltModifier), "delete-right-word");
    compare(PickerKeys.action(Qt.Key_D, Qt.AltModifier, true, ["alt+d"]), "press:alt+d", "what a row can do comes before editing");
    compare(PickerKeys.action(Qt.Key_Q, Qt.AltModifier), "nothing", "and is not typed");
    compare(PickerKeys.action(Qt.Key_K, Qt.ControlModifier, false), "delete-after", "as in fuzzel");
    compare(PickerKeys.edit("one two  ", 9, "delete-left-word"), { text: "one ", cursor: 4 });
    compare(PickerKeys.edit("one two", 0, "delete-right-word"), { text: " two", cursor: 0 });
    compare(PickerKeys.edit("one", 1, "delete-before"), { text: "ne", cursor: 0 });
  }

  function test_titles() {
    const title = (request) => PickerKeys.title(request);
    compare(title({ name: "apps", lines: 15 }), "Apps");
    compare(title({ name: "switch", prompt: "SWITCH: " }), "Windows");
    compare(title({ name: "theme", prompt: "THEME:" }), "Theme");
    compare(title({ name: "switch", prompt: "RENAME: ", lines: 0 }), "Rename");
    compare(title({ name: "cliphist", placeholder: "Search clipboard..." }), "Clipboard");
    compare(title({ name: "cliphist", placeholder: "Delete history?" }), "Delete history?");
    compare(title({ name: "pkill", prompt: "bash (4321) will be killed, are you sure?" }), "bash (4321) will be killed, are you sure?");
    compare(title(null), "");
  }

  function test_typeAndPick() {
    open(["alpha", "beta", "gamma"]);
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Down);
    keyClick(Qt.Key_Down);
    compare(model.selected, 2, "stops at the last");
    keyClick(Qt.Key_B);
    compare([model.text, model.selected], ["b", 0]);
    keyClick(Qt.Key_Return);
    compare(did, ["0 1 b"]);
    keyClick(Qt.Key_W, Qt.ControlModifier);
    compare(model.text, "");
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_Backtab);
    keyClick(Qt.Key_Backtab);
    compare(model.selected, 2, "Tab goes round");
    keyClick(Qt.Key_Escape);
    compare(did[1], "cancelled");
  }

  function test_namedKeys() {
    open(["alpha", "beta"], { name: "cliphist", index: true });
    keyClick(Qt.Key_X, Qt.MetaModifier);
    keyClick(Qt.Key_X, Qt.MetaModifier | Qt.ShiftModifier);
    for (const key of [Qt.Key_F, Qt.Key_0, Qt.Key_Y]) keyClick(key, Qt.MetaModifier);
    for (const key of [Qt.Key_W, Qt.Key_0]) keyClick(key, Qt.AltModifier);
    compare([did, model.text], [["10 0 ", "19 0 "], ""], "delete, clear all, and nothing");
    compare(["1", "10"].map((code) => findChild(view, "button-custom-" + code).again), [false, true], "Super is said once");
    model.keys = Object.assign({}, model.keys, { remove: "ctrl+d" });
    keyClick(Qt.Key_X, Qt.MetaModifier);
    keyClick(Qt.Key_D, Qt.ControlModifier);
    waitForRendering(view); // the buttons have moved
    mouseClick(findChild(view, "button-custom-1"));
    compare(did.slice(2), ["10 0 ", "10 0 "], "a key of one's own");
  }

  function test_ctrlJAndK() {
    open(["alpha", "beta", "gamma"]);
    keyClick(Qt.Key_J, Qt.ControlModifier);
    keyClick(Qt.Key_J, Qt.ControlModifier);
    keyClick(Qt.Key_K, Qt.ControlModifier);
    compare([model.selected, model.text], [1, ""]);
    keyClick(Qt.Key_J);
    keyClick(Qt.Key_K);
    compare(model.text, "jk", "without ctrl they are typed");
    keyClick(Qt.Key_Left);
    keyClick(Qt.Key_K, Qt.ControlModifier);
    compare(model.text, "j", "there is something to delete");
  }

  function test_typedText() {
    open(["alpha"]);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_Return);
    compare(did, ["0 -1 x"], "nothing matches: what was typed");
    open(["alpha"]);
    keyClick(Qt.Key_A);
    keyClick(Qt.Key_Return, Qt.ShiftModifier);
    compare(did, ["0 -1 a"]);
    open([]);
    keyClick(Qt.Key_Return);
    compare(did, [], "nothing at all does nothing");
    open([], { lines: 0, search: "old name" });
    compare(findChild(view, "input").text, "old name");
    mouseClick(findChild(view, "button-execute"));
    compare(did, ["0 -1 old name"]);
  }

  // Moving on and saving run nothing: not the only row that is left, and not what was typed.
  function test_tabAndSaveRunNothing() {
    open(["alpha", "beta"], { name: "apps" });
    keyClick(Qt.Key_B);
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_S, Qt.ControlModifier);
    compare([did, model.selected, model.text], [[], 0, "b"]);
    keyClick(Qt.Key_X);
    keyClick(Qt.Key_Tab);
    keyClick(Qt.Key_S, Qt.ControlModifier);
    compare([did, model.text], [[], "bx"]);
    keyClick(Qt.Key_Return, Qt.ShiftModifier);
    compare(did, ["0 -1 bx"], "its own key still does");
    open([], { lines: 0, search: "new name" });
    keyClick(Qt.Key_S, Qt.ControlModifier);
    compare(did, ["0 -1 new name"], "what is only written is saved");
  }

  function test_nothingFound() {
    open(["alpha"], { name: "apps", lines: 15 });
    verify(!findChild(view, "empty").visible);
    keyClick(Qt.Key_X);
    compare(findChild(view, "empty").text, "No match. Enter runs “x” as a command");
    verify(!findChild(view, "button-forget").enabled && findChild(view, "button-execute-input").enabled);
    open(["Yes", "No"], { placeholder: "Delete history?", lines: 2 });
    compare(findChild(view, "prompt").text, "Delete history?");
  }

  function test_questionsAreNotCut() {
    open(["Yes", "No"], { lines: 2, prompt: "telegram-deskto (1234567) will be killed, are you sure?" });
    verify(!findChild(view, "prompt").truncated);
    verify(findChild(view, "input").width > 20);
  }

  function test_letterForWhatCannotBeShown() {
    view.iconSource = () => "file:///nonexistent.svg";
    ignoreWarning(/Cannot open/);
    open([{ label: "obsidian", icon: "x" }]);
    tryCompare(findChild(view, "letter"), "visible", true);
    compare(findChild(view, "letter").text, "O");
    view.iconSource = () => "";
  }

  function test_mouse() {
    open(Array.from({ length: 40 }, (_, i) => "row " + i), { name: "cliphist", index: true });
    const list = findChild(view, "list");
    compare(list.height, 15 * Tokens.rowHeight);
    const lit = () => Array.from({ length: 40 }, (_, i) => i).filter((i) => list.itemAtIndex(i)?.children[1].hovered).join();
    mouseMove(list, 50, 100);
    compare([model.selected, lit()], [0, ""], "the pointer was already there");
    mouseMove(list, 52, 100);
    compare([model.selected, lit()], [0, "2"], "on its way it chooses nothing, and only shows where a click would go");
    mouseWheel(list, 50, 100, 0, -120);
    compare([model.selected, list.contentY, lit()], [0, 3 * Tokens.rowHeight, "5"], "the wheel only looks around");
    mouseClick(list, 50, 15);
    compare(did, ["0 3 "]);
    mouseClick(findChild(view, "button-custom-1"));
    compare(did[1], "10 3 ");
    mouseClick(list, 50, 60, Qt.RightButton);
    compare([model.selected, did.length], [4, 2], "the right button chooses, and does nothing yet");
    mouseClick(list, 50, 60, Qt.RightButton);
    compare(model.selected, 4, "one is always chosen here");
    mouseClick(findChild(view, "button-custom-1"));
    compare(did[2], "10 4 ", "and the button is about that one");
    mouseClick(view, 20, 650);
    mouseClick(findChild(view, "prompt"), 5, 5, Qt.RightButton);
    compare(did.slice(3), ["cancelled", "cancelled"], "beside the rows it closes the panel");
  }

  function test_rowOutOfSight() {
    open(Array.from({ length: 40 }, (_, i) => "row " + i), { name: "cliphist", index: true });
    const list = findChild(view, "list"), away = () => { list.contentY = 0; mouseWheel(list, 50, 100, 0, -240); compare(list.contentY, 6 * Tokens.rowHeight); };
    keyClick(Qt.Key_Down);
    keyPress(Qt.Key_Meta); // it was not held any more
    away();
    keyClick(Qt.Key_X, Qt.MetaModifier);
    compare([did.length, model.selected, list.contentY], [0, 1, Tokens.rowHeight], "first it is shown which one it is about");
    keyClick(Qt.Key_X, Qt.MetaModifier);
    compare(did, ["10 1 "]);
    away();
    keyClick(Qt.Key_Return);
    compare(did.length, 1, "the same for Enter");
    keyClick(Qt.Key_Return);
    compare(did[1], "0 1 ");
    away();
    mouseClick(findChild(view, "button-custom-1"));
    compare(did.length, 2, "and for the buttons");
    mouseClick(findChild(view, "button-custom-10"));
    compare(did[2], "19 1 ", "but not for what is about all of them");
    away();
    keyClick(Qt.Key_Down);
    compare([model.selected, list.contentY], [2, 2 * Tokens.rowHeight], "moving goes on from where it was");
    away();
    keyClick(Qt.Key_R);
    compare(list.contentY, 0, "typing starts at the top");
  }

  function test_aThoughtIsNotLost() {
    const field = findChild(view, "input"), park = () => open([], { name: "park", lines: 0 });
    const write = (word) => Array.from(word).forEach((letter) => keyClick(letter));
    park();
    write("milk");
    open(["alpha"], { name: "apps" });
    compare([model.text, field.text], ["", ""], "it is not in the way of what took its place");
    keyClick(Qt.Key_Return);
    compare(did, ["0 0 "]);
    model.request = null;
    park();
    compare([model.text, field.text, field.cursorPosition, field.selectedText], ["milk", "milk", 4, ""], "and typing goes on after it");
    write("y");
    mouseClick(view, 20, 650);
    compare(did, ["cancelled"], "a click beside it");
    model.request = null;
    park();
    compare(field.text, "milky");
    keyClick(Qt.Key_Return);
    compare(did, ["0 -1 milky"]);
    model.request = null;
    park();
    compare(field.text, "", "Enter ends it");
    write("no");
    keyClick(Qt.Key_Escape);
    model.request = null;
    park();
    compare(field.text, "", "and so does Esc");
    write("a");
    model.request = null;
    open([], { name: "switch", lines: 0, search: "old name" });
    compare(field.text, "old name", "only for a thought");
    keyClick(Qt.Key_Escape);
    model.request = null;
    // In a mode Enter is an action of it (services/Modes.qml, `park`).
    const kept = [];
    model.only = { name: "Park", keepOrder: true, filters: {}, search: () => "",
      actions: () => [{ key: "enter", label: "keep", run: () => kept.push(model.query) }] };
    open([{ id: "park", label: "Keep it" }], { name: "park", lines: 15 });
    compare(field.text, "a");
    keyClick(Qt.Key_Return);
    model.request = null;
    park();
    compare([kept.join(), field.text], ["a", ""], "what was kept does not come back");
    model.only = null;
    keyClick(Qt.Key_Escape);
  }

  function test_quickEnough() {
    const items = Array.from({ length: 800 }, (_, i) => ({ label: `${i} some text copied from somewhere, about a hundred characters long, as the clipboard keeps it ${i * 7}` }));
    const start = Date.now();
    Match.filter(items, "clipbaord keeps", false);
    verify(Date.now() - start < 400, `${Date.now() - start} ms`); // about 130 here, and this is the slowest kind
  }
}
