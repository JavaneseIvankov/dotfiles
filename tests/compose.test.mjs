import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// What a line in the "Now" panel means (quickshell/utils/Compose.js).
const plain = (path) => readFileSync(new URL(`../quickshell/utils/${path}`, import.meta.url), 'utf8').replace(/^\.(pragma|import) .*$/gm, '');
const Dates = new Function(`${plain('vendor/chrono.js')}; return { Chrono };`)();
const { compose, isLater, stamp, stretch } = new Function('Dates', `${plain('Compose.js')}; return { compose, isLater, stamp, stretch };`)(Dates);

const at = new Date(2026, 11, 25, 14, 50).getTime(); // a Friday
const known = { projects: ['Client Work', 'Thesis', 'Home Lab', 'Home Repairs'], running: true };
const free = { ...known, running: false };
const read = (line, about = known) => compose(line, at, about);
const on = (day, time = -1) => ({ day, time });
function each(cases, about) {
  for (const [line, wanted] of Object.entries(cases)) {
    const found = read(line, about);
    for (const key in wanted) assert.deepEqual(found[key], wanted[key], `"${line}" -> ${key}, all: ${JSON.stringify(found)}`);
  }
}

test('a length is read at the end only', () => each({
  'thesis chapter 2 50m': { title: 'thesis chapter 2', minutes: 50 },
  'proposal 1h30': { title: 'proposal', minutes: 90 },
  'proposal 1.5h': { minutes: 90 },
  'write 2 hours': { title: 'write', minutes: 120 },
  'write 1 hour 30 minutes': { title: 'write', minutes: 90 },
  'write for 45 min': { title: 'write', minutes: 45 },
  'review until 16:00': { title: 'review', minutes: 70 },
  'review until 4pm': { minutes: 70 },
  'review until 16': { title: 'review', minutes: 70 },
  'review until midnight': { title: 'review', minutes: 550 },
  '50m': { title: '', minutes: 50 },
  'thesis chapter 12': { title: 'thesis chapter 12', minutes: 0 },
  'run 10m cable test': { title: 'run 10m cable test', minutes: 0 },
  'review until 14:00': { title: 'review until', minutes: 0 },
  'review in 2 hours': { title: 'review', minutes: 0, due: on(0, 1010) },
}));

test('days and times', () => each({
  'tomorrow send the proposal': { title: 'send the proposal', due: on(1), scheduled: null, loose: true },
  'send the proposal friday': { title: 'send the proposal', due: on(7) },
  'send it next monday': { title: 'send it', due: on(3) },
  'send it next saturday': { due: on(8) },
  'send it this sunday': { title: 'send it', due: on(2) },
  'send it friday of next week': { title: 'send it', due: on(7) },
  'pay rent next week': { title: 'pay rent', due: on(7) },
  'pay rent day after tomorrow': { title: 'pay rent', due: on(2) },
  'pay rent the day after tomorrow': { title: 'pay rent', due: on(2) },
  'pay rent in 3 weeks': { title: 'pay rent', due: on(21) },
  'report 12 jan': { title: 'report', due: on(18) },
  'report jan 12': { title: 'report', due: on(18) },
  'report january 1st': { title: 'report', due: on(7) },
  'report 3/1': { due: on(9) }, // the day before the month
  'report 2026-12-28': { due: on(3) },
  'report 2026-12-20': { title: 'report 2026-12-20', due: null },
  'report in 3 days': { title: 'report', due: on(3) },
  'report 3 days from now': { title: 'report', due: on(3) },
  'report at the end of the month': { title: 'report', due: on(6) },
  'fix it this weekend': { title: 'fix it', due: on(1) },
  'fix it tonight': { title: 'fix it', due: on(0) },
  'fix it tonight at 8': { title: 'fix it', due: on(0, 1200) },
  'fix it tomorrow morning': { title: 'fix it', due: on(1) },
  'fix it tomorrow at noon': { title: 'fix it', due: on(1, 720) },
  'call the bank tomorrow 14:00': { title: 'call the bank', due: on(1, 840) },
  'call the bank 14:00 tomorrow': { title: 'call the bank', due: on(1, 840) },
  'call the bank tomorrow at 2pm': { title: 'call the bank', due: on(1, 840) },
  'meeting 8pm': { title: 'meeting', due: on(0, 1200) },
  'standup 09:00': { due: on(1, 540) },
  'meeting friday with bob': { title: 'meeting friday with bob', due: null },
  'friday report': { title: 'friday report', due: null },
  '"meeting friday" 30m': { title: 'meeting friday', due: null, minutes: 30 },
}));

