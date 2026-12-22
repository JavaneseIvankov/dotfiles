import QtQuick
import qs.utils 1.0 as Utils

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

  readonly property int lines: request ? (request.lines ?? 15) : 0
  readonly property var matches: request ? Utils.Match.filter(items, text, !!request.keepOrder) : []
  readonly property var item: matches.length ? items[matches[selected]?.index] : undefined
  readonly property var buttons: Utils.PickerKeys.buttons(request)

  // `index` is -1 when it is the typed text that counts.
  signal picked(int code, int index, string text)
  signal cancelled()
  signal forgotten(int index)
  signal textReplaced(string text)

  onRequestChanged: {
    selected = 0;
    text = request ? request.search || "" : "";
  }

  // fuzzel keeps the place in the list, not the entry, while typing.
  onMatchesChanged: selected = Math.max(0, Math.min(selected, matches.length - 1))

  function select(row, wrap) {
    if (!matches.length) return;
    const last = matches.length - 1;
    selected = wrap ? (row + matches.length) % matches.length : Math.max(0, Math.min(last, row));
  }

  function pick(code, typed) {
    picked(code, typed || !matches.length ? -1 : matches[selected].index, text);
  }

  // True when the action was one for the list; the others edit the text.
  function act(action) {
    if (!request) return false;
    const custom = /^custom-(\d+)$/.exec(action);
    if (custom) {
      pick(9 + Number(custom[1]), false);
      return true;
    }
    switch (action) {
    case "cancel": cancelled(); break;
    case "execute": if (text !== "" || matches.length) pick(0, false); break;
    case "execute-or-next": if (matches.length === 1) pick(0, false); else select(selected + 1, true); break;
    case "execute-input": pick(0, true); break;
    case "insert-selected": if (item) textReplaced(item.label); break;
    case "forget": if (item) forgotten(matches[selected].index); break;
    case "next": select(selected + 1, false); break;
    case "previous": select(selected - 1, false); break;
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
