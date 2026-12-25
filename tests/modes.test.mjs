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
  const made = new Set([...read('quickshell/utils/FocusPanel.js').matchAll(/\bkind: "([a-z]+)"|\brow\("([a-z]+)"|\brow\(later \? "([a-z]+)" : "([a-z]+)"/g)].flatMap((found) => found.slice(1).filter(Boolean)));
  const known = new Set([...read('quickshell/services/FocusMode.qml').matchAll(/^ {4}case "([a-z]+)":/gm)].map(([, kind]) => kind));
  // What a line can be, and no row: { kind: "find" }.
  assert.deepEqual([...made].filter((kind) => !known.has(kind) && kind !== 'find'), []);
  assert.ok(made.has('move') && made.has('task') && made.has('mend'), 'the check no longer sees the rows');
});
