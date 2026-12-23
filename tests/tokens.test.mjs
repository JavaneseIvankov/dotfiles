import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (path) => readFileSync(new URL('../' + path, import.meta.url), 'utf8');

test('shell colours match the palette Waybar and swaync use', () => {
  const css = Object.fromEntries([...read('waybar/flexoki.css').matchAll(/@define-color\s+([\w-]+)\s+(#[0-9A-Fa-f]{6})/g)]
    .map(([, name, hex]) => [name.replace('-', ''), hex.toUpperCase()]));
  const qml = Object.fromEntries([...read('quickshell/components/Tokens.qml').matchAll(/color (\w+): theme\.\w+ \?\? "(#[0-9A-Fa-f]{6})"/g)]
    .map(([, name, hex]) => [name, hex.toUpperCase()]));
  assert.ok(Object.keys(css).length >= 16);
  assert.deepEqual(qml, css);
});
