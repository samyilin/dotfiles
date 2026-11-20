import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { appendFileSync, cpSync, mkdtempSync, mkdirSync, readFileSync,
  rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const helper = fileURLToPath(new URL('../rex/pi-sessions.mjs',
  import.meta.url));

test('previews the active branch without changing sessions', () => {
  const dir = mkdtempSync(join(tmpdir(), 'rex-pi-'));
  try {
    const cwd = join(dir, "project 'quoted'; $name");
    const agent = join(dir, 'agent');
    mkdirSync(cwd, { recursive: true });
    const encoded = `--${cwd.slice(1).replace(/[/\\:]/g, '-')}--`;
    const storage = join(agent, 'sessions', encoded);
    mkdirSync(storage, { recursive: true });
    const make = (id, project, date, name) => {
      const entries = [
        { type: 'session', version: 3, id, cwd: project,
          timestamp: date },
        { type: 'message', id: 'a', parentId: null, timestamp: date,
          message: { role: 'user', content: 'First\nquestion',
            timestamp: Date.parse(date) } },
        { type: 'session_info', id: 'b', parentId: 'a',
          timestamp: date, name },
      ];
      const path = join(storage, `${id}.jsonl`);
      const lines = entries.map((entry) => JSON.stringify(entry));
      writeFileSync(path, lines.join('\n') + '\n');
      return path;
    };
    const older = make('older', cwd, '2025-01-01T00:00:00Z', 'Named');
    const answer = 'Latest\nanswer ' + 'x'.repeat(220);
    const branch = [
      { type: 'message', id: 'c', parentId: 'b', message: {
        role: 'assistant', content: [
          { type: 'thinking', thinking: 'Not a preview' },
          { type: 'text', text: answer },
        ],
      } },
      { type: 'message', id: 'd', parentId: 'c', message: {
        role: 'toolResult', content: 'Not a preview',
      } },
      { type: 'message', id: 'e', parentId: 'd', message: {
        role: 'assistant', content: [{ type: 'toolCall', id: 'call',
          name: 'bash', arguments: {} }],
      } },
      { type: 'message', id: 'f', parentId: 'b', message: {
        role: 'assistant', content: 'Abandoned branch',
      } },
      { type: 'session_info', id: 'g', parentId: 'e', name: 'Named' },
    ].map((entry) => ({ ...entry,
      timestamp: '2025-01-01T00:00:00Z' }));
    appendFileSync(older,
      branch.map((entry) => JSON.stringify(entry)).join('\n') + '\n');
    const olderBefore = readFileSync(older, 'utf8');
    const newer = make('newer', cwd, '2025-02-01T00:00:00Z', '');
    const before = readFileSync(newer, 'utf8');
    writeFileSync(join(storage, 'broken.jsonl'), 'not JSON\n');
    const env = { ...process.env, PI_CODING_AGENT_DIR: agent };
    delete env.PI_CODING_AGENT_SESSION_DIR;
    const list = () => JSON.parse(execFileSync(process.execPath,
      [helper, cwd], { env, cwd, encoding: 'utf8' }));
    const { items, directories } = list();
    assert.deepEqual(items.map((item) => item.id), [newer, older]);
    assert.equal(items[0].title, 'First question');
    assert.equal(items[1].title, 'Named');
    assert.equal(items[0].subtitle, 'user: First question');
    const snippet = answer.replace(/\s+/g, ' ').slice(0, 200) + '…';
    assert.equal(items[1].subtitle, `assistant: ${snippet}`);
    assert.equal(directories[newer], cwd);
    assert.equal(items[0].detail, '2025-02-01');
    assert.equal(readFileSync(newer, 'utf8'), before);
    assert.equal(readFileSync(older, 'utf8'), olderBefore);

    // Previewing an older format must not migrate its file on disk.
    const legacy = make('legacy', cwd, '2024-12-01T00:00:00Z', 'Old');
    const legacyBefore = readFileSync(legacy, 'utf8')
      .replace('"version":3', '"version":2');
    writeFileSync(legacy, legacyBefore);
    const legacyItem = list().items.find((item) => item.id === legacy);
    assert.equal(legacyItem.subtitle, 'user: First question');
    assert.equal(readFileSync(legacy, 'utf8'), legacyBefore);

    // Custom stores must not leak sessions from other projects.
    make('other', dirname(cwd), '2025-03-01T00:00:00Z', 'Other');
    const shared = join(dir, 'shared sessions');
    cpSync(storage, shared, { recursive: true });
    env.PI_CODING_AGENT_SESSION_DIR = shared;
    assert.equal(list().items.length, 3);
    delete env.PI_CODING_AGENT_SESSION_DIR;
    writeFileSync(join(agent, 'settings.json'),
      JSON.stringify({ sessionDir: shared }));
    assert.equal(list().items.length, 3);

  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});
