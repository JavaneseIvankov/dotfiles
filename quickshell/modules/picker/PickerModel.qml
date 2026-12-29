import QtQuick
import qs.utils as Utils

// A list to choose from: what was typed, what matches, and which row is selected.
// `request` says what is asked; null while nothing is open.
QtObject {
  id: root

  property var request: null
  property var items: []
  property string text: ""
  property int selected: 0
  // Whether typing reaches the list; its window tells.
  property bool keyboard: false

  property var keys: Utils.ShellConfig.KEYS // what each action is called and its key
  property var only: null // this mode without any prefix: the whole list is one
  // What a prefix can switch to (services/Modes.qml); without any this is a plain list.
  property var modes: []
  property bool chips: false // a finished prefix leaves the text and becomes a label
  property string locked: "" // that prefix
  readonly property var scope: modes.length ? Utils.Modes.parse(text, modes, locked) : { key: "", filter: "", query: text }
  readonly property string key: scope.key
  readonly property string filter: scope.filter
  readonly property string query: scope.query
  readonly property var mode: only ? only : key ? Utils.Modes.find(modes, key) : null
  readonly property var reading: mode?.reads ? mode.reading(query) : []
  // Which letters of the text were understood as something: [[from, to]].
  readonly property var marks: mode?.reads ? mode.marks(query).map((mark) => mark.map((place) => place + text.length - query.length)) : []
  // What was opened from a row and goes back to it: { label, question, list, from }.
  readonly property var step: mode?.step ?? null
  property var struck: null // { key, at, once } of what was done just now, until something is typed or chosen
  // Whether the row was chosen: moved to, pointed at or typed. The first one is selected by
  // itself, for Enter.
  property bool meant: false
  property string armed: "" // the row a key has to be pressed on once more
  property var arming: null // that action
  readonly property string again: armed && arming ? `${arming.key} again to ${arming.sure || "do it"}` : ""

  readonly property bool blank: query.trim() === ""
  readonly property string page: mode?.page?.(query) ?? ""
  // Then Enter has nothing to do, and the keys are about what stands above the list.
  readonly property bool loose: blank && !!mode?.unpicked
  onLooseChanged: {
    if (loose) selected = -1;
    else if (selected < 0 && matches.length) selected = 0;
    // What ran is over, and its keys are about the chosen row now: that was not meant by them.
    if (blank) meant = false;
  }

  readonly property int lines: request ? blank && mode?.few || (request.lines ?? 15) : 0
  readonly property var matches: {
    if (!request) return [];
    if (!mode) return Utils.Match.filter(items, text, !!request.keepOrder);
    const found = Utils.Match.filter(items, mode.search(query), mode.keepOrder);
    return mode.most ? Utils.Modes.grouped(found, items, mode.most) : mode.keepOrder ? Utils.Modes.exactFirst(found) : found;
  }
  readonly property var item: matches.length ? items[matches[selected]?.index] : undefined
  readonly property var actions: mode ? mode.actions(item, query) : []
  // What runs stays in sight while something is typed, because its keys go on.
  readonly property var day: {
    const all = mode?.day ?? null;
    return !all || blank ? all : all.now && !page ? Object.assign({ brief: true }, all) : null;
  }
  readonly property var foot: blank ? mode?.foot ?? null : null
  function said(found) { return found.filter((one) => !one.unsaid).map((one) => ({ key: one.shown ?? one.key, label: one.label, action: `press:${one.key}`, always: !!one.always, off: !!one.off })); }
  readonly property var above: day ? said(actions.filter((one) => one.above)) : []
  readonly property var buttons: mode ? said(actions.filter((one) => !one.above || !day)) : Utils.PickerKeys.buttons(request, keys)
  // Where things are edited its key never opens the leader menu, also when this one cannot be:
  // what is typed next would choose something there.
  readonly property bool editing: !!step || !!mode?.reads || request?.name === "switch" && !request.index
  readonly property var taken: (mode ? actions : buttons).map((one) => one.key).concat(editing ? [keys.edit] : [])

  // `index` is -1 when it is the typed text that counts.
  signal picked(int code, int index, string text)
  signal cancelled()
  signal forgotten(int index)
  signal textReplaced(string text)
  signal asked(string what) // the click on `foot`
  signal opens(string what) // another panel, with its shortcut

  // The panel can be there before its rows are ("due", services/MenuRequests.qml). What
  // is typed until then stays, and Enter after it waits for them.
  property bool late: false // they should have come by now
  property string dueName: "" // the one that waits
  readonly property bool due: dueName !== ""
  property string early: ""
  signal began()

  // A thought that is being parked. Another panel in its place, or a click beside it, must not
  // lose it: only Enter and Esc end it.
  property string draft: ""
  function endDraft() { if (request?.name === "park") draft = ""; }

  onRequestChanged: {
    const came = due && request?.name === dueName && !request.due;
    dueName = request?.due ? request.name : "";
    if (!came) {
      reset();
      return;
    }
    if (!text && request.search) textReplaced(request.search);
    if (early) Qt.callLater(finishEarly);
  }

  function reset() {
    early = "";
    held = { text: "", id: "" };
    struck = null;
    selected = loose ? -1 : 0;
    meant = false;
    locked = "";
    text = request?.search || (request?.name === "park" ? draft : "");
    began();
  }

  function finishEarly() {
    const action = early;
    early = "";
    if (action) act(action);
  }

  onKeyChanged: {
    selected = loose ? -1 : 0;
    meant = false;
  }
  onBlankChanged: meant = false
  onTextChanged: {
    armed = "";
    struck = null;
    if (request?.name === "park") draft = text;
    if (chips && modes.length) lock(Utils.Modes.finished(text, modes));
    if (mode?.selectFirstOnEdit) {
      meant = false;
      selected = loose ? -1 : 0;
    }
  }

  // Out of the text and into the label.
  function lock(prefix) {
    if (!prefix) return;
    const left = Utils.Modes.parse(text, modes, "").query;
    locked = prefix;
    textReplaced(left);
  }

  // fuzzel keeps the place in the list, not the entry, while typing. The rows of a mode
  // also change by themselves, and then Enter has to mean the same one as before.
  property var held: ({ text: "", id: "" })
  onMatchesChanged: {
    const same = mode && held.id && held.text === text ? matches.findIndex((match) => items[match.index]?.id === held.id) : -1;
    if (mode?.selectFirstOnEdit && !meant) selected = loose ? -1 : 0;
    else selected = same >= 0 ? same : loose && !held.id ? -1 : Math.max(0, Math.min(selected, matches.length - 1));
    hold();
  }
  onSelectedChanged: {
    if (selected < 0) meant = false;
    hold();
  }

  function hold() {
    held = { text: text, id: items[matches[selected]?.index]?.id ?? "" }; // `item` may still be the one before
    if (armed !== held.id) armed = "";
  }

  // Does what `key` stands for in this mode.
  function press(key) {
    const action = actions.find((one) => one.key === key);
    const row = item;
    if (!action || action.off || !row && !action.always) return;
    if (action.type) {
      textReplaced(action.type(row));
      return;
    }
    if (action.back) return leaveStep();
    if (action.step) {
      const from = { text: query, id: row?.id ?? "", at: selected, step: step }, next = action.step(row);
      mode.step = Object.assign({ from: from }, next);
      retype(next.text ?? "");
      select(0, false);
      return;
    }
    // The next row takes the place of what is gone, so a key that was hit twice is not about
    // that. And nothing begins `afresh` by a key that came right after another one.
    if (struck && Date.now() - struck.at < 500 && (action.afresh || action.once && struck.once && struck.key === key)) return;
    if (row && (row.danger || action.sure && blank && !meant) && !(armed === row.id && arming.key === key)) {
      arming = action;
      armed = row.id;
      struck = { key: key, at: Date.now(), once: !!action.once };
      return;
    }
    const says = action.says ? action.says(row) : null, words = query; // also when the row goes
    action.run(row);
    const inside = step !== null, closes = !action.stay && (!inside || !!step.list);
    if (inside && (step.list || !action.stay)) back(action.shows?.(row), says);
    else if (says !== null && action.shows) show(says, action.shows(row), selected);
    else if (says !== null) retype(says);
    if (closes) {
      endDraft();
      cancelled();
    }
    if (row && action.sure && (says ?? words) === words) meant = true; // on with the next one
    struck = { key: key, at: Date.now(), once: !!action.once };
  }

  // The prefix stays.
  function retype(words) {
    textReplaced(text.slice(0, text.length - query.length) + words);
  }

  // To the row it was opened from, or the one that has come of it, however deep it was.
  function back(id, words) {
    let from = step.from;
    while (from.step) from = from.step.from;
    mode.step = null;
    show(words ?? from.text, id || from.id, (words ?? from.text) === from.text ? from.at : -1);
  }

  // Only one step.
  function leaveStep() {
    const from = step.from;
    mode.step = from.step ?? null;
    show(from.text, from.id, from.at);
  }

  // As if that was typed, and this row chosen, or when it is gone what has its `place`.
  function show(words, id, place) {
    retype(words);
    const at = matches.findIndex((match) => items[match.index]?.id === id);
    const chosen = at >= 0 || place >= 0;
    if (chosen || !loose) select(at >= 0 ? at : Math.max(0, place ?? 0), false);
    else selected = -1;
    if (!chosen) meant = false;
  }

  // The same keys as elsewhere, for whatever the mode does with them.
  function actInMode(action) {
    if (action.startsWith("press:")) press(action.slice(6));
    else if (action === "execute") press("enter");
    else if (action === "execute-input" || action === "save") press("ctrl+s");
    else if (action === "next-wrap") {
      if (key === "." ) press("enter");
      else if (chips && !locked) lock(key + filter);
      else select(selected + 1, true);
    } else if (!/^(insert-selected|forget|custom-\d+)$/.test(action)) return false;
    return true;
  }

  // Backspace before the first letter takes the label away.
  function leave() {
    if (!locked) return false;
    locked = "";
    return true;
  }

  function select(row, wrap) {
    struck = null;
    if (!matches.length) return;
    meant = true;
    const last = matches.length - 1;
    selected = wrap && selected >= 0 ? (row + matches.length) % matches.length : Math.max(0, Math.min(last, row));
  }

  // With the right button of the mouse: chosen, and nothing done yet. Where the panel opens
  // with none, once more lets go of it.
  function choose(row) {
    if (loose && row === selected) selected = -1;
    else select(row, false);
  }

  // Whether `action` does something to the chosen row, so that you have to see which it is.
  function touches(action) {
    if (selected < 0 || !item || due) return false;
    const key = action === "execute" ? "enter" : action.startsWith("press:") ? action.slice(6) : "";
    if (mode && key) return actions.some((one) => one.key === key && !one.always && !one.off);
    const plain = !mode && action.startsWith("press:") ? buttons.find((one) => one.key === key)?.action ?? "" : action;
    return !mode && /^(execute|insert-selected|forget|custom-[1-9])$/.test(plain); // custom-10 is about all of them
  }

  function pick(code, typed) {
    endDraft();
    picked(code, typed || !matches.length ? -1 : matches[selected].index, text);
  }

  // True when the action was one for the list; the others edit the text.
  function act(action) {
    if (!request) return false;
    if (step && action === "cancel") {
      leaveStep();
      return true;
    }
    if (page && action === "cancel") {
      retype("");
      return true;
    }
    if (due && action !== "cancel") {
      if (action === "execute" && text !== "") early = action;
      return Utils.PickerKeys.edit("", 0, action) === null;
    }
    if (mode && actInMode(action)) return true;
    if (action.startsWith("press:")) return act(buttons.find((one) => one.key === action.slice(6))?.action ?? "nothing");
    const custom = /^custom-(\d+)$/.exec(action);
    if (custom) {
      pick(9 + Number(custom[1]), false);
      return true;
    }
    switch (action) {
    case "cancel":
      endDraft();
      cancelled();
      break;
    case "execute": if (text !== "" || matches.length) pick(0, false); break;
    case "next-wrap": select(selected + 1, true); break;
    case "execute-input": pick(0, true); break;
    case "save": if (request.lines === 0) pick(0, true); break; // elsewhere there is nothing to save
    case "insert-selected": if (item) textReplaced(item.label); break;
    case "forget": if (item) forgotten(matches[selected].index); break;
    case "next": select(selected + 1, false); break;
    // Up from the first row lets go of it again, where the panel opens with none.
    case "previous":
      if (loose && selected <= 0) selected = -1;
      else select(selected - 1, false);
      break;
    case "previous-wrap": select(selected - 1, true); break;
    case "next-page": select(selected + Math.max(1, lines), false); break;
    case "previous-page": select(selected - Math.max(1, lines), false); break;
    case "first": select(0, false); break;
    case "last": select(matches.length - 1, false); break;
    default: return false;
    }
    return true;
  }
}
