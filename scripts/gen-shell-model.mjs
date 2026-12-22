#!/usr/bin/env node
// Generate quickshell models from the semantic keymap SSOT (specs/keymaps.md).
// Build-time only: QML never parses markdown at runtime.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
export const REPO_ROOT = resolve(HERE, '..');
export const SSOT_PATH = resolve(REPO_ROOT, 'specs/keymaps.md');
export const OUT_DIR = resolve(REPO_ROOT, 'quickshell/generated');

/** Split a markdown table row on unescaped pipes. */
function splitRow(line) {
  const cells = [];
  let cur = '';
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '\\' && line[i + 1] === '|') { cur += '|'; i++; continue; }
    if (ch === '|') { cells.push(cur); cur = ''; continue; }
    cur += ch;
  }
  cells.push(cur);
  return cells.map((c) => c.trim()).filter((c, i) => !(i === 0 && c === '') && !(i === cells.length - 1 && c === ''));
}

function unescapeCell(s) {
  return s.replace(/\\\|/g, '|').trim();
}

/** Remove markdown code ticks around a cell value. */
function stripTicks(s) {
  return unescapeCell(s).replace(/\`/g, '').trim();
}

/** Extract the section body between a heading and the next same-or-higher heading. */
function sectionBody(md, headingPattern) {
  const lines = md.split('\n');
  let start = -1;
  let level = 0;
  for (let i = 0; i < lines.length; i++) {
    const m = /^(#+)\s+(.*)$/.exec(lines[i]);
    if (!m) continue;
    if (headingPattern.test(m[2])) { start = i + 1; level = m[1].length; break; }
  }
  if (start === -1) return null;
  const body = [];
  for (let i = start; i < lines.length; i++) {
    const m = /^(#+)\s+/.exec(lines[i]);
    if (m && m[1].length <= level) break;
    body.push(lines[i]);
  }
  return body;
}

/** Section 2: capability provider table -> role token map. */
export function parseRoles(md) {
  const body = sectionBody(md, /^2\.\s/);
  if (!body) throw new Error('Section 2 (Capability Providers & Semantic Roles) not found');
  const tokens = {};
  const order = [];
  for (const line of body) {
    if (!/^\s*\|/.test(line)) continue;
    const cells = splitRow(line);
    if (cells.length < 3) continue;
    const m = /^\`(\$[A-Z0-9_]+)\`$/.exec(cells[0]);
    if (!m) continue;
    const token = m[1];
    tokens[token] = {
      token,
      description: unescapeCell(cells[1] ?? ''),
      provider: stripTicks(cells[2] ?? ''),
      notes: stripTicks(cells[3] ?? ''),
    };
    order.push(token);
  }
  if (order.length === 0) throw new Error('Section 2 contained no role tokens');
  return { order, tokens };
}

const TREE_RE = /^((?:[\u2502 ]   )*)(?:[\u251c\u2514]\u2500\u2500 )\[(.+?)\] \u279c (.+)$/;

/** Parse a leaf action notation from the text after "Label: ". */
export function parseAction(label, actionText) {
  if (actionText == null) {
    const scale = /^Scale\s+([0-9.]+)\s+\(/.exec(label);
    if (scale) return { kind: 'scale', arg: scale[1] };
    return null;
  }
  const text = actionText.trim();
  const call = /^([a-z_]+)\(\$([A-Z0-9_]+)\)$/.exec(text);
  if (call) return { kind: call[1], role: '$' + call[2] };
  const literal = /^([a-z_]+)\(([a-z][\w.-]*)\)$/.exec(text);
  if (literal) return { kind: literal[1], arg: literal[2] };
  const colon = /^([a-z]+):([a-z_]+)(?:\(([a-z_]+)\))?/.exec(text);
  if (colon) {
    const action = { kind: colon[1], arg: colon[2] };
    if (colon[3]) action.arg = colon[3];
    return action;
  }
  return null;
}

/** Section 5.1: action notation -> exact shell command. */
export function parseCommands(md) {
  const body = sectionBody(md, /^5\.1\.\s/);
  if (!body) throw new Error('Section 5.1 (Perintah Eksekusi Leader) not found');
  const commands = {};
  for (const line of body) {
    if (!/^\s*\|/.test(line)) continue;
    const cells = splitRow(line);
    const action = /^\`(.+)\`$/.exec(cells[0] ?? '');
    const command = /^\`(.+)\`$/.exec(cells[1] ?? '');
    if (!action || !command) continue;
    if (action[1] in commands) throw new Error('duplicate command row: ' + action[1]);
    commands[action[1]] = command[1];
  }
  return commands;
}

/** Row key in Section 5.1 for a leaf: its notation without the trailing human note. */
function commandKey(action, actionText) {
  return actionText == null ? action.kind + ':' + action.arg : actionText.trim().split(/\s/)[0];
}

/** Section 5: leader tree fenced block -> nested node tree. */
export function parseLeader(md) {
  const body = sectionBody(md, /^5\.\s/);
  if (!body) throw new Error('Section 5 (Hierarchical Chord / Leader Key Tree) not found');
  const fenceStart = body.findIndex((l) => /^\s*\`\`\`/.test(l));
  if (fenceStart === -1) throw new Error('Section 5 has no fenced tree block');
  const fenceEnd = body.findIndex((l, i) => i > fenceStart && /^\s*\`\`\`/.test(l));
  const block = body.slice(fenceStart + 1, fenceEnd === -1 ? undefined : fenceEnd);

  const commands = parseCommands(md);
  let trigger = null;
  const tm = /\$LEADER\s*\((.+?)\)/.exec(block[0] ?? '');
  if (tm) trigger = tm[1];

  const root = { kind: 'submenu', key: null, label: 'Leader', children: [] };
  const stack = [{ depth: -1, node: root }];

  for (const line of block) {
    const m = TREE_RE.exec(line);
    if (!m) continue;
    const depth = m[1].length / 4;
    const key = m[2].trim();
    const rest = m[3].trim();
    const sep = rest.indexOf(': ');
    const label = sep === -1 ? rest : rest.slice(0, sep);
    const actionText = sep === -1 ? null : rest.slice(sep + 2);
    const node = { kind: 'submenu', key, label, children: [] };
    node._actionText = actionText;
    while (stack.length && stack[stack.length - 1].depth >= depth) stack.pop();
    stack[stack.length - 1].node.children.push(node);
    stack.push({ depth, node });
  }

  // classify: nodes with children are submenus; leaves carry parsed actions
  const classify = (node) => {
    if (node.children.length > 0) {
      node.kind = 'submenu';
      delete node._actionText;
      for (const c of node.children) classify(c);
      return;
    }
    node.kind = 'action';
    const action = parseAction(node.label, node._actionText);
    if (action) {
      node.action = action;
      const command = commands[commandKey(action, node._actionText)];
      if (command) node.command = command;
    }
    delete node._actionText;
    delete node.children;
  };
  for (const c of root.children) classify(c);
  return { trigger, root };
}

/** Section 3: direct-binding tables -> flat hotkey list (for later overlay surface). */
export function parseHotkeys(md) {
  const body = sectionBody(md, /^3\.\s/);
  if (!body) throw new Error('Section 3 (Core Keymaps) not found');
  const bindings = [];
  for (const line of body) {
    if (!/^\s*\|/.test(line)) continue;
    const cells = splitRow(line);
    if (cells.length < 4) continue;
    const shortcuts = [...cells[0].matchAll(/\`([^\`]+)\`/g)].map((m) => m[1]);
    if (shortcuts.length === 0) continue;
    bindings.push({
      shortcuts,
      intent: stripTicks(cells[1]),
      target: stripTicks(cells[2]),
      description: stripTicks(cells[3]),
    });
  }
  return { bindings };
}

/** Full SSOT -> models transform. Pure function over markdown text. */
export function parseKeymaps(md) {
  return {
    roles: parseRoles(md),
    leader: parseLeader(md),
    hotkeys: parseHotkeys(md),
  };
}

/** Collect every leaf action in the leader tree, flattened. */
export function flattenLeaves(root, path = []) {
  const out = [];
  for (const child of root.children ?? []) {
    const next = [...path, child.key];
    if (child.kind === 'submenu') out.push(...flattenLeaves(child, next));
    else out.push({ path: next, label: child.label, action: child.action ?? null, command: child.command ?? null });
  }
  return out;
}

function main() {
  const check = process.argv.includes('--check');
  const md = readFileSync(SSOT_PATH, 'utf8');
  const models = parseKeymaps(md);
  const missing = flattenLeaves(models.leader.root).filter((l) => !l.command);
  if (missing.length) {
    throw new Error('Section 5.1 has no command for: ' + missing.map((l) => l.path.join(' ') + ' (' + l.label + ')').join(', '));
  }
  const files = {
    'roles.json': JSON.stringify(models.roles, null, 2) + '\n',
    'leader.json': JSON.stringify(models.leader, null, 2) + '\n',
    'hotkeys.json': JSON.stringify(models.hotkeys, null, 2) + '\n',
  };
  if (check) {
    let drift = false;
    for (const [name, text] of Object.entries(files)) {
      let onDisk = '';
      try { onDisk = readFileSync(resolve(OUT_DIR, name), 'utf8'); } catch {}
      if (onDisk !== text) { console.error('drift: ' + name); drift = true; }
    }
    process.exit(drift ? 1 : 0);
  }
  mkdirSync(OUT_DIR, { recursive: true });
  for (const [name, text] of Object.entries(files)) {
    writeFileSync(resolve(OUT_DIR, name), text);
    console.log('wrote quickshell/generated/' + name);
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
