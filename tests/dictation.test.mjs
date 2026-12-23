import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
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
