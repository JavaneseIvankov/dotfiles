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
  const kept = () => JSON.parse(readFileSync(join(dir, 'tasks.json'), 'utf8'));
  return { dir, run, said, kept, inbox: () => readdirSync(join(dir, 'vault/20-Inbox')).sort(), note: (name) => readFileSync(join(dir, 'vault/20-Inbox', name), 'utf8') };
}

const task = (id, more) => ({ id: 'x' + id, stable_id: id, title: 'Task ' + id, priority: 'none', due: null, scheduled: null, file_path: `T/${id}.md`, ...more });

test('the list has what the panel needs, with the first of the two days', (t) => {
  const { run, dir } = world(t, [task('a', { due: '2026-12-30', scheduled: '2026-12-27', duration_minutes: 30 }), task('b', { due: '2026-12-28', scheduled: '2026-12-29' }), task('c'), task('d', { stable_id: null })]);
  const out = run('--projects', 'list').stdout;
  assert.equal(out.trim().split('\n').length, 1);
  const list = JSON.parse(out).tasks;
  assert.deepEqual(JSON.parse(run('list').stdout), list, 'a shell from before this asks for the list alone');
  assert.deepEqual(list.map((one) => `${one.day} ${one.by}`), ['2026-12-27 scheduled', '2026-12-28 due', ' scheduled', ' scheduled']);
  assert.deepEqual(list[0], { id: 'a', title: 'Task a', priority: 'none', day: '2026-12-27', by: 'scheduled', minutes: 30, path: `${dir}/vault/T/a.md`,
    status: 'todo', every: '', due: '2026-12-30', scheduled: '2026-12-27', projects: [], tags: [], contexts: [] });
  assert.equal(list[3].id, 'xd', 'a task without an id of its own still has one');
});

test('projects are those that are active, and those a task already has', (t) => {
  const { run, dir } = world(t, [task('a', { projects: ['[[Garden]]', '[[10-Projects/Old House|the house]]'] })]);
  assert.deepEqual(JSON.parse(run('--projects', 'list').stdout).projects, ['Garden', 'Old House']);
  mkdirSync(join(dir, 'vault/10-Projects/Client Work'), { recursive: true });
  const note = (name, type, status) => writeFileSync(join(dir, 'vault/10-Projects', name + '.md'), `---\ntype: ${type}\nitem_status: ${status}\n---\n`);
  note('Client Work/Client Work', 'project', 'active');
  note('Garden', 'project', 'active');
  note('Over', 'project', 'completed');
  note('Minutes', 'meeting', 'active');
  assert.deepEqual(JSON.parse(run('--projects', 'list').stdout).projects, ['Client Work', 'Garden', 'Old House']);
});

test('the time of a task is in its note, and nothing else changes there', (t) => {
  const { run, dir, said } = world(t, [task('a')]), path = join(dir, 'vault/T/a.md');
  mkdirSync(join(dir, 'vault/T'));
  const hour = (n) => `2026-12-26T0${n}:00:00.000Z`, head = '---\nstatus: open\n', tail = '---\n\ntext\n---\ntimeEntries: in the text\n';
  const own = `  - startTime: ${hour(1)}\n    endTime: ${hour(2)}\n    description: |-\n      - mine\n`, entry = (n) => `  - startTime: ${hour(n)}\n    endTime: ${hour(n + 1)}\n    description: Now panel\n`;
  const track = (...words) => { const result = run('--projects', 'track', 'a', ...words); return result.status ? 'failed' : readFileSync(path, 'utf8'); };
  writeFileSync(path, head + tail);
  assert.equal(track('add', hour(3), hour(4)), `${head}timeEntries:\n${entry(3)}${tail}`);
  assert.equal(track('add', hour(3), hour(4)), `${head}timeEntries:\n${entry(3)}${tail}`, 'twice is once');
  assert.equal(track('drop', hour(3)), head + tail, 'as if it had never been');
  for (const other of ['', '  \n']) {
    writeFileSync(path, `${head}timeEntries:\n${other}${own}${tail}`);
    assert.equal(track('add', hour(3), hour(4), 'add', hour(5), hour(6)), `${head}timeEntries:\n${own}${entry(3)}${entry(5)}${tail}`);
    assert.equal(track('drop', hour(3), 'drop', hour(5), 'drop', hour(7)), `${head}timeEntries:\n${own}${tail}`, 'what someone else wrote stays');
  }
  writeFileSync(path, `${head}timeEntries: []\n${tail}`);
  assert.equal(track('add', hour(3), hour(4)), `${head}timeEntries:\n${entry(3)}${tail}`);
  for (const strange of ['timeEntries: [{startTime: x}]', 'timeEntries:\n  startTime: x']) {
    writeFileSync(path, `${head}${strange}\n${tail}`);
    assert.equal(track('add', hour(3), hour(4)), 'failed');
    assert.equal(readFileSync(path, 'utf8'), `${head}${strange}\n${tail}`, 'better nothing than a guess');
  }
  assert.equal(run('track', 'gone', 'add', hour(3), hour(4)).status, 0, 'a task that is gone has nowhere to keep it');
  assert.equal(said(), '', 'it is tried again, so nobody has to know');
});