test('what the library takes for a date stays in the name', () => {
  for (const line of ['save the money', 'plan the day', 'call may', 'report january 32', 'report 31 feb', 'report last friday', 'finish this week', 'read 1984', 'thesis chapter 2', 'three wishes',
    'bump v1.2', 'work on the shell', 'every day counts']) each({ [line]: { title: line, due: null, scheduled: null, minutes: 0 } });
  each({
    'thesis chapter 2 tomorrow': { title: 'thesis chapter 2', due: on(1) }, 'top 12 friday': { title: 'top 12', due: on(7) },
    'review the notes of monday tomorrow': { title: 'review the notes of monday', due: on(1) },
  });
});

test('Indonesian is a name like any other', () => {
  for (const line of ['kirim proposal besok', 'bayar kos minggu', 'rapat jumat', 'nulis 2 jam', 'lari tiap hari', 'jeda', 'beres', 'santai', 'atur', 'ulang']) {
    each({ [line]: { kind: 'task', title: line, due: null, scheduled: null, minutes: 0, every: '' } });
  }
});

test('a day is the last one, unless it is said that it is planned then', () => {
  for (const line of ['x monday', 'x due monday', 'x due on monday', 'x by 28 dec', 'x before monday', 'x must be done by monday', 'x deadline monday', 'x due in 3 days']) {
    each({ [line]: { title: 'x', due: on(3), scheduled: null, loose: line === 'x monday' } });
  }
  for (const line of ['x scheduled monday', 'x scheduled for monday', 'x schedule monday', 'x on monday', 'x start monday', 'x starting on 28 dec', 'x begin on monday']) {
    each({ [line]: { title: 'x', due: null, scheduled: on(3), loose: false } });
  }
  each({
    'send the report start tomorrow due friday': { title: 'send the report', due: on(7), scheduled: on(1) },
    'send the report due friday 14:00 start tomorrow': { due: on(7, 840), scheduled: on(1) },
    'send the report due friday starting tomorrow at 9am 50m': { due: on(7), scheduled: on(1, 540), minutes: 50 },
    'send the report tomorrow due friday': { title: 'send the report', due: on(7), scheduled: on(1), loose: false },
    'send the report start tomorrow friday': { due: on(7), scheduled: on(1), loose: false },
    'x due 17:00': { title: 'x', due: on(0, 1020), scheduled: null },
    'x start 4pm': { title: 'x', due: null, scheduled: on(0, 960) },
    'x tomorrow friday': { title: 'x tomorrow', due: on(7) },
    'run every day tomorrow': { title: 'run', due: null, scheduled: on(1) },
    'report every monday due wednesday': { due: on(5), scheduled: on(3) },
  });
});

test('what comes back', () => each({
  'proposal 1h 20m': { title: 'proposal', minutes: 80 },
  'proposal 1h 20 pages': { title: 'proposal 1h 20 pages', minutes: 0 },
  'run every day': { title: 'run', every: 'every day', due: null, scheduled: on(0) },
  'weekly review every monday': { title: 'weekly review', every: 'every week on Monday', said: 'every Monday', scheduled: on(3) },
  'clean up every 2 weeks': { title: 'clean up', every: 'every 2 weeks' },
  'call home each sunday': { title: 'call home', every: 'every week on Sunday', scheduled: on(2) },
  'pay rent every month': { every: 'every month' },
  'standup every weekday 10:00': { title: 'standup', every: 'every weekday', scheduled: on(1, 600) },
  'weekly review every monday 10:00': { scheduled: on(3, 600) },
}));

