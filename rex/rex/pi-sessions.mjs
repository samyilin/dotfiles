import { readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const terminalControls = /[\x00-\x08\x0b-\x1f\x7f-\x9f]/g;

async function main() {
  const cwd = process.argv[2];
  if (!cwd) throw new Error('A project directory is required');

  // shortcut: managed Pi installs only; add npm discovery if needed.
  const install = process.env.PI_MANAGED_INSTALL_ROOT ||
    join(homedir(), '.pi', 'agent', 'install');
  const version = (await readFile(
    join(install, 'current-version'), 'utf8',
  )).trim();
  if (!/^[\w.+-]+$/.test(version) ||
      version === '.' || version === '..') {
    throw new Error('Invalid managed Pi version');
  }
  const sdk = join(install, 'releases', version, 'node_modules',
    '@earendil-works', 'pi-coding-agent', 'dist', 'index.js');
  const { SessionManager, SettingsManager, parseSessionEntries } =
    await import(pathToFileURL(sdk).href);

  async function latestMessage(path) {
    const entries = parseSessionEntries(await readFile(path, 'utf8'));
    // In-memory loading avoids migrating saved files.
    const branch = SessionManager.inMemory(cwd, undefined, entries)
      .getBranch();
    for (const entry of branch.reverse()) {
      const message = entry.type === 'message' && entry.message;
      if (!message || !['user', 'assistant'].includes(message.role)) {
        continue;
      }
      const text = typeof message.content === 'string'
        ? message.content
        : (Array.isArray(message.content) ? message.content : [])
          .filter((part) => part?.type === 'text' &&
            typeof part.text === 'string')
          .map((part) => part.text).join('\n');
      if (text.trim()) return { role: message.role, text };
    }
    return null;
  }

  const settings = SettingsManager.create(cwd);
  const sessionDir = process.env.PI_CODING_AGENT_SESSION_DIR ||
    settings.getSessionDir();
  const sessions = await SessionManager.list(cwd, sessionDir);

  // shortcut: newest 2,000 only; add paging if the limit is reached.
  // shortcut: active sessions included; add tracking to exclude them.
  const items = [];
  const directories = {};
  for (const session of sessions.slice(0, 2000)) {
    let preview = '(No text messages)';
    try {
      const message = await latestMessage(session.path);
      if (message) {
        const text = message.text.replace(/\s+/g, ' ').trim();
        preview = `${message.role}: ${text.slice(0, 200)}` +
          (text.length > 200 ? '…' : '');
      }
    } catch (error) {
      if (!['ENOENT', 'EACCES', 'EPERM'].includes(error.code)) {
        throw error;
      }
      preview = '(Preview unavailable)';
    }
    items.push({
      id: session.path,
      title: (session.name || session.firstMessage)
        .replace(/\s+/g, ' ').trim().slice(0, 120),
      subtitle: preview,
      detail: session.modified.toISOString().slice(0, 10),
      icon: 'terminal',
    });
    directories[session.path] = session.cwd || cwd;
  }
  process.stdout.write(JSON.stringify({ items, directories }));
}

await main().catch((error) => {
  const message = String(error.message || error)
    .replace(terminalControls, '');
  console.error(`Pi session picker: ${message}`);
  process.exitCode = 1;
});
