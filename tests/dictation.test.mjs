import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { once } from 'node:events';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createInterface } from 'node:readline';

const script = new URL('../scripts/dictation-ctl', import.meta.url).pathname;

// As hyprwhspr does it: "processing" is written before the recording file goes.
for (const [name, language] of [['hyprwhspr', 'en'], ['hyprwhspr-id', 'id']]) {
  test(`dictation-ctl: ${name} is followed until its text is typed`, { timeout: 10000 }, async (t) => {
    const runtime = mkdtempSync(join(tmpdir(), 'dictation-'));
    const file = (which) => join(runtime, name, which);
    mkdirSync(join(runtime, name));
    const child = spawn(script, ['waybar'], { env: { ...process.env, XDG_RUNTIME_DIR: runtime } });
    t.after(async () => {
      child.kill();
      await once(child, 'exit');
      rmSync(runtime, { recursive: true });
    });
    const lines = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
    const next = async () => JSON.parse((await lines.next()).value).alt;

    assert.equal(await next(), 'idle');
    writeFileSync(file('visualizer_state'), 'recording');
    writeFileSync(file('recording_status'), 'true');
    assert.equal(await next(), language);
    writeFileSync(file('visualizer_state'), 'processing');
    rmSync(file('recording_status'));
    assert.equal(await next(), 'transcribing');
    writeFileSync(file('recording_status'), 'true');
    assert.equal(await next(), language, 'a new recording comes first');
    rmSync(file('recording_status'));
    assert.equal(await next(), 'transcribing');
    writeFileSync(file('visualizer_state'), 'success');
    assert.equal(await next(), 'idle');
  });
}

/** A home with these units installed; what is asked of hyprwhspr is written to `asked`. */
function laptop(t, { second, shared }) {
  const home = mkdtempSync(join(tmpdir(), 'dictation-'));
  t.after(() => rmSync(home, { recursive: true }));
  for (const folder of ['bin', 'run/hyprwhspr', 'run/hyprwhspr-id', '.config/hyprwhspr-id']) mkdirSync(join(home, folder), { recursive: true });
  if (shared) symlinkSync(join(home, '.config/hyprwhspr-id'), join(home, '.config/hyprwhspr'));
  else mkdirSync(join(home, '.config/hyprwhspr'));
  const program = (name, text) => writeFileSync(join(home, 'bin', name), `#!/bin/sh\n${text}\n`, { mode: 0o755 });
  program('systemctl', `case "$*" in *LoadState*) echo ${second} ;; *is-active*hyprwhspr-id*) [ ${second} = loaded ] ;; esac`);
  program('notify-send', '');
  for (const name of ['hyprwhspr', 'hyprwhspr-id']) program(name, `echo "${name} $*" >> "${home}/asked"`);
  const env = { ...process.env, HOME: home, XDG_CONFIG_HOME: join(home, '.config'), XDG_RUNTIME_DIR: join(home, 'run'), PATH: `${home}/bin:${process.env.PATH}` };
  const run = (...args) => spawnSync(script, args, { env, encoding: 'utf8' });
  return {
    run,
    record: (name) => writeFileSync(join(home, 'run', name, 'recording_status'), 'true'),
    asked: () => readFileSync(join(home, 'asked'), 'utf8').trim().split('\n'),
    first: () => JSON.parse(spawnSync('timeout', ['0.5', script, 'waybar'], { env, encoding: 'utf8' }).stdout.split('\n')[0]),
  };
}

test('dictation-ctl: with two instances each click has its own', (t) => {
  const both = laptop(t, { second: 'loaded' });
  both.run('toggle', 'id');
  both.run('toggle', 'en');
  assert.deepEqual(both.asked(), ['hyprwhspr-id record toggle', 'hyprwhspr record toggle']);
  assert.equal(both.first().single, undefined);
  assert.match(both.first().tooltip, /right: English/);
  both.record('hyprwhspr');
  assert.equal(both.run('status').stdout, 'en\n');
  assert.equal(both.run('toggle', 'id').status, 1, 'not two microphones at once');
});

test('dictation-ctl: systemd that does not answer changes nothing', (t) => {
  const both = laptop(t, { second: '""' });
  both.run('toggle', 'en');
  assert.deepEqual(both.asked(), ['hyprwhspr record toggle']);
  assert.equal(both.first().single, undefined);
});

for (const [shared, language] of [[true, 'id'], [false, 'en']]) {
  test(`dictation-ctl: the only instance answers to both clicks, as ${language}`, (t) => {
    const one = laptop(t, { second: 'not-found', shared });
    assert.equal(one.first().single, true);
    one.run('toggle', 'id');
    one.record('hyprwhspr');
    assert.equal(one.run('status').stdout, `${language}\n`);
    assert.equal(one.first().alt, language);
    one.run('toggle', 'id');
    one.run('toggle', 'en');
    one.run('cancel');
    assert.deepEqual(one.asked(), [...Array(3).fill('hyprwhspr record toggle'), 'hyprwhspr record cancel']);
  });
}