test('symbols are those of TaskNotes, anywhere in the line', () => {
  each({
    'send invoice +client tomorrow !': { title: 'send invoice', projects: ['Client Work'], due: on(1), priority: 'high' },
    '+thesis read chapter 3 !!': { title: 'read chapter 3', projects: ['Thesis'], priority: 'highest' },
    'x +[[Client Work]]': { title: 'x', projects: ['Client Work'] },
    'x +client-work': { projects: ['Client Work'] },
    'buy cable #errand @town': { title: 'buy cable', tags: ['errand'], contexts: ['town'] },
    'answer the mail important': { title: 'answer the mail', priority: 'high' },
    'x medium priority': { title: 'x', priority: 'medium' }, 'x lowest priority': { priority: 'lowest' }, 'x low priority': { priority: 'low' },
    'mail a@b.com': { title: 'mail a@b.com', contexts: [] },
    'wow! really': { title: 'wow! really', priority: '' },
  });
  each({ 'x +nothing tomorrow': { title: 'x +nothing', projects: [], due: on(1), choices: null } });
});

test('a project that is not clear yet is offered', () => {
  assert.deepEqual(read('x +home').choices, { from: 2, names: ['Home Lab', 'Home Repairs'] });
  assert.deepEqual(read('x +').choices.names, known.projects);
  assert.equal(read('x +home tomorrow').choices, null, 'the line went on');
  assert.deepEqual(read('x +homel').projects, ['Home Lab']);
  assert.equal(read('+', free).choices.names.length, 4);
});

test('when it began', () => each({
  'fix the clock -20m': { title: 'fix the clock', ago: 20 },
  'fix the clock from 14:20': { title: 'fix the clock', ago: 30 },
  'fix the clock 20m ago 50m': { title: 'fix the clock', ago: 20, minutes: 50 },
  'fix the clock now': { title: 'fix the clock', fresh: true, ago: 0 },
  'fix the clock from 15:20': { title: 'fix the clock', ago: 0, due: on(0, 920) },
}));

test('a minus is when it began', () => {
  each({
    'x -14:20': { title: 'x', ago: 30 }, 'x -2:20': { title: 'x', ago: 30 }, 'x -2pm': { title: 'x', ago: 50 }, 'x -9:00': { title: 'x', ago: 350 }, 'x -14:50': { title: 'x', ago: 0, fresh: true },
    'x -14:20 25m': { title: 'x', ago: 30, minutes: 25 }, 'x 25m -14:20': { title: 'x', ago: 30, minutes: 25 }, 'x due friday -14:20': { title: 'x', ago: 30, due: on(7) },
    'chapter 2 -14:20': { title: 'chapter 2', ago: 30 }, 'go on -14:20': { kind: 'resume', ago: 30 },
    // More than twelve hours, a number alone, from one time to another, and in quotes: a name.
    'x -15:20': { title: 'x -15:20', due: null }, 'x -2am': { title: 'x -2am' }, 'x -02:20': { title: 'x -02:20' }, 'covid -19': { title: 'covid -19', ago: 0 }, 'x -14.20': { title: 'x -14.20' },
    'x "-14:20"': { title: 'x -14:20', ago: 0 },
  });
  const night = new Date(2026, 11, 26, 1, 10).getTime();
  assert.deepEqual(['x -23:00', 'x -11pm', 'x -11:00', 'x -0:30'].map((line) => compose(line, night, known).ago), [130, 130, 130, 40], 'before midnight');
  // Alone it is about what runs.
  each({ '-': { kind: 'earlier', minutes: 10 }, '-10m': { kind: 'earlier', minutes: 10 }, '-20': { kind: 'earlier', minutes: 20 }, '-14:20': { kind: 'earlier', minutes: 0, ago: 30 }, '-15:20': { kind: 'task', title: '-15:20' } });
  each({ '-10m': { kind: 'task', title: '', ago: 10 }, '-14:20': { kind: 'task', title: '', ago: 30 }, '-20': { kind: 'task', title: '-20' } }, free);
});

