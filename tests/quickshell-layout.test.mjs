import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(fileURLToPath(new URL('..', import.meta.url)), 'quickshell');
const modules = new Map([
  ['.', 'qs'],
  ['utils', 'qs.utils'],
  ['components', 'qs.components'],
  ['modules', 'qs.modules'],
  ['modules/bar', 'qs.modules.bar'],
  ['modules/calendar', 'qs.modules.calendar'],
  ['modules/focus', 'qs.modules.focus'],
  ['modules/leader', 'qs.modules.leader'],
  ['modules/sidebar', 'qs.modules.sidebar'],
  ['modules/notifications', 'qs.modules.notifications'],
  ['modules/password', 'qs.modules.password'],
  ['modules/picker', 'qs.modules.picker'],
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
  assert.ok(readModuleFile('utils').split(/\r?\n/).includes('ShellConfig 1.0 ShellConfig.js'), 'qs.utils must export pure ShellConfig.js');
});

test('services that own external state are singletons and surfaces do not own sources', () => {
  const services = readModuleFile('services');
  const singletonNames = [...services.matchAll(/^singleton (\w+) /gm)].map(([, name]) => name);
  for (const file of readdirSync(resolve(root, 'services')).filter((name) => name.endsWith('.qml'))) {
    const kind = readFileSync(resolve(root, 'services', file), 'utf8').startsWith('pragma Singleton\n') ? 'singleton ' : '';
    assert.match(services, new RegExp(`^${kind}\\w+ 1\\.0 ${file}$`, 'm'), `services/qmldir must export ${kind}${file}`);
  }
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
    assert.doesNotMatch(executableSource, /\bProcess\s*\{|\bTimer\s*\{|\bFileView\s*\{|\bSystemClock\s*\{|\bPowerProfiles\b|\bIdleInhibitor\s*\{|\bSystemTray\b|\bSocketServer\s*\{/, `${path} owns an external source`);
  }
});

test('services only use each other in one direction, and nothing of what is on screen', () => {
  const source = (dir, file) => readFileSync(resolve(root, dir, file), 'utf8').replace(/^\s*\/\/.*$|\s\/\/ .*$/gm, '').replace(/\bUtils\.\w+/g, '');
  const filesOf = (dir) => readdirSync(resolve(root, dir)).filter((name) => name.endsWith('.qml'));
  for (const dir of ['services', 'daemons']) {
    for (const file of filesOf(dir)) assert.doesNotMatch(source(dir, file), /^import qs\.modules/m, `${dir}/${file}`);
  }
  const names = filesOf('services').map((file) => file.replace('.qml', ''));
  const uses = new Map(names.map((name) => [name, names.filter((other) => other !== name && new RegExp(`(?<![\\w.$"])${other}(?:\\.|\\s*\\{)`).test(source('services', `${name}.qml`)))]));
  const done = new Set();
  function follow(name, path) {
    assert.ok(!path.includes(name), `services go round in a circle: ${[...path, name].join(' -> ')}`);
    if (done.has(name)) return;
    for (const other of uses.get(name)) follow(other, [...path, name]);
    done.add(name);
  }
  names.forEach((name) => follow(name, []));
  assert.ok(uses.get('FocusMode').includes('Focus'), 'the check no longer sees who uses whom');
});

test('runner rejects a Qt 5 qmltestrunner override before running suites', () => {
  const runnerPath = resolve(root, '..', 'tests', 'run-tests.sh');
  const result = spawnSync('bash', [runnerPath, '--check-runner-tool'], {
    encoding: 'utf8',
    env: { ...process.env, QMLTESTRUNNER: '/usr/bin/qmltestrunner' },
  });
  assert.notEqual(result.status, 0);
  assert.match(result.stderr + result.stdout, /Qt 6 qmltestrunner required/);
});

test('Qt 6 lint gate rejects a Qt 5 binary before running suites', () => {
  const runnerPath = resolve(root, '..', 'tests', 'run-tests.sh');
  const result = spawnSync('bash', [runnerPath, '--check-lint-tool'], {
    encoding: 'utf8',
    env: { ...process.env, QMLLINT: '/usr/bin/qmllint' },
  });
  assert.notEqual(result.status, 0);
  assert.match(result.stderr + result.stdout, /Qt 6 qmllint required/);
});

test('smoke exercises status, explicit leader open-close, and fails on QML runtime errors', () => {
  const smoke = readFileSync(resolve(root, '..', 'tests', 'smoke-nested.sh'), 'utf8');
  assert.match(smoke, /call shell status/);
  assert.match(smoke, /call leader open/);
  assert.match(smoke, /call leader close/);
  assert.match(smoke, /ERROR:.*QML|ReferenceError|TypeError/);
});

test('qmllint policy uses default system Qt imports and resolves local qs modules', () => {
  const lintConfig = readFileSync(resolve(root, '.qmllint.ini'), 'utf8');
  assert.doesNotMatch(lintConfig, /AdditionalQmlImportPaths=/);
  const runner = readFileSync(resolve(root, '..', 'tests', 'run-tests.sh'), 'utf8');
  assert.match(runner, /export QML_IMPORT_PATH=\"\$QS_IMPORT_ROOT/);
  assert.match(runner, /find_qt6_tool qmltestrunner/);
  assert.match(runner, /--check-runner-tool/);
  assert.match(runner, /--check-lint-tool/);
  assert.match(runner, /find_qt6_tool qmllint/);
  assert.match(runner, /command -v \"\$candidate\"/);
  assert.match(runner, /\$\{tool\}6/);
  assert.match(runner, /Qt 6 qmllint required/);
  assert.match(runner, /xargs -0 \"\$QMLLINT\" -E/);
  assert.doesNotMatch(runner, /qmllint[^\n]*-I/);
});

test('shell root only composes screen states, surfaces, and daemon boundaries', () => {
  const shell = readFileSync(resolve(root, 'shell.qml'), 'utf8');
  assert.doesNotMatch(shell, /\bIpcHandler\s*\{/);
  assert.match(shell, /ScreenState\s*\{/);
  assert.match(shell, /model:\s*BarState\.shown \? Quickshell\.screens : \[\]/);
  assert.match(shell, /ShellIpc\s*\{/);
  assert.match(shell, /LeaderIpc\s*\{/);
});

test('Niri owns sole event stream and output identity flows from ScreenState into Bar', () => {
  const qmlFiles = [];
  function walk(dir) {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      const path = resolve(dir, entry.name);
      if (entry.isDirectory()) walk(path);
      else if (entry.isFile() && entry.name.endsWith('.qml')) qmlFiles.push(path);
    }
  }
  walk(root);

  const streamOwners = qmlFiles.filter((path) => /\[\s*\"niri\",\s*\"msg\",\s*\"--json\",\s*\"event-stream\"\s*\]/.test(readFileSync(path, 'utf8')));
  assert.deepEqual(streamOwners.map((path) => path.replace(`${root}/`, '')), ['services/Niri.qml']);
  const modulesDir = resolve(root, 'modules');
  for (const path of qmlFiles.filter((file) => file.startsWith(`${modulesDir}/`))) {
    const source = readFileSync(path, 'utf8').replace(/^\s*\/\/.*$/gm, '');
    assert.doesNotMatch(source, /\b(?:Process|Timer)\s*\{/ , `${path} owns process or polling timer`);
  }

  const screenState = readFileSync(resolve(root, 'modules', 'ScreenState.qml'), 'utf8');
  const bar = readFileSync(resolve(root, 'modules', 'bar', 'Bar.qml'), 'utf8');
  assert.match(screenState, /output:\s*screenState\.output/);
  assert.match(bar, /required property string output/);
  assert.match(bar, /screen:\s*modelData/);
  assert.match(bar, /output:\s*bar\.output/);
});

test('what keeps the screen on has its own window, so a hidden bar does not matter', () => {
  const read = (path) => readFileSync(resolve(root, path), 'utf8');
  assert.doesNotMatch(read('services/Idle.qml'), /IdleInhibitor\s*\{/);
  assert.ok(readModuleFile('daemons').split(/\r?\n/).includes('KeepAwake 1.0 KeepAwake.qml'));
  assert.match(read('daemons/KeepAwake.qml'), /PanelWindow\s*\{[^]*IdleInhibitor\s*\{[^}]*window:\s*window/);
  assert.match(read('shell.qml'), /^ {2}KeepAwake \{\}/m);
});

test('sizes come from Tokens, not from numbers in a component', () => {
  for (const dir of ['components', ...[...modules.keys()].filter((name) => name.startsWith('modules'))]) {
    for (const file of readdirSync(resolve(root, dir)).filter((name) => name.endsWith('.qml') && name !== 'Tokens.qml')) {
      const source = readFileSync(resolve(root, dir, file), 'utf8').replace(/\/\/.*$/gm, '');
      const literals = [...source.matchAll(/\b(?:width|height|implicitWidth|implicitHeight|pixelSize|spacing|padding|margins|\w+Margin|x|y|duration):\s*(\d+)\b(?!\s*\))/g)]
        .filter(([, number]) => Number(number) > 1).map(([text]) => text);
      assert.deepEqual(literals, [], `${dir}/${file}`);
      assert.doesNotMatch(source, /#[0-9A-Fa-f]{6}\b/, `${dir}/${file} has a colour of its own`);
    }
  }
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
