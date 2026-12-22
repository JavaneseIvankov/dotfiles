.pragma library
.import "Format.js" as Format

// Pure rules for notifications. They match swaync's behaviour with swaync/config.json:
// low 5 s, normal 10 s, critical until closed; do not disturb lets critical ones through.
var LOW = 0, CRITICAL = 2;

function text(value) {
  return String(value === undefined || value === null ? "" : value);
}

// Milliseconds a popup stays, 0 for "until closed". `asked` is what the app wants.
function popupTime(urgency, asked) {
  if (urgency === CRITICAL) return 0;
  return asked > 0 ? asked : urgency === LOW ? 5000 : 10000;
}

function popsUp(urgency, doNotDisturb, panelOpen, bypass) {
  return !panelOpen && (!doNotDisturb || urgency === CRITICAL || !!bypass);
}

// A replacement for the one with the same hint, such as a volume message.
function sameSlot(hints) {
  return text(hints["x-canonical-private-synchronous"] || hints["private-synchronous"] || hints["synchronous"]);
}

// Only bold, italic and underline survive. Links and pictures would let any app
// make the shell open or fetch something.
function bodyMarkup(body) {
  return text(body).split(/(<\/?[a-zA-Z][^<>]*>)/).map(function (part, i) {
    if (i % 2) return /^<\/?[biu]>$/i.test(part) ? part.toLowerCase() : /^<br/i.test(part) ? "<br>" : "";
    return part.replace(/&(?!(?:amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);)/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }).join("").trim().replace(/\n/g, "<br>").replace(/&apos;/g, "'");
}

// A picture on this machine, from <img src="...">.
function bodyPicture(body, home) {
  var found = /<img[^>]* src=["'](file:\/\/)?([~\/][^"']*)["']/i.exec(text(body));
  if (!found) return "";
  // An address is already written as one, a bare path is not.
  return found[1] ? found[1] + found[2] : Format.fileUrl(found[2].replace(/^~\//, home + "/"));
}

// A sign-in code, for a button that copies it.
function code(body) {
  var found = /(?:^|[ \n])(\d{3}[- ]\d{3}|\d{4,8})(?=[ \n.,]|$)/.exec(text(body).replace(/<[^>]*>/g, "").trim());
  return found ? found[1].replace(/-/g, "") : "";
}

function ago(then, now) {
  var minutes = Math.floor((now - then) / 60000);
  if (minutes < 1) return "now";
  if (minutes < 60) return minutes + "m ago";
  return minutes < 1440 ? Math.floor(minutes / 60) + "h ago" : Math.floor(minutes / 1440) + "d ago";
}

// The oldest ones beyond `most`, critical ones last: what to let go of.
function surplus(items, most) {
  return items.slice().sort(function (a, b) {
    return (a.urgency === CRITICAL ? 1 : 0) - (b.urgency === CRITICAL ? 1 : 0) || a.time - b.time;
  }).slice(0, Math.max(0, items.length - most));
}

// What the panel lists. Apps with critical ones first, then the latest; several from
// one app are one row until it is opened. Items: { key, app, time, urgency }.
function rows(items, opened) {
  var groups = {}, order = [];
  items.slice().sort(function (a, b) { return b.time - a.time; }).forEach(function (item) {
    var name = item.app || "";
    if (!groups[name]) order.push(groups[name] = { name: name, items: [], urgent: false });
    groups[name].items.push(item);
    if (item.urgency === CRITICAL) groups[name].urgent = true;
  });
  order.sort(function (a, b) { return (b.urgent ? 1 : 0) - (a.urgent ? 1 : 0) || b.items[0].time - a.items[0].time; });
  var out = [];
  order.forEach(function (group) {
    var id = "app:" + group.name, many = group.items.length > 1, open = many && opened.indexOf(group.name) >= 0;
    if (open) out.push({ id: id, app: group.name, item: null, count: group.items.length });
    else if (many) out.push({ id: id, app: group.name, item: group.items[0], count: group.items.length });
    if (open || !many) group.items.forEach(function (item) { out.push({ id: item.key, app: group.name, item: item, count: 1 }); });
  });
  return out;
}
