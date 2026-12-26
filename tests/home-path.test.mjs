import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, readdirSync } from 'node:fs';
import { join, relative } from 'node:path';

const repo = new URL('..', import.meta.url).pathname;

// Someone else's manual, and what LaTeX once left behind. Nothing reads these.
const ALLOWED = ['elephant-doc.md', 'nvim/main.fdb_latexmk', 'nvim/main.fls', 'nvim/main.log', 'tests/'];

/** The committed files. shell-release.sh tests an export without .git: all of it was committed, except its own log. */
function committed() {
  if (existsSync(join(repo, '.git'))) return execFileSync('git', ['ls-files', '-z'], { cwd: repo, encoding: 'utf8' }).split('\0');
  return readdirSync(repo, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() || entry.isSymbolicLink())
    .map((entry) => relative(repo, join(entry.parentPath, entry.name)))
    .filter((file) => file !== 'test.log');
}

test('no config names a home folder: another user name must work too', () => {
  const found = committed().filter((file) => file && !ALLOWED.some((allowed) => file.startsWith(allowed)));
  const grep = (files) => {
    try {
      return execFileSync('grep', ['-nIHE', '/home/[a-z_][a-z0-9_-]*', '--', ...files], { cwd: repo, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
    } catch (error) {
      return error.stdout;
    }
  };
  assert.ok(found.length > 0, 'no files to check');
  assert.equal(grep(found), '', 'write $HOME or ~ instead');
});
