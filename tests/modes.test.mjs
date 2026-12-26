import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');
const modes = read('quickshell/services/Modes.qml') + read('quickshell/services/FocusMode.qml');

test('the keys of what can be done in a list are those in specs/keymaps.md', () => {
  const section = read('specs/keymaps.md').split(/^#### 5\.2\.1\. /m)[1].split(/^#+ /m)[0];
  const documented = Object.fromEntries([...section.matchAll(/^\| `([a-z]+)` \| `([^`]+)` \|/gm)].map(([, name, key]) => [name, key.toLowerCase().replaceAll(' ', '')]));
  const code = read('quickshell/utils/ShellConfig.js');
  assert.deepEqual(new Function(`${code.replace('.pragma library', '')}; return KEYS`)(), documented);
  const used = new Set([...(modes + read('quickshell/utils/PickerKeys.js')).matchAll(/\bkeys\.([a-z]+)\b/g)].map(([, name]) => name));
  assert.deepEqual([...used].sort(), Object.keys(documented).sort());
});

test('the prefixes of the launcher are those in specs/keymaps.md', () => {
  const section = read('specs/keymaps.md').split(/^### 5\.3\. /m)[1].split(/^(?:### |---$)/m)[0];
  const documented = [...section.matchAll(/^\| `([^`]+)` \|/gm)].map(([, prefix]) => prefix).sort();
  const used = [...modes.matchAll(/^ {2,4}key: "([^"]+)"$/gm)].map(([, prefix]) => prefix).sort();
  assert.deepEqual(used, documented);
  assert.equal(new Set(used).size, used.length, 'two modes with the same prefix');
});

test('Enter does something with every row the panel lists', () => {
  const made = new Set([...read('quickshell/utils/FocusPanel.js').matchAll(/\bkind: "([a-z]+)"|\b(?:row|order)\("([a-z]+)"/g)].flatMap((found) => found.slice(1).filter(Boolean)));
  const known = new Set([...read('quickshell/services/FocusMode.qml').matchAll(/^ {4}case "([a-z]+)":/gm)].map(([, kind]) => kind));
  // What a line can be, and no row: { kind: "find" }.
  assert.deepEqual([...made].filter((kind) => !known.has(kind) && kind !== 'find'), []);
  assert.ok(made.has('move') && made.has('task') && made.has('mend'), 'the check no longer sees the rows');
});

test('Super does in the shell what niri/config.kdl does with it', () => {
  const config = read('niri/config.kdl').replace(/^\s*\/\/.*$/gm, '');
  const niri = new Map([...config.matchAll(/^\s+((?:[A-Za-z]+\+)*\w+)\s[^{\n]*\{ (.+?);? \}$/gm)].map(([, keys, does]) => {
    const parts = keys.toLowerCase().replaceAll('_', '').replace('return', 'enter').split('+');
    const name = parts.pop();
    return [['ctrl', 'alt', 'shift', 'super'].filter((held) => parts.includes(held)).concat(name).join('+'), { does, line: keys }];
  }));
  const at = (keys) => niri.get(keys.replace(/([^+]+)$/, 'super+$1'))?.does;
  const { OPENS, STARTS, GOES } = new Function(`${read('quickshell/utils/PanelKeys.js').replace(/^\.(pragma|import).*$/gm, '')}; return { OPENS, STARTS, GOES }`)();
  const roles = JSON.parse(read('quickshell/generated/roles.json')).tokens;

  for (const [keys, name] of Object.entries(OPENS)) assert.equal(at(keys), `spawn "~/scripts/shell-key" "${name}"`, keys);
  for (const [keys, role] of Object.entries(STARTS)) assert.equal(at(keys), `spawn ${roles[role].provider.split(' ').map((word) => `"${word}"`).join(' ')}`, keys);
  for (const [keys, action] of Object.entries(GOES)) assert.equal(at(keys), action === 'focus-window-previous' ? 'next-window' : action, keys);

  // And the other way round: nothing that opens, or only goes elsewhere, was forgotten.
  const known = new Set([...Object.keys(OPENS), ...Object.keys(STARTS), ...Object.keys(GOES)]);
  const wanted = [...niri].filter(([keys, { does }]) => keys.includes('super+') && !/wheel/.test(keys) && /shell-key|^focus-(column|workspace)|^next-window|"kitt(y|en)"/.test(does)).map(([keys]) => keys.replace('super+', ''));
  assert.deepEqual(wanted.filter((keys) => !known.has(keys)), []);
  assert.ok(wanted.length > 25, 'the check no longer sees the shortcuts');
});

test('sound, brightness, dictation and the way out stay with niri while the shell has the keyboard', () => {
  const lines = read('niri/config.kdl').split('\n').filter((line) => /^\s+(XF86|Print|Super\+(Space|Grave|Alt\+D|Alt\+I|Escape)\b)/.test(line));
  assert.equal(lines.length, 16);
  assert.deepEqual(lines.filter((line) => !line.includes('allow-inhibiting=false')), []);
});
