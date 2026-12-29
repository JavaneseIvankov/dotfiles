import QtQuick

// One thing to search. `rows` is only asked while the mode is in use, and again when
// what it reads changes. A row: { id, label } and maybe icon, mark, note, others
// (also searched), `searched` (only this part of the label is), count (more is higher), preview, danger (needs Enter twice), typed
// (it is the text itself, so nothing in it was found).
// An action: { key, label, run(row) }, where the key is one of Config.keys, or "right" and "left"
// for into the row and out of it (also Super+L and Super+H), and maybe `shown` (how that is said),
// `stay` (the list or edit remains), `once` (its row goes: hit twice it is not about the next one),
// `sure` (what it does, as a verb: on a row that nobody chose it is asked for once more),
// `afresh` (something begins: not by a key right after another one) or `type(row)`, new text instead of something to do;
// `says(row)`, what is typed after it, without the prefix, and `shows(row)`, which row is
// chosen then, also after a step; `step(row)`, something to change or to answer first: { label, text,
// question, list (of more things to do: they are done as from the list before) }, and what the mode
// needs; `back`, out of that again; `off` when it cannot be done now, `unsaid` when no
// button should tell about it; `above` when it is about what stands above the list.
QtObject {
  property string key
  property string name
  property string about // for the list of modes
  property string hint // what to type, once in it
  property string empty: "Nothing here"
  property var filters: ({}) // one more character after the prefix: { "!": "waiting" }
  property bool keepOrder: false
  property bool asks: false // its rows depend on what is typed
  property int most: 0 // of each group, where rows have one
  property string borrows: "" // this menu of fuzzel-utils
  property bool reads: false // it understands words in the text: `marks` which, `reading` how
  property string help: "" // what those can be, while there is no text
  property bool warns: false // that is something you should know instead
  property var day: null // what stands above the list while nothing is typed: { log, at, length, now }
  property var foot: null // and below it: { text, key, asks }
  property bool selectFirstOnEdit: false // typing takes you back to the first row
  property bool unpicked: false // no row is chosen until you move to one, or type
  property int few: 0 // so many rows at once while nothing is typed; the others by going down
  property var step: null // the step that is open; Esc and every action in it go back to the list
  function reading(query) { return []; }
  function marks(query) { return []; }
  function page(query) { return ""; } // the name of the list this opened, with a way back
  function opened() {}
  function rows(filter, query) { return []; }
  function search(query) { return query; }
  function actions(row, query) { return []; }
}
