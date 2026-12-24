import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = fileURLToPath(new URL('..', import.meta.url));

// A vault of its own, a taskforge that is not the real one, and messages in a file.
function world(t, tasks = []) {
  const dir = mkdtempSync(join(tmpdir(), 'tasks-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  mkdirSync(join(dir, 'bin'));
  mkdirSync(join(dir, 'vault/20-Inbox'), { recursive: true });
  symlinkSync(join(repo, 'tests/lib/fake-taskforge.py'), join(dir, 'bin/taskforge'));
  writeFileSync(join(dir, 'bin/notify-send'), `#!/bin/sh\nprintf '%s\\n' "$*" >> '${dir}/said'\n`, { mode: 0o755 });
  writeFileSync(join(dir, 'tasks.json'), JSON.stringify(tasks));
  const run = (...args) => spawnSync(join(repo, 'scripts/tasks.sh'), args, {
    encoding: 'utf8',
    env: { ...process.env, PATH: `${dir}/bin:${process.env.PATH}`, HOME: dir, TASKFORGE_VAULT: join(dir, 'vault'), TASKS_FILE: join(dir, 'tasks.json') },
  });
  const said = () => existsSync(join(dir, 'said')) ? readFileSync(join(dir, 'said'), 'utf8') : '';
  return { dir, run, said, inbox: () => readdirSync(join(dir, 'vault/20-Inbox')).sort(), note: (name) => readFileSync(join(dir, 'vault/20-Inbox', name), 'utf8') };
}

const task = (id, more) => ({ id: 'x' + id, stable_id: id, title: 'Task ' + id, priority: 'none', due: null, scheduled: null, file_path: `T/${id}.md`, ...more });

test('the list has what the panel needs, with the first of the two days', (t) => {
  const { run, dir } = world(t, [task('a', { due: '2026-12-30', scheduled: '2026-12-27' }), task('b', { due: '2026-12-28' }), task('c'), task('d', { stable_id: null })]);
  const out = run('list').stdout;
  assert.equal(out.trim().split('\n').length, 1);
  const list = JSON.parse(out);
  assert.deepEqual(list.map((one) => one.day), ['2026-12-27', '2026-12-28', '', '']);
  assert.deepEqual(list[0], { id: 'a', title: 'Task a', priority: 'none', day: '2026-12-27', path: `${dir}/vault/T/a.md` });
  assert.equal(list[3].id, 'xd', 'a task without an id of its own still has one');
});

test('adding and finishing answer with the new list', (t) => {
  const { run } = world(t, [task('a')]);
  assert.deepEqual(JSON.parse(run('add', '--odd "title"').stdout).map((one) => one.title), ['Task a', '--odd "title"']);
  assert.deepEqual(JSON.parse(run('done', 'a', 'Task a').stdout).map((one) => one.title), ['--odd "title"']);
});

test('what cannot be written is said, with what it was about', (t) => {
  const { run, said, dir } = world(t, [task('a')]);
  writeFileSync(join(dir, 'tasks.json.fail'), '');
  for (const [args, text] of [[['add', 'buy milk'], 'buy milk'], [['done', 'a', 'Task a'], 'Task a']]) {
    const result = run(...args);
    assert.equal(result.status, 1);
    assert.equal(result.stdout, '');
    assert.match(said(), new RegExp(text));
  }
});

test('a parked thought is an unprocessed note in the inbox', (t) => {
  const { run, inbox, note } = world(t);
  assert.equal(run('park', 'try another font').status, 0);
  assert.deepEqual(inbox(), ['try another font.md']);
  assert.match(note('try another font.md'), /^---\ntype: inbox\nitem_status: unprocessed\ndate_captured: \d{4}-\d\d-\d\d\nsource: ".+"\ntags:\n {2}- inbox\n---\n\ntry another font\n$/);
});

test('parking never replaces a note and never leaves the inbox', (t) => {
  const { run, inbox, note, dir } = world(t);
  writeFileSync(join(dir, 'vault/20-Inbox/idea.md'), 'mine');
  for (const text of ['idea', 'idea', '../../out: [[x]] #y | "z"?', '???', '.hidden', 'x'.repeat(300)]) assert.equal(run('park', text).status, 0, text);
  assert.deepEqual(inbox(), ['Parked.md', 'hidden.md', 'idea 2.md', 'idea 3.md', 'idea.md', 'out x y z.md', 'x'.repeat(80) + '.md'].sort());
  assert.equal(note('idea.md'), 'mine');
  assert.match(note('out x y z.md'), /\n\.\.\/\.\.\/out: \[\[x\]\] #y \| "z"\?\n$/, 'the note has every letter');
  assert.deepEqual(readdirSync(join(dir, 'vault')), ['20-Inbox']);
});

test('without a vault a parked thought is not lost silently', (t) => {
  const { run, said, dir } = world(t);
  rmSync(join(dir, 'vault'), { recursive: true });
  assert.equal(run('park', 'try another font').status, 1);
  assert.match(said(), /critical.*try another font/);
});