test('times that have been, for what was forgotten', () => {
  const time = (day, hours, minutes = 0) => new Date(2026, 11, day, hours, minutes).getTime();
  const span = (since, until) => ({ since, until });
  each({
    'thesis 13:00-14:00': { title: 'thesis', span: span(time(25, 13), time(25, 14)), due: null, ago: 0 }, 'thesis 13:00 - 14:00': { title: 'thesis', span: span(time(25, 13), time(25, 14)) },
    'thesis 9:00 -14:20': { title: 'thesis', span: span(time(25, 9), time(25, 14, 20)) }, 'thesis 1pm-2pm': { title: 'thesis', span: span(time(25, 13), time(25, 14)) },
    'thesis 1-2pm': { title: 'thesis', span: span(time(25, 13), time(25, 14)) }, 'thesis 11-1pm': { title: 'thesis', span: span(time(25, 11), time(25, 13)) },
    'thesis 1:00-2:00': { title: 'thesis', span: span(time(25, 13), time(25, 14)) }, '13:00-14:00': { title: '', span: span(time(25, 13), time(25, 14)) },
    'thesis 13:00-14:00 +thesis !': { title: 'thesis', span: span(time(25, 13), time(25, 14)), projects: ['Thesis'], priority: 'high' },
    'thesis 14:00-14:50': { title: 'thesis', span: span(time(25, 14), time(25, 14, 50)) },
    // Not over yet, too long ago, or for a day: the times are part of the name.
    'meeting 15:00-16:00': { title: 'meeting 15:00-16:00', span: null, due: null }, 'meeting 14:00-15:00': { title: 'meeting 14:00-15:00', span: null, due: null },
    'x 01:00-02:00': { title: 'x 01:00-02:00', span: null }, 'meeting tomorrow 13:00-14:00': { span: null }, 'meeting 13:00-14:00 tomorrow': { title: 'meeting 13:00-14:00', span: null, due: on(1) },
    'x 14:00-13:45': { title: 'x 14:00-13:45', span: null }, 'x 13:00-12:45': { title: 'x 13:00-12:45', span: null },
    'read pages 10-14': { title: 'read pages 10-14', span: null }, 'chapter 2 -2pm': { title: 'chapter 2', ago: 50, span: null }, 'x "13:00-14:00"': { title: 'x 13:00-14:00', span: null },
  });
  const night = time(26, 0, 30);
  assert.deepEqual(compose('x 23:00-23:45', night, known).span, span(time(25, 23), time(25, 23, 45)), 'last night');
  assert.deepEqual(compose('x 23:00-00:15', night, known).span, span(time(25, 23), time(26, 0, 15)), 'over midnight');
  // The line of what is there already: near when that was, however long ago.
  const entry = span(time(25, 1) + 5000, time(25, 2) + 7000);
  assert.deepEqual(stretch('report monday 01:00-02:00 ', at, entry).span, entry, 'the seconds stay');
  assert.equal(stretch('report monday 01:00-02:00 ', at, entry).title, 'report monday', 'nothing else is read');
  assert.deepEqual(stretch('x 01:00-01:30', at, entry).span, span(entry.since, time(25, 1, 30)));
  assert.deepEqual(stretch('x 00:30-02:00', at, entry).span, span(time(25, 0, 30), entry.until));
  assert.deepEqual(['x', 'x 13:00', ''].map((line) => stretch(line, at, entry)), Array(3).fill(null));
  // Without a name before them the times come first, which is how a gap is filled.
  assert.deepEqual(['01:00-02:00 ', '01:00-02:00  thesis  chapter 2 ', ' 01:00-02:00 x'].map((line) => { const it = stretch(line, at, entry); return [it.title, it.span.since === entry.since, line.slice(...it.marks[0]).trim()]; }),
    [['', true, '01:00-02:00'], ['thesis chapter 2', true, '01:00-02:00'], ['x', true, '01:00-02:00']]);
  assert.deepEqual([stretch('01:00-02:00 x 01:10-01:20', at, entry).title, stretch('01:00-02:0', at, entry)], ['01:00-02:00 x', null], 'the times at the end count');
});

