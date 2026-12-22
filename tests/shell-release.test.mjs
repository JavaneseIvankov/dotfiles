import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync, execFileSync } from 'node:child_process';
import { cpSync, chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

// Runs against a throwaway repository and release directory; never the real ones.
function setup(t) {
  const dir = mkdtempSync(join(tmpdir(), 'shell-release-'));
  t.after(() => execFileSync('sh', ['-c', 'chmod -R u+w "$1"; rm -rf -- "$1"', 'sh', dir]));
  const repo = join(dir, 'repo');
  for (const d of ['scripts', 'quickshell', 'tests']) mkdirSync(join(repo, d), { recursive: true });
  cpSync(fileURLToPath(new URL('../scripts/shell-release.sh', import.meta.url)), join(repo, 'scripts/shell-release.sh'));
  writeFileSync(join(repo, 'tests/run-tests.sh'), '#!/bin/sh\ncd "$(dirname "$0")/.." && ! grep -q broken quickshell/shell.qml\n');
  chmodSync(join(repo, 'tests/run-tests.sh'), 0o755);
  const git = (...a) => execFileSync('git', ['-C', repo, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid', '-c', 'commit.gpgsign=false', ...a], { encoding: 'utf8' }).trim();
  git('init', '-q');
  const commit = (text) => {
    writeFileSync(join(repo, 'quickshell/shell.qml'), text);
    git('add', '-A');
    git('commit', '-qm', text);
    return git('rev-parse', '--short=12', 'HEAD');
  };
  const base = join(dir, 'data');
  const run = (...a) => spawnSync(join(repo, 'scripts/shell-release.sh'), a, { encoding: 'utf8', env: { ...process.env, SHELL_RELEASE_DIR: base } });
  const daily = () => readFileSync(join(base, 'current/shell.qml'), 'utf8');
  return { repo, base, commit, run, daily };
}

test('promote, edit, promote again, then roll back and forward', (t) => {
  const s = setup(t);
  const v1 = s.commit('one');
  assert.equal(s.run('promote').status, 0);
  writeFileSync(join(s.repo, 'quickshell/shell.qml'), 'half-finished edit');
  assert.equal(s.daily(), 'one', 'editing the repository must not touch the daily version');
  s.commit('two');
  assert.equal(s.run('promote').status, 0);
  assert.equal(s.daily(), 'two');
  assert.equal(s.run('rollback').status, 0);
  assert.equal(s.daily(), 'one');
  assert.match(s.run('status').stdout, new RegExp(`daily: ${v1}`));
  assert.equal(s.run('rollback').status, 0);
  assert.equal(s.daily(), 'two');
  assert.deepEqual(readdirSync(s.base).sort(), ['current', 'previous', 'releases'], 'no staging leftovers');
});

test('a version that fails its tests never becomes the daily one', (t) => {
  const s = setup(t);
  s.commit('good');
  assert.equal(s.run('promote').status, 0);
  s.commit('broken');
  const result = s.run('promote');
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /tests failed/);
  assert.equal(s.daily(), 'good');
  assert.ok(!existsSync(join(s.base, 'previous')));
});

test('uncommitted edits are never released', (t) => {
  const s = setup(t);
  s.commit('committed');
  writeFileSync(join(s.repo, 'quickshell/shell.qml'), 'broken and uncommitted');
  assert.equal(s.run('promote').status, 0);
  assert.equal(s.daily(), 'committed');
});

test('rollback without a previous version explains itself', (t) => {
  const s = setup(t);
  s.commit('only');
  s.run('promote');
  const result = s.run('rollback');
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /no previous version/);
  assert.equal(s.daily(), 'only');
});

test('restarts the shell only when it is running', (t) => {
  const s = setup(t);
  const bin = join(s.repo, '../bin');
  const log = join(s.repo, '../systemctl.log');
  mkdirSync(bin);
  // Stands in for systemctl: answers is-active with $ACTIVE, records the rest.
  writeFileSync(join(bin, 'systemctl'), `#!/bin/sh\ncase "$*" in *is-active*) exit "$ACTIVE";; esac\necho "$*" >> '${log}'\n`);
  chmodSync(join(bin, 'systemctl'), 0o755);
  const env = { ...process.env, PATH: `${bin}:${process.env.PATH}`, XDG_DATA_HOME: join(s.repo, '../data-home') };
  delete env.SHELL_RELEASE_DIR;
  const promote = (active) => spawnSync(join(s.repo, 'scripts/shell-release.sh'), ['promote'], { encoding: 'utf8', env: { ...env, ACTIVE: active } });

  s.commit('one');
  const first = promote('4'); // what systemctl returns for a unit that does not exist
  assert.equal(first.status, 0, first.stderr);
  assert.ok(!existsSync(log));
  s.commit('two');
  assert.equal(promote('0').status, 0);
  assert.equal(readFileSync(log, 'utf8'), '--user restart dotfiles-shell.service\n');
});
