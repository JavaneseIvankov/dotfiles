import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(fileURLToPath(new URL('..', import.meta.url)), 'quickshell');
const modules = new Map([
  ['.', 'qs'],
  ['utils', 'qs.utils'],
  ['components', 'qs.components'],
  ['modules', 'qs.modules'],
  ['modules/bar', 'qs.modules.bar'],
  ['modules/leader', 'qs.modules.leader'],
  ['services', 'qs.services'],
  ['daemons', 'qs.daemons'],
]);

function readModuleFile(dir) {
  const path = resolve(root, dir, 'qmldir');
  assert.ok(existsSync(path), `missing ${dir}/qmldir`);
  return readFileSync(path, 'utf8');
}

test('every Quickshell layer declares its matching local module URI', () => {
  for (const [dir, uri] of modules) {
    const contents = readModuleFile(dir);
    assert.ok(contents.split(/\r?\n/).includes(`module ${uri}`), `${dir}/qmldir must declare module ${uri}`);
  }
});

test('public module declarations resolve to real QML or JavaScript files', () => {
  for (const [dir] of modules) {
    const contents = readModuleFile(dir);
    for (const line of contents.split(/\r?\n/)) {
      const declaration = /^(?:(singleton)\s+)?([A-Z]\w*)\s+(\d+\.\d+)\s+(\S+)$/.exec(line.trim());
      if (!declaration) continue;
      const file = resolve(root, dir, declaration[4]);
      assert.ok(existsSync(file), `${dir}/qmldir exports missing file ${declaration[4]}`);
    }
  }
  assert.ok(readModuleFile('utils').split(/\r?\n/).includes('Format 1.0 Format.js'), 'qs.utils must export pure Format.js');
});

test('services that own external state are singletons and surfaces do not own sources', () => {
  const singletonNames = ['Config', 'Niri', 'Audio', 'Power', 'Mpd', 'Cpu', 'Memory', 'Temperature', 'Battery', 'Idle', 'Time', 'Tray', 'Screens', 'ShellState'];
  const services = readModuleFile('services');
  for (const name of singletonNames) {
    assert.ok(services.split(/\r?\n/).includes(`singleton ${name} 1.0 ${name}.qml`), `services/qmldir must export ${name} as singleton`);
    const source = readFileSync(resolve(root, 'services', `${name}.qml`), 'utf8');
    assert.ok(source.startsWith('pragma Singleton\n'), `services/${name}.qml must declare pragma Singleton`);
  }

  const surfaceFiles = [];
  function walk(dir) {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      const path = resolve(dir, entry.name);
      if (entry.isDirectory()) walk(path);
      else if (entry.isFile() && entry.name.endsWith('.qml')) surfaceFiles.push(path);
    }
  }
  walk(resolve(root, 'modules'));
  for (const path of surfaceFiles.filter((file) => file.includes(`${resolve(root, 'modules')}/`))) {
    const source = readFileSync(path, 'utf8');
    const executableSource = source.replace(/^\s*\/\/.*$/gm, '');
    assert.doesNotMatch(executableSource, /\bProcess\s*\{|\bTimer\s*\{|\bFileView\s*\{|\bSystemClock\s*\{|\bPowerProfiles\b|\bIdleInhibitor\s*\{|\bSystemTray\b/, `${path} owns an external source`);
  }
});

test('qmllint policy is checked from the Quickshell root without project import flags', () => {
  assert.ok(existsSync(resolve(root, '.qmllint.ini')), 'missing quickshell/.qmllint.ini');
  const runner = readFileSync(resolve(root, '..', 'tests', 'run-tests.sh'), 'utf8');
  assert.match(runner, /export QML_IMPORT_PATH=\"\$QS_IMPORT_ROOT/);
  assert.match(runner, /xargs -0 \"\$QMLLINT\" -E/);
  assert.doesNotMatch(runner, /qmllint[^\n]*-I/);
});

test('shell root only composes screen states, surfaces, and daemon boundaries', () => {
  const shell = readFileSync(resolve(root, 'shell.qml'), 'utf8');
  assert.doesNotMatch(shell, /\bIpcHandler\s*\{/);
  assert.match(shell, /ScreenState\s*\{/);
  assert.match(shell, /model:\s*ShellState\.screens/);
  assert.match(shell, /ShellIpc\s*\{/);
  assert.match(shell, /LeaderIpc\s*\{/);
});

test('runtime QML uses qs module imports instead of quoted directory imports', () => {
  const qmlFiles = [];
  function walk(dir) {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      const path = resolve(dir, entry.name);
      if (entry.isDirectory()) walk(path);
      else if (entry.isFile() && entry.name.endsWith('.qml')) qmlFiles.push(path);
    }
  }
  walk(root);
  for (const path of qmlFiles) {
    const source = readFileSync(path, 'utf8');
    const quotedImports = [...source.matchAll(/^\s*import\s+"([^"]+)"/gm)].map((m) => m[1]);
    assert.deepEqual(quotedImports, [], `${path} still has path imports: ${quotedImports.join(', ')}`);
  }
});