test('what changes a task answers with the new list', (t) => {
  const { run, kept } = world(t, [task('a'), task('b', { due: '2026-12-28' })]);
  const titles = (...args) => { const result = run('--projects', ...args); assert.equal(result.status, 0, result.stderr); return JSON.parse(result.stdout).tasks.map((one) => one.title); };
  assert.deepEqual(titles('add', '--odd "title"'), ['Task a', 'Task b', '--odd "title"']);
  assert.deepEqual(titles('add', 'send it', '--due', '2026-12-28T14:00', '--project', 'Client Work', '--priority', 'high', '--recurrence', 'every week on Monday', '--duration', '30').slice(3), ['send it']);
  assert.deepEqual(kept()[3], { id: 'long-id', stable_id: 'new3', title: 'send it', priority: 'high', due: '2026-12-28T14:00', scheduled: null, projects: ['[[Client Work]]'],
    file_path: 'TaskNotes/Tasks/send it.md', recurrence: 'every week on Monday', duration_minutes: 30 });
  assert.deepEqual(titles('move', 'a', '2026-12-30', 'scheduled', 'Task a').length, 4);
  titles('move', 'b', '2026-12-31', 'due', 'Task b');
  assert.deepEqual(kept().slice(0, 2).map((one) => [one.due, one.scheduled]), [[null, '2026-12-30'], ['2026-12-31', null]]);
  assert.deepEqual(titles('done', 'a', 'Task a'), ['Task b', '--odd "title"', 'send it']);
  assert.deepEqual(titles('drop', 'b', 'Task b'), ['--odd "title"', 'send it']);
  assert.equal(kept().find((one) => one.stable_id === 'b').status, 'cancelled', 'neither gone nor done');
});

test('a task can be changed, and opened again', (t) => {
  const { run, kept } = world(t, [task('a', { due: '2026-12-28T14:00', scheduled: '2026-12-27', tags: ['task', 'deep'], contexts: ['home'], projects: ['[[Garden]]'], recurrence: 'every week on Monday', status: 'in_progress' }), task('b')]);
  const tell = (...args) => { const result = run('--projects', ...args); assert.equal(result.status, 0, result.stderr); return JSON.parse(result.stdout).tasks; };
  const { due, scheduled, tags, contexts, projects, every, status } = tell('list')[0];
  assert.deepEqual([due, scheduled, tags, contexts, projects, every, status], ['2026-12-28T14:00', '2026-12-27', ['deep'], ['home'], ['Garden'], 'every week on Monday', 'in_progress']);
  const after = tell('edit', 'a', 'Task a', '--set-title=--new "x"', '--due', '2026-12-29T', '--clear-scheduled', '--clear-recurrence', '--set-priority', 'high', '--duration', '30', '--remove-tag', 'deep', '--add-context', 'town')[0];
  assert.deepEqual([after.title, after.due, after.scheduled, after.every, after.priority, after.minutes, after.tags, after.contexts], ['--new "x"', '2026-12-29', '', '', 'high', 30, [], ['home', 'town']]);
  assert.equal(tell('done', 'b', 'Task b').length, 1);
  assert.equal(tell('reset', 'b', 'Task b').length, 2);
  tell('drop', 'b', 'Task b');
  assert.deepEqual(tell('reset', 'b', 'Task b').map((one) => one.status), ['in_progress', 'todo']);
  assert.equal(tell('reset', 'a', 'x')[0].status, 'todo');
  assert.equal(kept().length, 2);
});

test('what cannot be written is said, with what it was about', (t) => {
  const { run, said, dir } = world(t, [task('a')]);
  writeFileSync(join(dir, 'tasks.json.fail'), '');
  for (const [args, text] of [[['add', 'buy milk'], 'buy milk'], [['done', 'a', 'Task a'], 'Task a'], [['edit', 'a', 'Task a', '--clear-due'], 'Task a'], [['reset', 'a', 'Task a'], 'Task a'], [['drop', 'a', 'Task a'], 'Task a'], [['move', 'a', '2026-12-30', 'due', 'Task a'], 'Task a'],
    [['move', 'nobody', '2026-12-30', 'due', 'Task x'], 'Task x']]) {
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
  assert.match(note('try another font.md'), /^---\ntype: inbox\nitem_status: unprocessed\ndate_captured: \d{4}-\d\d-\d\d\nsource: ".+"\ntags:\n {2}- inbox\n {2}- parked\n---\n\ntry another font\n$/);
});

test('what is parked and not dealt with is listed, the newest first', (t) => {
  const { run, dir } = world(t), inbox = join(dir, 'vault/20-Inbox');
  const note = (name, head, body = name) => writeFileSync(join(inbox, name + '.md'), `---\n${head}\n---\n\n${body}\n`);
  const parked = (day, more = 'item_status: unprocessed') => `${more}\ndate_captured: ${day}\ntags:\n  - inbox\n  - parked`;
  note('older', parked('2026-12-20'), 'try another font\nand more');
  note('newer', parked('2026-12-27'));
  note('flow', 'date_captured: 2026-12-22\ntags: [inbox, parked]');
  note('before the tag', 'item_status: unprocessed\ndate_captured: 2026-12-21\nsource: "Parked from the desktop"');
  note('done with', parked('2026-12-28', 'item_status: processed'));
  note('not parked', 'item_status: unprocessed\ntags:\n  - inbox\ncontexts:\n  - parked');
  writeFileSync(join(inbox, 'no head.md'), 'parked');
  const list = JSON.parse(run('parked').stdout);
  assert.deepEqual(list.map((one) => one.title), ['newer', 'flow', 'before the tag', 'try another font']);
  assert.deepEqual(list[3], { title: 'try another font', path: join(inbox, 'older.md'), day: '2026-12-20' });
  rmSync(join(dir, 'vault'), { recursive: true });
  assert.equal(run('parked').stdout.trim(), '[]');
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
