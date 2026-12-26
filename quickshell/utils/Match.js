.pragma library

// Searching a list the way fuzzel 1.14 does with match-mode=fuzzy: every word has to
// be found, one typing mistake is forgiven in words of three letters or more, and
// what was picked most often wins between equally good matches.
// Ported from fuzzel's match.c; tests/qml/tst_picker.qml pins the order.

var MIN_LENGTH = 3;
var MAX_LENGTH_DIFFERENCE = 2;
var MAX_DISTANCE = 1;

var distance = [];
var step = [];

// The part of `text` closest to `word`, or null when it is too far off.
function near(whole, word) {
  var rows = word.length;
  if (rows < MIN_LENGTH || whole.length < rows) return null;
  // A single mistake leaves one half of the word intact, so only the text around
  // those halves can match. That is what keeps long lists quick.
  var halves = [word.slice(0, rows >> 1), word.slice(rows >> 1)];
  var firsts = halves.map((half) => whole.indexOf(half)).filter((at) => at >= 0);
  if (!firsts.length) return null;
  var from = Math.max(0, Math.min.apply(null, firsts) - rows - 1);
  var text = whole.slice(from, Math.max.apply(null, halves.map((half) => whole.lastIndexOf(half))) + rows + 1);
  var width = text.length + 1;
  var i, j;
  for (j = 0; j < width; j++) distance[j] = 0;
  for (i = 1; i <= rows; i++) {
    var row = i * width;
    distance[row] = i;
    step[row] = 1;
    for (j = 1; j < width; j++) {
      var up = distance[row - width + j] + 1;
      var left = distance[row + j - 1] + 1;
      var both = distance[row - width + j - 1] + (text[j - 1] === word[i - 1] ? 0 : 1);
      var best = Math.min(up, left, both);
      distance[row + j] = best;
      step[row + j] = best === up ? 1 : best === left ? 2 : 3;
    }
  }
  var last = rows * width;
  var end = 0;
  var closest = distance[last];
  for (j = width - 1; j >= 0; j--) {
    if (distance[last + j] < closest) { closest = distance[last + j]; end = j; }
  }
  var start = end;
  for (i = rows; i > 0;) {
    var move = step[i * width + start];
    if (move !== 2) i--;
    if (move !== 1) start--;
  }
  if (closest > MAX_DISTANCE || Math.abs(end - start - rows) > MAX_LENGTH_DIFFERENCE) return null;
  return { start: from + start, length: end - start };
}

// { exact, spans } when every word is in `text`. `spans` is also filled for the
// words found before one was missing, because fuzzel ranks by those as well.
function find(text, words) {
  var result = { found: true, exact: true, spans: [] };
  for (var i = 0; i < words.length; i++) {
    var start = text.indexOf(words[i]);
    var span = start >= 0 ? { start: start, length: words[i].length } : near(text, words[i]);
    if (!span) { result.found = false; break; }
    if (start < 0) result.exact = false;
    var before = result.spans[result.spans.length - 1];
    if (before && before.start + before.length === span.start) before.length += span.length;
    else if (span.length > 0) result.spans.push(span);
  }
  return result;
}

function compare(a, b) {
  if (a.exact !== b.exact) return a.exact ? -1 : 1;
  if (a.boundary !== b.boundary) return a.boundary ? -1 : 1;
  if (a.score !== b.score) return b.score - a.score;
  if (a.spans.length !== b.spans.length) return a.spans.length - b.spans.length;
  if (a.count !== b.count) return b.count - a.count;
  if (a.spans.length && a.spans[0].start !== b.spans[0].start) return a.spans[0].start - b.spans[0].start;
  if (a.spans.length && a.length !== b.length) return a.length - b.length;
  return a.index - b.index;
}

// items: [{ label, searched?: only this part of it is, others?: [lower case text also searched], count? }]
// Returns [{ index, spans }] in the order to show.
function filter(items, query, keepOrder) {
  var words = query.toLowerCase().split(" ").filter((word) => word !== "");
  var out = [];
  for (var i = 0; i < items.length; i++) {
    var item = items[i];
    var from = item.searched ? Math.max(0, item.label.indexOf(item.searched)) : 0;
    var hit = words.length ? find((item.searched || item.label).toLowerCase(), words) : { found: true, exact: false, spans: [] };
    var exact = hit.exact;
    hit.spans.forEach((span) => { span.start += from; });
    if (!hit.found) {
      var other = (item.others || []).map((text) => find(text, words)).find((result) => result.found);
      if (!other) continue;
      exact = other.exact;
    }
    out.push({
      index: i, spans: hit.spans, exact: exact, count: item.count || 0, length: item.label.length,
      score: hit.spans.reduce((longest, span) => Math.max(longest, span.length), 0),
      boundary: hit.spans.length > 0 && (hit.spans[0].start === 0 || /[\s\u201c]/.test(item.label[hit.spans[0].start - 1]))
    });
  }
  return keepOrder ? out : out.sort(compare);
}

function escape(text) {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\s/g, "&nbsp;");
}

// The label as styled text: what was matched in one colour, a last "(note)" in another.
function markup(label, spans, matched, dim) {
  var note = /\s\([^()]*\)$/.exec(label);
  var noteStart = note ? note.index : label.length;
  var marks = spans.slice().sort((a, b) => a.start - b.start);
  var out = "";
  var at = 0;
  function put(end, colour, found) {
    if (end <= at) return;
    var text = escape(label.slice(at, end));
    if (found) text = `<b><u>${text}</u></b>`;
    out += colour ? `<font color="${colour}">${text}</font>` : text;
    at = end;
  }
  function plain(end) {
    put(Math.min(end, noteStart), "");
    put(end, dim);
  }
  marks.forEach((mark) => { plain(mark.start); put(mark.start + mark.length, matched, true); });
  plain(label.length);
  return out;
}
