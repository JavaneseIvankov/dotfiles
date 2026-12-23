import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const Theme = new Function(read('quickshell/utils/Theme.js').replace('.pragma library', '') + '; return { parse, hardToRead, contrast, HUES, MEANINGS, NUMBERS, TEXTS, CHOICES };')();
const tokens = read('quickshell/components/Tokens.qml');
const own = Object.fromEntries([...tokens.matchAll(/color (\w+): theme\.\w+ \?\? "(#\w{6})"/g)].map(([, name, hex]) => [name, hex]));
const channels = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
/** blend(tx, tx2, 0.35), as in Tokens.qml. */
const blend = (one, other, part) => '#' + channels(one).map((c, i) => Math.round(c * part + channels(other)[i] * (1 - part)).toString(16).padStart(2, '0')).join('');
const means = Object.fromEntries([...tokens.matchAll(/color (\w+): meaning\("\w+", (\w+)\)/g)].map(([, name, hue]) => [name, hue]));

/** The colours as Tokens.qml ends up with them. */
function colours(values) {
  const all = { ...own };
  for (const name of Theme.HUES) if (values[name]) all[name] = values[name];
  all.body = blend(all.tx, all.tx2, 0.35);
  for (const name of Theme.MEANINGS) {
    if (name === 'body' && !values.body) continue;
    const given = values[name] ?? means[name];
    all[name] = given.startsWith('#') ? given : all[given];
  }
  return all;
}

test('every theme that comes along is without mistakes and can be read', () => {
  const files = readdirSync(new URL('../themes', import.meta.url)).filter((name) => name.endsWith('.json'));
  assert.ok(files.includes('flexoki-dark.json') && files.length >= 4);
  for (const file of files) {
    const { values, problems } = Theme.parse(read('themes/' + file));
    assert.deepEqual(problems, [], file);
    assert.deepEqual(Theme.hardToRead(colours(values)), [], file);
  }
  assert.deepEqual(Theme.parse(read('themes/flexoki-dark.json')).values, {}, 'the own look changes nothing');
});

test('what a theme may set is what Tokens.qml reads', () => {
  const used = new Set([...tokens.matchAll(/theme\.(\w+) \?\?/g), ...tokens.matchAll(/meaning\("(\w+)"/g)].map(([, name]) => name));
  assert.deepEqual([...used].sort(), [...Theme.HUES, ...Theme.MEANINGS, ...Object.keys(Theme.NUMBERS), ...Theme.TEXTS, ...Object.keys(Theme.CHOICES), 'pictureArea'].sort());
});

test('one mistake costs only itself, a broken file the whole theme but not the shell', () => {
  const { values, problems } = Theme.parse('{"accent":"purple","attention":"pink","bg":"blue","radius":99,"fontSize":"16","gap":10,"colour":"#fff","fontFamily":" "}');
  assert.deepEqual(values, { accent: 'purple', gap: 10 });
  assert.equal(problems.length, 6);
  assert.deepEqual(Theme.parse('{"texture":"dots","pictureArea":[0.5,0,0.5,1]}').values, { texture: 'dots', pictureArea: [0.5, 0, 0.5, 1] });
  assert.equal(Theme.parse('{"texture":"stripes","pictureArea":[0,0,2,1]}').problems.length, 2);
  for (const text of ['', '{"bg": ', '[]', 'null', '3']) {
    const result = Theme.parse(text);
    assert.deepEqual(result.values, {}, text);
    assert.equal(result.problems.length, 1, text);
  }
  assert.match(Theme.hardToRead(colours({ tx: '#333333' })).join(), /tx on bg is hard to read/);
});
