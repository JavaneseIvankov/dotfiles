import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {
  parseKeymaps, parseRoles, parseLeader, parseHotkeys, flattenLeaves, SSOT_PATH,
} from '../scripts/gen-shell-model.mjs';

const FIXTURE = `
# Fixture

## 2. Capability Providers & Semantic Roles

| Role Token | Kebutuhan / Peran | Implementasi Default | Catatan |
| :--- | :--- | :--- | :--- |
| \`$TERMINAL\` | Terminal | \`kitty\` | \`foot\` |
| \`$BAR_TOGGLER\` | Toggle bar | \`pkill -x waybar \\|\\| waybar &\` | - |

---

## 3. Core Keymaps (Direct Bindings)

| Shortcut | Semantic Intent | Target Role / Command | Deskripsi |
| :--- | :--- | :--- | :--- |
| \`$MOD + Return\` / \`$MOD + Shift + s\` | \`launch\` | \`$TERMINAL\` | Terminal |

---

## 5. Hierarchical Chord / Leader Key Tree

\`\`\`
$LEADER ($MOD + e)
├── [e] ➜ Launch
│   ├── [b] ➜ Web Browser: launch($BROWSER)
│   └── [p] ➜ Productivity: launch_or_focus($TASK_TRACKER)
│
├── [s] ➜ Screenshot
│   └── [a] ➜ Area: screenshot:area (seleksi interaktif)
│
├── [n] ➜ Notification Center: toggle($NOTIFICATION_CENTER)
│
├── [p] ➜ Power & Session
│   └── [o] ➜ Danger Layer
│       └── [r] ➜ Reboot: system:reboot
│
└── [l] ➜ Laptop Display Controls
    └── [s] ➜ Display Scale
        ├── [1] ➜ Scale 1.0 (100%)
        └── [2] ➜ Scale 1.1 (110%)
\`\`\`

### 5.1. Perintah Eksekusi Leader

| Aksi | Perintah |
| :--- | :--- |
| \`launch($BROWSER)\` | \`browser --new\` |
| \`screenshot:area\` | \`grim - \\| wl-copy\` |
| \`scale:1.1\` | \`set-scale 1.1\` |
`;

test('parseRoles extracts tokens and providers', () => {
  const roles = parseRoles(FIXTURE);
  assert.deepEqual(roles.order, ['$TERMINAL', '$BAR_TOGGLER']);
  assert.equal(roles.tokens['$TERMINAL'].provider, 'kitty');
  assert.equal(roles.tokens['$BAR_TOGGLER'].provider, 'pkill -x waybar || waybar &');
});

test('parseLeader builds the nested tree with actions', () => {
  const { trigger, root } = parseLeader(FIXTURE);
  assert.equal(trigger, '$MOD + e');
  assert.deepEqual(root.children.map((c) => c.key), ['e', 's', 'n', 'p', 'l']);

  const launch = root.children[0];
  assert.equal(launch.kind, 'submenu');
  assert.deepEqual(launch.children.map((c) => c.key), ['b', 'p']);
  assert.deepEqual(launch.children[0].action, { kind: 'launch', role: '$BROWSER' });
  assert.deepEqual(launch.children[1].action, { kind: 'launch_or_focus', role: '$TASK_TRACKER' });

  const notify = root.children[2];
  assert.equal(notify.kind, 'action');
  assert.deepEqual(notify.action, { kind: 'toggle', role: '$NOTIFICATION_CENTER' });

  const danger = root.children[3].children[0];
  assert.equal(danger.kind, 'submenu');
  assert.deepEqual(danger.children[0].action, { kind: 'system', arg: 'reboot' });

  const scale = root.children[4].children[0].children;
  assert.deepEqual(scale.map((c) => c.action), [
    { kind: 'scale', arg: '1.0' },
    { kind: 'scale', arg: '1.1' },
  ]);
});

test('parseLeader preserves submenu nesting depth', () => {
  const { root } = parseLeader(FIXTURE);
  const leaves = flattenLeaves(root);
  assert.deepEqual(leaves.map((l) => l.path.join('')), ['eb', 'ep', 'sa', 'n', 'por', 'ls1', 'ls2']);
});

test('leaves carry the exact Section 5.1 command', () => {
  const byPath = Object.fromEntries(flattenLeaves(parseLeader(FIXTURE).root).map((l) => [l.path.join(''), l.command]));
  assert.equal(byPath.eb, 'browser --new');
  assert.equal(byPath.sa, 'grim - | wl-copy', 'notes after the action and escaped pipes are handled');
  assert.equal(byPath.ls2, 'set-scale 1.1');
  assert.equal(byPath.n, null, 'an action without a row has no command, never a guess');
});

test('parseHotkeys collects shortcut alternatives', () => {
  const hotkeys = parseHotkeys(FIXTURE);
  assert.equal(hotkeys.bindings.length, 1);
  assert.deepEqual(hotkeys.bindings[0].shortcuts, ['$MOD + Return', '$MOD + Shift + s']);
  assert.equal(hotkeys.bindings[0].target, '$TERMINAL');
});

test('parseKeymaps returns all three models', () => {
  const models = parseKeymaps(FIXTURE);
  assert.deepEqual(Object.keys(models).sort(), ['hotkeys', 'leader', 'roles']);
});

// Drift guard: the committed models must match the live SSOT exactly.
test('committed models match specs/keymaps.md', () => {
  const md = readFileSync(SSOT_PATH, 'utf8');
  const models = parseKeymaps(md);
  for (const [name, model] of [
    ['roles', models.roles],
    ['leader', models.leader],
    ['hotkeys', models.hotkeys],
  ]) {
    const onDisk = JSON.parse(readFileSync(new URL(`../quickshell/generated/${name}.json`, import.meta.url), 'utf8'));
    assert.deepEqual(onDisk, model, `${name}.json drifted from specs/keymaps.md — run node scripts/gen-shell-model.mjs`);
  }
});

test('every SSOT leader leaf resolves to a known action', () => {
  const md = readFileSync(SSOT_PATH, 'utf8');
  const models = parseKeymaps(md);
  const known = new Set(['launch', 'launch_or_focus', 'toggle', 'switch', 'screenshot', 'layout', 'system', 'scale']);
  const leaves = flattenLeaves(models.leader.root);
  assert.ok(leaves.length > 0);
  for (const leaf of leaves) {
    assert.ok(leaf.action, `leaf ${leaf.path.join('')} (${leaf.label}) has no parsed action`);
    assert.ok(leaf.command, `leaf ${leaf.path.join('')} (${leaf.label}) has no command in Section 5.1`);
    assert.ok(known.has(leaf.action.kind), `leaf ${leaf.path.join('')} has unknown action kind ${leaf.action.kind}`);
    if (leaf.action.role) {
      assert.ok(models.roles.tokens[leaf.action.role], `leaf ${leaf.path.join('')} references unknown role ${leaf.action.role}`);
    }
  }
});
