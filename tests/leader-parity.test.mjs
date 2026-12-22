import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { parseLeader, flattenLeaves, SSOT_PATH } from '../scripts/gen-shell-model.mjs';

// The Quickshell leader menu may only replace wlr-which-key while every key runs
// the same command. Reads just the subset of YAML that config.yaml uses.
function whichKeyLeaves(yaml) {
  const scalar = (s) => {
    const single = /^'(.*)'$/.exec(s);
    if (single) return single[1].replaceAll("''", "'");
    const double = /^"(.*)"$/.exec(s);
    return double ? JSON.parse(s) : s;
  };
  const out = {};
  const stack = [];
  for (const line of yaml.slice(yaml.indexOf('\nmenu:')).split('\n')) {
    const key = /^(\s*)- key: (.+)$/.exec(line);
    if (key) {
      while (stack.length && stack.at(-1).indent >= key[1].length) stack.pop();
      stack.push({ indent: key[1].length, key: scalar(key[2].trim()) });
      continue;
    }
    const cmd = /^\s*cmd: (.+)$/.exec(line);
    if (cmd) out[stack.map((s) => s.key).join(' ')] = scalar(cmd[1].trim());
  }
  return out;
}

test('leader menu runs exactly what wlr-which-key runs', () => {
  const yaml = readFileSync(new URL('../wlr-which-key/config.yaml', import.meta.url), 'utf8');
  const { root } = parseLeader(readFileSync(SSOT_PATH, 'utf8'));
  const ours = Object.fromEntries(flattenLeaves(root).map((l) => [l.path.join(' '), l.command]));
  assert.ok(Object.keys(ours).length > 25);
  assert.deepEqual(ours, whichKeyLeaves(yaml));
});