test('what is there gets another time of its own day, or none', () => {
  const time = (day, hours, minutes = 0) => new Date(2026, 11, day, hours, minutes).getTime(), told = (then) => `${new Date(then).getDate()} ${new Date(then).toTimeString().slice(0, 5)}`;
  const moved = (from, until, now = at) => (line) => { const it = stretch(`x ${line}`, now, { since: from, until }); return it.span ? `${told(it.span.since)} - ${told(it.span.until)}` : it.why; };
  const cases = (read, wanted) => assert.deepEqual(Object.fromEntries(Object.keys(wanted).map((line) => [line, read(line)])), wanted);
  // At 14:50: it is not over yet, and yesterday was not meant.
  cases(moved(time(25, 13), time(25, 14)), {
    '13:00-15:00': '15:00 is still to come', '15:00-16:00': '16:00 is still to come', '1:00-3:00': '3:00 is still to come', '1-3pm': '3pm is still to come', '14:00-02:00': '02:00 is still to come',
    '13:00-12:45': '12:45 is not after 13:00', '13:00-13:00': '13:00 is not after 13:00', '9:30-9:00': '9:00 is not after 9:30', '08:00-23:00': 'that is more than 12 hours',
    '13:00-14:50': '25 13:00 - 25 14:50', '12:45-14:00': '25 12:45 - 25 14:00', '11:00-1:00': '25 11:00 - 25 13:00', '08:00-08:30': '25 08:00 - 25 08:30', '23:50-00:40': '00:40 is still to come',
  });
  cases(moved(time(25, 0, 10), time(25, 0, 40), time(25, 1)), { '23:50-00:40': '24 23:50 - 25 00:40' });
  // Late in the evening something of the same morning is nearer to tomorrow.
  cases(moved(time(25, 23), time(25, 23, 30), time(25, 23, 50)), { '08:00-08:30': '25 08:00 - 25 08:30', '23:00-00:30': '00:30 is still to come' });
  // Of last night, in the morning.
  cases(moved(time(24, 22), time(24, 23), time(25, 9)), { '22:00-00:30': '24 22:00 - 25 00:30', '09:30-10:00': '24 09:30 - 24 10:00', '9:30-10:00': '24 21:30 - 24 22:00' });
  // What ran all night is longer than anything that can be typed, and can still be cut.
  cases(moved(time(24, 20), time(25, 10)), { '20:00-10:00': '24 20:00 - 25 10:00', '20:00-22:00': '24 20:00 - 24 22:00', '20:00-10:30': '10:30 is not after 20:00' });
});

