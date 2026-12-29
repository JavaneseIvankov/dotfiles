import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

// qmllint looks at what QML asks of a .js file, but not at what one .js file asks of another:
// a name that is not there would only show once that line runs.
const folder = new URL('../quickshell/utils/', import.meta.url);
const files = readdirSync(folder).filter((name) => name.endsWith('.js'));
const text = Object.fromEntries(files.map((name) => [name, readFileSync(new URL(name, folder), 'utf8')]));
const code = Object.fromEntries(files.map((name) => [name, text[name].replace(/\/\/.*$/gm, '').replace(/"(?:[^"\\\n]|\\.)*"/g, '""')]));
const own = Object.fromEntries(files.map((name) => [name, new Set([...text[name].matchAll(/^(?:function|var) (\w+)/gm)].map((found) => found[1]))]));

test('what a rule file takes from another one is there', () => {
  for (const name of files) {
    for (const [, file, as] of text[name].matchAll(/^\.import "([^"]+)" as (\w+)/gm)) {
      if (!own[file]) continue; // vendor/
      for (const [, wanted] of code[name].matchAll(new RegExp(`(?<![.\\w])${as}\\.(\\w+)`, 'g'))) {
        assert.ok(own[file].has(wanted), `${name} uses ${as}.${wanted}, which is not in ${file}`);
      }
    }
  }
});

test('no rule file calls a function that only another one has', () => {
  const all = new Set(files.flatMap((name) => [...own[name]]));
  for (const name of files) {
    const local = new Set([...own[name],
      ...[...code[name].matchAll(/\bfunction (\w+)/g)].map((found) => found[1]),
      ...[...code[name].matchAll(/\bfunction \w*\(([^)]*)\)/g)].flatMap((found) => found[1].split(/,\s*/))]);
    for (const [, called] of code[name].matchAll(/(?<![.\w$])(\w+)\(/g)) {
      assert.ok(local.has(called) || !all.has(called), `${name} calls ${called}(), which it does not have`);
    }
  }
});
