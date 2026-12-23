.pragma library

// What a tray icon's menu looks like as rows below it, and what the icon is called.

// An underscore marks the letter to underline.
function plain(text) {
  return String(text || "").replace(/_(.)/g, "$1").trim();
}

// Many menus begin with a line that cannot be chosen and says what this is, or how it is.
function heading(entries) {
  var first = (entries || [])[0];
  return first && !first.isSeparator && !first.enabled ? plain(first.text) : "";
}

// Some apps give names only a program understands: "tray_linux_release".
function technical(name) {
  return !name || /^[\w.-]*_[\w.-]*$/.test(name) || /^(sys)?tray\b|^tray-icon/i.test(name);
}

function name(tooltip, title, id, first) {
  var named = [tooltip, title].filter(function (one) { return !technical(one); })[0];
  return named || first || title || tooltip || id;
}

// "● ready" is how it is, and belongs beside the name.
function status(first) {
  var found = /^[●•○◉◌⬤]\s*(.{1,24})$/.exec(first || "");
  return found ? found[1] : "";
}

// levels[0]: the entries of the menu, levels[n]: those of the opened entry path[n - 1].
// Rows: { id, entry, level, apart }; `apart` after a separator. An id is made of the text,
// not of the place: menus change while they are open, and Enter must not hit another one.
function rows(levels, path, skip, level) {
  var out = [], apart = false, seen = {}, at = level || 0;
  (levels[at] || []).forEach(function (entry, i) {
    if (entry.isSeparator) {
      apart = out.length > 0;
      return;
    }
    var text = plain(entry.text);
    if (at === 0 && i === 0 && skip && text === skip) return; // said beside the icon already
    seen[text] = (seen[text] || 0) + 1;
    out.push({ id: "entry:" + at + ":" + text + (seen[text] > 1 ? "#" + seen[text] : ""), entry: entry, level: at, apart: apart });
    apart = false;
    if (path[at] === entry) out = out.concat(rows(levels, path, "", at + 1));
  });
  return out;
}
