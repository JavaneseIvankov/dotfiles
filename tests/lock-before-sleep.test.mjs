import test from 'node:test';
import assert from 'node:assert/strict';
import { chmodSync, existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const root = new URL('..', import.meta.url).pathname;

/** Runs the script with stand-ins: the real swaylock would lock this very screen. */
function lock(t, { already = false, works = () => true }) {
  const dir = mkdtempSync(join(tmpdir(), 'lock-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const fake = (name, body) => { writeFileSync(join(dir, name), `#!/bin/sh\n${body}\n`); chmodSync(join(dir, name), 0o755); };
  if (already) writeFileSync(join(dir, 'locked'), '');
  fake('loginctl', `[ -e "${dir}/locked" ] && echo yes || echo no`);
  fake('notify-send', `echo notified >> "${dir}/calls"`);
  fake('swaylock', `echo "$*" >> "${dir}/calls"\ncase "$*" in *--config*) ${works('plain') ? 'sleep 0.3; touch' : ':'} "${dir}/locked";; *) ${works('usual') ? 'sleep 0.3; touch' : ':'} "${dir}/locked";; esac`);
  const began = Date.now();
  const run = spawnSync(join(root, 'scripts/lock-before-sleep'), { env: { ...process.env, PATH: `${dir}:/usr/bin:/bin`, XDG_SESSION_ID: 'test' }, encoding: 'utf8' });
  const calls = existsSync(join(dir, 'calls')) ? readFileSync(join(dir, 'calls'), 'utf8').trim().split('\n') : [];
  return { status: run.status, calls, took: Date.now() - began, covered: existsSync(join(dir, 'locked')) };
}

test('returns only once the screen is covered, without a grace period', (t) => {
  const run = lock(t, {});
  assert.equal(run.status, 0);
  assert.ok(run.covered && run.took >= 300);
  assert.equal(run.calls.length, 1);
  assert.match(run.calls[0], /--grace 0\b/);
});

test('a locked screen is left alone', (t) => {
  const run = lock(t, { already: true });
  assert.deepEqual([run.status, run.calls], [0, []]);
});

test('a plain lock screen takes over when the usual one fails', (t) => {
  const run = lock(t, { works: (which) => which === 'plain' });
  assert.equal(run.status, 0);
  assert.match(run.calls[1], /--config \/dev\/null/);
});

test('says so when nothing works, before logind stops waiting', (t) => {
  const run = lock(t, { works: () => false });
  assert.equal(run.status, 1);
  assert.ok(run.calls.includes('notified'));
  assert.ok(run.took < 4800, `took ${run.took} ms`);
});

test('the service waits for the script and leaves the lock screen alone when it stops', () => {
  const unit = readFileSync(join(root, 'systemd/user/lock-before-sleep.service'), 'utf8');
  assert.match(unit, /^ExecStart=\/usr\/bin\/swayidle -w before-sleep /m);
  assert.match(unit, /^KillMode=process$/m);
});