test('what is over since a while', () => {
  each({
    'done -20m': { kind: 'done', ended: 20 }, 'finished -14:20': { kind: 'done', ended: 30 }, 'drop -5m': { kind: 'drop', ended: 5 }, 'pause -20m': { kind: 'break', minutes: 0, line: '', ended: 20 },
    'break 15m -20m': { kind: 'break', minutes: 15, ended: 20 }, 'pause -2pm: figure 3': { kind: 'break', line: 'figure 3', ended: 50 },
    'away after 30m': { kind: 'set', name: 'away', value: 30 }, 'away after off': { kind: 'set', name: 'away', value: 0 }, 'ActivityWatch off': { kind: 'set', name: 'watch', value: false }, 'activitywatch on': { kind: 'set', name: 'watch', value: true },
    'away after lunch': { kind: 'task', title: 'away after lunch' }, 'activitywatch': { kind: 'task', title: 'activitywatch' },
    // The same said in full. The clock is at 14:50.
    'done 20m ago': { kind: 'done', ended: 20 }, 'pause since 14:20': { kind: 'break', minutes: 0, ended: 30 }, 'pause from 14:20': { kind: 'break', ended: 30 }, 'stop at 15:10': { kind: 'task', title: 'stop' }, 'break 15:30': { kind: 'task' }, 'break 1:20': { kind: 'task' }, 'break until 15:30 figure 3': { kind: 'task' }, 'break 15 -20m': { kind: 'break', minutes: 15, ended: 20 },
    'break 15': { kind: 'break', minutes: 15 }, 'break for 15m': { kind: 'break', minutes: 15 }, 'pause for 1 hour: figure 3': { kind: 'break', minutes: 60, line: 'figure 3' }, 'rest for 20': { kind: 'break', minutes: 20 },
    'break until 15:30': { kind: 'break', minutes: 40 }, 'pause until 3:30': { kind: 'break', minutes: 40 }, 'break till 3.30': { kind: 'break', minutes: 40 }, 'go on for 15': { kind: 'resume', minutes: 15 }, 'not working until 9am': { kind: 'quiet', minutes: 1090 }, 'break until 9am': { kind: 'task' }, 'break until 4pm: lunch': { kind: 'break', minutes: 70, line: 'lunch' },
    'not working 30': { kind: 'quiet', minutes: 30 }, 'not working until 20:00': { kind: 'quiet', minutes: 310 }, 'not working for 2 hours': { kind: 'quiet', minutes: 120 }, 'go on 15': { kind: 'resume', minutes: 15 },
    'break 15 eggs': { kind: 'task', title: 'break 15 eggs' }, 'break until 14:00': { kind: 'task' }, 'stop at the bakery': { kind: 'task', title: 'stop at the bakery' }, '"break 15"': { kind: 'task', title: 'break 15' },
    'done -15:20': { kind: 'task', title: 'done -15:20' }, 'log': { kind: 'log' }, 'log the bug': { kind: 'task', title: 'log the bug' },
  });
});

test('what has been is never a last day', () => {
  for (const said of ['since 15:20', 'since 23:00', 'since yesterday', 'since friday', 'since this morning', 'an hour ago', 'half an hour ago', '2 days ago', 'started 14:20', 'started at 2pm'])
    each({ [`x ${said}`]: { title: `x ${said}`, due: null, scheduled: null, ago: 0 } });
  each({ 'get started tomorrow': { title: 'get started', due: on(1) }, 'x from 15:20': { title: 'x', due: on(0, 920) } });
});

