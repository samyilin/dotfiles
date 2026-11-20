import { readdir, readFile, stat } from 'node:fs/promises';
import { homedir } from 'node:os';
import { isAbsolute, join } from 'node:path';

const chatId = /^[a-f\d]{8}(?:-[a-f\d]{4}){3}-[a-f\d]{12}$/i;

async function main() {
  // shortcut: private Cursor CLI sidecars; recheck after CLI updates.
  const root = join(homedir(), '.cursor', 'chats');
  let buckets;
  try {
    buckets = await readdir(root, { withFileTypes: true });
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    buckets = [];
  }
  const records = [];
  let unreadable = 0;
  for (const bucket of buckets) {
    if (!bucket.isDirectory()) continue;
    const bucketPath = join(root, bucket.name);
    let entries;
    try {
      entries = await readdir(bucketPath, { withFileTypes: true });
    } catch (error) {
      if (error.code !== 'ENOENT') unreadable++;
      continue;
    }
    for (const entry of entries) {
      if (!entry.isDirectory() || !chatId.test(entry.name)) continue;
      const path = join(bucketPath, entry.name);
      try {
        const meta = JSON.parse(await readFile(join(path, 'meta.json'),
          'utf8'));
        // shortcut: no cwd; open legacy chats in Cursor first.
        if (!meta || meta.hasConversation !== true ||
            meta.isSubagent === true ||
            !Number.isFinite(meta.createdAtMs) ||
            typeof meta.cwd !== 'string' || !isAbsolute(meta.cwd)) {
          continue;
        }
        const [store, workspace] = await Promise.all([
          stat(join(path, 'store.db')), stat(meta.cwd),
        ]);
        // Rex silently falls back to home for nonexistent working dirs.
        if (!store.isFile() || !workspace.isDirectory()) continue;
        const updated = Number.isFinite(meta.updatedAtMs) &&
          meta.updatedAtMs > 0 ? meta.updatedAtMs : store.mtimeMs;
        const date = new Date(updated);
        if (!Number.isFinite(date.getTime())) continue;
        records.push({
          id: path,
          cwd: meta.cwd,
          title: typeof meta.title === 'string' && meta.title.trim()
            ? meta.title.replace(/\s+/g, ' ').trim().slice(0, 120)
            : 'Untitled Cursor chat',
          date,
        });
      } catch (error) {
        if (error.code !== 'ENOENT') unreadable++;
      }
    }
  }
  if (!records.length && unreadable) {
    throw new Error(
      'Cannot read Cursor history; its format may differ',
    );
  }
  // shortcut: newest 2,000 chats only; add paging if needed.
  // shortcut: active chats included; add tracking to exclude them.
  const visible = records.sort((a, b) => b.date - a.date)
    .slice(0, 2000);
  const items = visible.map((record) => ({
    id: record.id,
    title: record.title,
    subtitle: record.cwd,
    detail: record.date.toISOString().slice(0, 10),
    icon: 'terminal',
  }));
  const directories = Object.fromEntries(
    visible.map((record) => [record.id, record.cwd]),
  );
  process.stdout.write(JSON.stringify({ items, directories }));
}

await main().catch((error) => {
  const message = String(error.message || error)
    .replace(/[\x00-\x1f\x7f-\x9f]/g, '');
  console.error(`Cursor session list: ${message}`);
  process.exitCode = 1;
});
