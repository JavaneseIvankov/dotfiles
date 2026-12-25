// scripts/shell-key against a stand-in for the shell: what it asks, and which program it
// leaves the rest to for every kind of answer.
import test from 'node:test';
import assert from 'node:assert/strict';
import { chmodSync, copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:net';
import { spawn, spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const missing = spawnSync('zsh', ['-c', 'zmodload zsh/net/socket']).status !== 0;

// press('switch', { answer }) -> { asked, said, code, took }. No answer: null is a shell
// that is stuck, undefined one that is not there.
async function press(t, name, { answer, chosen = 'quickshell' } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'shell-key-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  for (const sub of ['scripts/menu-bin', 'bin', 'state/dotfiles-shell']) mkdirSync(join(dir, sub), { recursive: true });
  copyFileSync(join(root, 'scripts/shell-key'), join(dir, 'scripts/shell-key'));
  writeFileSync(join(dir, 'state/dotfiles-shell/menus'), chosen + '\n');
  const says = (path) => {
    writeFileSync(join(dir, path), '#!/bin/sh\necho "${0##*/} $* tried=$SHELL_KEY_TRIED name=$MENU_NAME first=$(basename "${PATH%%:*}")"\n');
    chmodSync(join(dir, path), 0o755);
  };
  ['scripts/menus.sh', 'scripts/leader-menu.sh', 'scripts/shell-ipc.sh', 'bin/fuzzel-utils'].forEach(says);

  let asked = null;
  const server = createServer((socket) => {
    socket.on('error', () => {});
    socket.on('data', (data) => {
      asked = JSON.parse(data);
      if (answer) socket.write(JSON.stringify(answer) + '\n');
    });
  });
  if (answer !== undefined) await new Promise((done) => server.listen(join(dir, 'dotfiles-menus.sock'), done));
  const started = Date.now();
  const child = spawn(join(dir, 'scripts/shell-key'), [name], {
    env: { HOME: dir, PATH: `${join(dir, 'bin')}:${process.env.PATH}`, XDG_RUNTIME_DIR: dir, XDG_STATE_HOME: join(dir, 'state') },
  });
  let said = '';
  child.stdout.on('data', (data) => { said += data; });
  const code = await new Promise((done) => child.on('close', done));
  server.close();
  return { asked, said: said.trim(), code, took: Date.now() - started };
}

test('a shell that does it gets one line, and nothing else is started', { skip: missing }, async (t) => {
  for (const [name, op, answer] of [
    ['apps', { op: 'apps', name: '' }, { ok: true }], ['focus', { op: 'focus', name: '' }, { ok: true, focus: true }],
    ['leader', { op: 'leader', name: '' }, { leader: true }], ['sidebar', { op: 'sidebar', name: '' }, { sidebar: true }],
    ['system', { op: 'system', name: '' }, { system: true }], ['waiting', { op: 'waiting', name: '' }, { waiting: true }], ['switch', { op: 'expect', name: 'switch' }, { ok: true, closed: true }],
  ]) {
    const { asked, said, code } = await press(t, name, { answer });
    const { at, ...rest } = asked;
    assert.deepEqual([rest, said, code], [op, '', 0], name);
    assert.ok(Math.abs(Date.now() - at) < 2000, 'it says when');
  }
});

test('a list that is waited for comes from fuzzel-utils, under the name the shell gave', { skip: missing }, async (t) => {
  assert.equal((await press(t, 'cliphist', { answer: { ok: true, name: 'cliphist@7' } })).said, 'fuzzel-utils cliphist tried= name=cliphist@7 first=menu-bin');
  assert.match((await press(t, 'park', { answer: { ok: true, name: 'park@8' } })).said, /^menus\.sh park tried=old name=park@8 /);
});

test('a shell from before this is asked in the old way', { skip: missing }, async (t) => {
  const answer = { ok: true, closed: false };
  assert.match((await press(t, 'switch', { answer })).said, /^menus\.sh switch tried=old name= /);
  assert.match((await press(t, 'sidebar', { answer })).said, /^shell-ipc\.sh sidebar key tried=old /);
  assert.match((await press(t, 'system', { answer })).said, /^shell-ipc\.sh sidebar systemKey tried=old /);
  assert.match((await press(t, 'waiting', { answer })).said, /^shell-ipc\.sh sidebar jumpToWaiting tried=old /);
});

test('a shell that is stuck or gone is not asked again', { skip: missing }, async (t) => {
  for (const answer of [null, undefined]) {
    const { said, took } = await press(t, 'apps', { answer });
    assert.match(said, /^menus\.sh apps tried=silent /);
    assert.ok(took < 2500, `${took} ms`);
  }
  assert.match((await press(t, 'leader', {})).said, /^leader-menu\.sh +tried=silent /);
});

test('menus that look at the focused window open when they have their rows', { skip: missing }, async (t) => {
  const { asked, said } = await press(t, 'rename-tab', { answer: { ok: true } });
  assert.equal(asked, null);
  assert.match(said, /^menus\.sh rename-tab tried=old /);
});

test('fuzzel as the choice, and names that are none', { skip: missing }, async (t) => {
  const { asked, said } = await press(t, 'apps', { answer: { ok: true }, chosen: 'fuzzel' });
  assert.equal(asked, null);
  assert.match(said, /^menus\.sh apps tried= /);
  for (const name of ['', 'a"b', 'A']) assert.equal((await press(t, name, {})).code, 2);
});
