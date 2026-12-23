import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';

const repo = new URL('..', import.meta.url).pathname;

// Someone else's manual, and what LaTeX once left behind. Nothing reads these.
const ALLOWED = ['elephant-doc.md', 'nvim/main.fdb_latexmk', 'nvim/main.fls', 'nvim/main.log', 'tests/'];

test('no config names a home folder: another user name must work too', () => {
  const found = execFileSync('git', ['ls-files', '-z'], { cwd: repo, encoding: 'utf8' }).split('\0')
    .filter((file) => file && !ALLOWED.some((allowed) => file.startsWith(allowed)));
  const grep = (files) => {
    try {
      return execFileSync('grep', ['-nIHE', '/home/[a-z_][a-z0-9_-]*', '--', ...files], { cwd: repo, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
    } catch (error) {
      return error.stdout;
    }
  };
  assert.equal(grep(found), '', 'write $HOME or ~ instead');
});
