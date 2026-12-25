import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');

test('the prefixes of the launcher are those in specs/keymaps.md', () => {
  const section = read('specs/keymaps.md').split(/^### 5\.3\. /m)[1].split(/^(?:### |---$)/m)[0];
  const documented = [...section.matchAll(/^\| `([^`]+)` \|/gm)].map(([, prefix]) => prefix).sort();
  const used = [...read('quickshell/services/Modes.qml').matchAll(/^ {4}key: "([^"]+)"$/gm)].map(([, prefix]) => prefix).sort();
  assert.deepEqual(used, documented);
  assert.equal(new Set(used).size, used.length, 'two modes with the same prefix');
});
