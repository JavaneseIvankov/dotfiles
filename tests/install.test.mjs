import test from 'node:test';
import assert from 'node:assert/strict';
import { chmodSync, copyFileSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const script = new URL('../install.sh', import.meta.url).pathname;
const menus = 'dotfiles/scripts/fuzzel-utils';

/** Runs install.sh in an empty home, where git, go and make are only written down. */
function install(t, { git = 0, make = 0, menusPresent = false, activitywatch = false, systemctl = 0, kitty } = {}) {
  const home = mkdtempSync(join(tmpdir(), 'install-'));
  t.after(() => rmSync(home, { recursive: true, force: true }));
  const bin = join(home, 'bin');
  mkdirSync(bin);
  mkdirSync(join(home, menus), { recursive: true });
  copyFileSync(script, join(home, 'dotfiles/install.sh'));
  if (kitty !== undefined) { mkdirSync(join(home, '.config/kitty'), { recursive: true }); writeFileSync(join(home, '.config/kitty/kitty.conf'), kitty); }
  if (menusPresent) writeFileSync(join(home, menus, 'Makefile'), 'install:\n');
  for (const tool of ['bash', 'mkdir', 'ln', 'rm', 'mv', 'basename', 'dirname'])
    symlinkSync(execFileSync('bash', ['-c', `type -P ${tool}`], { encoding: 'utf8' }).trim(), join(bin, tool));
  const fake = (name, body) => {
    writeFileSync(join(bin, name), `#!${join(bin, 'bash')}\necho "${name} $*" >> "${home}/calls"\n${body}\n`);
    chmodSync(join(bin, name), 0o755);
  };
  fake('git', git ? `exit ${git}` : `: > "${home}/${menus}/Makefile"`);
  fake('go', 'exit 0');
  fake('systemctl', `exit ${systemctl}`);
  if (activitywatch) {
    const aw = join(home, '.local/share/activitywatch');
    mkdirSync(join(aw, 'aw-server-rust'), { recursive: true });
    for (const program of ['aw-server-rust/aw-server-rust', 'aw-awatcher']) writeFileSync(join(aw, program), '', { mode: 0o755 });
  }
  fake('make', `exit ${make}`);
  const run = spawnSync(join(bin, 'bash'), [join(home, 'dotfiles/install.sh')], { env: { HOME: home, PATH: bin }, encoding: 'utf8' });
  const calls = existsSync(join(home, 'calls')) ? readFileSync(join(home, 'calls'), 'utf8') : '';
  return { ...run, calls, kittyConf: join(home, '.config/kitty/kitty.conf'), last: lstatSync(join(home, '.gitconfig'), { throwIfNoEntry: false })?.isSymbolicLink() ?? false };
}

test('install.sh: an empty home gets the menus and every link', (t) => {
  const run = install(t);
  assert.equal(run.status, 0, run.stderr);
  assert.match(run.calls, /git .*submodule update --init scripts\/fuzzel-utils/);
  assert.match(run.calls, /make .*install/);
  assert.ok(run.last);
});

test('install.sh: menus that cannot be fetched do not stop the rest', (t) => {
  const run = install(t, { git: 1 });
  assert.equal(run.status, 0, run.stderr);
  assert.doesNotMatch(run.calls, /make/);
  assert.match(run.stdout, /gh auth setup-git/);
  assert.ok(run.last);
});

test('install.sh: menus that do not build do not stop the rest', (t) => {
  const run = install(t, { make: 2 });
  assert.equal(run.status, 0, run.stderr);
  assert.ok(run.last);
});

test('install.sh: menus that are already there are left on their branch', (t) => {
  const run = install(t, { menusPresent: true });
  assert.equal(run.status, 0, run.stderr);
  assert.doesNotMatch(run.calls, /git/);
  assert.match(run.calls, /make .*install/);
});

test('install.sh: ActivityWatch is enabled only where it is installed', (t) => {
  assert.doesNotMatch(install(t).calls, /systemctl/);
  const run = install(t, { activitywatch: true });
  assert.equal(run.status, 0, run.stderr);
  assert.match(run.calls, /systemctl --user enable --now aw-server-rust\.service aw-awatcher\.service/);
});

test('install.sh: ActivityWatch that does not start does not stop the rest', (t) => {
  const run = install(t, { activitywatch: true, systemctl: 1 });
  assert.equal(run.status, 0, run.stderr);
  assert.match(run.stdout, /ActivityWatch not enabled/);
  assert.ok(run.last);
});

test('install.sh: a kitty.conf of this machine stays, a missing one is linked', (t) => {
  const own = install(t, { kitty: 'font_size 13\n' });
  assert.equal(own.status, 0, own.stderr);
  assert.equal(readFileSync(own.kittyConf, 'utf8'), 'font_size 13\n');
  assert.match(own.stdout, /globinclude/);
  assert.ok(lstatSync(install(t).kittyConf).isSymbolicLink());
});
