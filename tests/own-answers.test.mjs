// A message about what you just did yourself is shown at once, also while something is being
// done, and is not kept: nobody waits in it. The others have to be critical. fuzzel-utils is
// another repository.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
// By hand: shell-release.sh tests an export without .git.
const files = ['scripts', 'quickshell', 'niri', 'hypr', 'wlr-which-key'].flatMap((folder) => readdirSync(join(root, folder), { recursive: true, withFileTypes: true }))
  .filter((entry) => entry.isFile() && !/\/(fuzzel-utils|__pycache__|node_modules)(\/|$)/.test(entry.parentPath))
  .map((entry) => join(entry.parentPath, entry.name)).filter((file) => statSync(file).size < 1e6);

test('every message of our own scripts is an answer, or critical', () => {
  const sent = files.flatMap((file) => readFileSync(file, 'utf8').split('\n')
    .filter((line) => /notify-send["',]* +["'$-]/.test(line) && !/^\s*(#|\/\/)/.test(line)).map((line) => `${relative(root, file)}: ${line.trim()}`));
  assert.ok(sent.length >= 14, `only ${sent.length} were found`);
  const other = sent.filter((line) => !/--urgency=critical/.test(line) && !(/--transient/.test(line) && /--hint=boolean:swaync-bypass-dnd:true/.test(line)));
  assert.deepEqual(other, []);
});