test('orders are a line of their own', () => {
  each({
    '+': { kind: 'more', minutes: 10 }, '+25': { kind: 'more', minutes: 25 }, '+ 1h': { kind: 'more', minutes: 60 },
    'add 15 minutes': { kind: 'more', minutes: 15 }, 'extend by 5m': { kind: 'more', minutes: 5 }, '5m more': { kind: 'more', minutes: 5 }, '10 more minutes': { kind: 'task' },
    'break': { kind: 'break', minutes: 0, line: '' }, 'rest 15m': { kind: 'break', minutes: 15 },
    'pause: fix figure 3': { kind: 'break', line: 'fix figure 3' }, 'break 10m: read page 4': { kind: 'break', minutes: 10, line: 'read page 4' },
    'break up the task': { kind: 'task', title: 'break up the task' }, 'stop motion video': { kind: 'task' },
    'go on': { kind: 'resume' }, 'go on from 14:20': { kind: 'resume', ago: 30, fresh: false }, 'continue 20m ago 25m': { kind: 'resume', ago: 20, minutes: 25 },
    'go on now': { kind: 'resume', fresh: true, ago: 0 }, 'resume 25m': { kind: 'resume', minutes: 25, ago: 0 },
    'continue the report 25m': { kind: 'task', title: 'continue the report', minutes: 25 }, 'go on friday': { kind: 'task', title: 'go' }, 'go on now !': { kind: 'task', title: 'go on' }, 'finished': { kind: 'done' }, 'drop': { kind: 'drop' }, 'cancel the order': { kind: 'task' },
    'not working': { kind: 'quiet', minutes: 60 }, 'not working 2 hours': { kind: 'quiet', minutes: 120 },
    'remind me every 5m': { kind: 'set', name: 'every', value: 5 }, 'remind off': { kind: 'set', name: 'every', value: 0 }, 'ask after 0': { kind: 'set', name: 'ask', value: 0 }, 'remind every 5': { kind: 'set', name: 'every', value: 5 },
    'ask after 30m': { kind: 'set', name: 'ask', value: 30 }, 'usually 45m': { kind: 'set', name: 'limit', value: 45 },
    'time format 1:20': { kind: 'set', name: 'time', value: 'clock' }, 'time format as 0:42': { kind: 'set', name: 'time', value: 'clock' },
    'time format 1h 20m': { kind: 'set', name: 'time', value: 'words' }, 'time format 42m': { kind: 'set', name: 'time', value: 'words' },
    'time format of the api 20m': { kind: 'task', title: 'time format of the api', minutes: 20 },
    'remind mom 5m': { kind: 'task', title: 'remind mom', minutes: 5 },
    '> kitty font idea': { kind: 'park', title: 'kitty font idea' }, 'note: a, b': { kind: 'park', title: 'a, b' },
  });
  each({ '+10m': { kind: 'task', title: '+10m' } }, free);
});

test('every mark is on its own, and what is not marked is the name', () => {
  for (const line of ['fix the bar clock -10m 45m', 'a tomorrow 14:00 30m !', 'b due monday +client !!  #x', '  tomorrow   send  "x 5m"  1h ']) {
    const { marks, title } = read(line);
    marks.sort((a, b) => a[0] - b[0]).forEach(([from, to], i) => {
      assert.ok(to > from && (!i || from >= marks[i - 1][1]), `${line}: ${JSON.stringify(marks)}`);
      assert.equal(line.slice(from, to), line.slice(from, to).trim());
    });
    assert.ok(!/\s{2}/.test(title));
  }
  assert.deepEqual(read('').marks, []);
});

test('later is not now, and the vault gets a date', () => {
  const later = (line) => isLater(read(line), at);
  assert.deepEqual(['x', 'x 50m', 'x today', 'x 16:00', 'x tomorrow', 'x due fri', 'x every day', 'x start today due fri'].map(later), [false, false, false, true, true, true, true, false]);
  assert.equal(stamp(read('x tomorrow at 2pm').due, at), '2026-12-26T14:00');
  assert.equal(stamp(read('x start 12 jan').scheduled, at), '2027-01-12');
  assert.equal(stamp(read('x').due, at), '');
});

test('the line of a task that is there is no order, and may have a day that is over', () => {
  const task = { ...known, task: true };
  each({
    'done': { kind: 'task', title: 'done' }, 'break 10m': { kind: 'task', title: 'break', minutes: 10 }, 'reset': { kind: 'task' },
    'x due 2026-12-20': { title: 'x', due: on(-5) }, 'x scheduled 2026-12-24 09:00 due 2026-12-25': { due: on(0), scheduled: on(-1, 540) },
    'fix the clock from 14:20': { title: 'fix the clock', ago: 0 },
  }, task);
  assert.equal(stamp(read('x due 2026-12-20', task).due, at), '2026-12-20');
  each({ 'reset': { kind: 'resets' }, 'reset the router': { kind: 'task', title: 'reset the router' } });
});
