import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, mkdirSync, readFileSync, rmSync,
  writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const helper = fileURLToPath(new URL('../rex/cursor-sessions.mjs',
  import.meta.url));

test('discovers all projects without history writes', () => {
  const home = mkdtempSync(join(tmpdir(), 'rex-cursor-'));
  try {
    const cwd = join(home, "project 'quoted'; $name");
    const other = join(home, 'other');
    const unrelated = join(home, 'unrelated');
    mkdirSync(unrelated);
    const env = { ...process.env, HOME: home };
    const list = (from = unrelated) => JSON.parse(execFileSync(
      process.execPath, [helper, from],
      { env, cwd: from, encoding: 'utf8' },
    ));
    assert.deepEqual(list(), { items: [], directories: {} });
    assert.ok(!existsSync(join(home, '.cursor')));
    const root = (workspace) => join(home, '.cursor', 'chats',
      createHash('md5').update(resolve(workspace)).digest('hex'));
    const make = (workspace, id, created, updated, title, extra) => {
      mkdirSync(workspace, { recursive: true });
      const dir = join(root(workspace), id);
      mkdirSync(dir, { recursive: true });
      const data = { schemaVersion: 1, cwd: workspace, title,
        createdAtMs: Date.parse(created),
        updatedAtMs: Date.parse(updated),
        hasConversation: true, secret: 'PRIVATE_CANARY', ...extra };
      writeFileSync(join(dir, 'meta.json'), JSON.stringify(data));
      writeFileSync(join(dir, 'store.db'), 'untouched database');
      writeFileSync(join(dir, 'store.db-wal'), 'untouched WAL');
      return dir;
    };
    const sameId = '11111111-1111-4111-8111-111111111111';
    const oldId = '22222222-2222-4222-8222-222222222222';
    const oldPath = make(cwd, oldId,
      '2025-01-01', '2025-04-01', 'Older\nchat');
    const newPath = make(cwd, sameId, '2025-02-01', '2025-02-01', '');
    const otherPath = make(other, sameId,
      '2025-03-01', '2025-03-01', 'Other workspace');
    make(cwd, '--help', '2025-03-01', '2025-03-01', 'Invalid ID');
    const skipped = [
      { cwd: undefined }, { cwd: 'relative' },
      { hasConversation: false }, { isSubagent: true },
    ];
    skipped.forEach((extra, index) => {
      make(cwd, `44444444-4444-4444-8444-44444444444${index}`,
        '2025-05-01', '2025-05-01', 'Skipped', extra);
    });
    const gone = join(home, 'deleted project');
    make(gone, sameId, '2025-05-01', '2025-05-01', 'Deleted project');
    rmSync(gone, { recursive: true });
    const badDir = join(root(cwd),
      '33333333-3333-4333-8333-333333333333');
    mkdirSync(badDir);
    writeFileSync(join(badDir, 'meta.json'), 'broken JSON');
    const tracked = [oldPath, newPath, otherPath].flatMap((dir) =>
      ['meta.json', 'store.db', 'store.db-wal'].map((file) =>
        join(dir, file)));
    const before = tracked.map((path) => readFileSync(path));
    const result = list();
    assert.deepEqual(result.items.map((item) => item.id),
      [oldPath, otherPath, newPath]);
    assert.equal(result.items[0].title, 'Older chat');
    assert.equal(result.items[0].detail, '2025-04-01');
    assert.equal(result.items[1].subtitle, other);
    assert.equal(result.items[2].title, 'Untitled Cursor chat');
    assert.deepEqual(result.directories, {
      [oldPath]: cwd, [otherPath]: other, [newPath]: cwd,
    });
    assert.deepEqual(list(cwd), result);
    assert.deepEqual(list(home), result);
    assert.ok(!JSON.stringify(result).includes('PRIVATE_CANARY'));
    tracked.forEach((path, index) => {
      assert.deepEqual(readFileSync(path), before[index]);
    });

    const badHome = join(home, 'bad-home');
    const broken = join(badHome, '.cursor', 'chats', 'bucket', sameId);
    mkdirSync(broken, { recursive: true });
    writeFileSync(join(broken, 'meta.json'), 'broken JSON');
    const failure = spawnSync(process.execPath, [helper, unrelated], {
      env: { ...env, HOME: badHome }, encoding: 'utf8',
    });
    assert.equal(failure.status, 1);
    assert.match(failure.stderr, /format may differ/);
  } finally {
    rmSync(home, { recursive: true, force: true });
  }
});
