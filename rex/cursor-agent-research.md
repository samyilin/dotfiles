# Cursor Agent resume picker: feasibility

## Findings

- Cursor documents a standalone CLI installation, followed by running
  `agent`. Its installation instructions do not require installing the
  Cursor desktop editor. [Installation][install], [Overview][overview]
- The CLI has an interactive terminal interface and supports selecting
  prior chats using `agent ls`. [Overview][overview], [Usage][usage]
- Resuming a known chat is documented as `agent --resume="chat-id"`.
  `agent resume` and `agent --continue` resume the latest conversation.
  [Overview][overview], [Parameters][parameters]
- `--workspace <path>` selects the workspace; otherwise the CLI uses
  the current working directory. [Usage][usage]
- Authentication supports browser login (`agent login`) or a Cursor
  API key. [Authentication][auth]

## Rex integration

`rex/rex/resume.lua` registers separate Pi and Cursor actions using the
same picker behavior. Cursor's helper is `rex/rex/cursor-sessions.mjs`.
Cursor resumes with `agent --resume <chat-id> --workspace <cwd>`
in the recorded directory. Pi keeps its existing helper, resume flag,
and current-directory scope.

Cursor's picker searches all local CLI project histories independently
of the terminal directory. Rows show project paths and UTC last-update
dates, newest first. Message snippets are omitted; no message blobs are
read. Picker IDs use complete session directories, keeping identical
chat UUIDs in different projects distinct.

## Installed CLI verification

The user installed and authenticated CLI version `2026.11.19-f005e9d`.
The assistant verified authentication and found a saved project chat,
without sending an agent prompt or resuming the conversation.

- `agent ls --help` exposes only a help option, not a JSON history mode.
  The documented `--output-format json` applies to print runs, not `ls`.
  [Parameters][parameters], [Output formats][output]
- The installed ACP implementation does support `session/list`, despite
  its absence from the public ACP page. However, its persisted listing
  reads `~/.cursor/acp-sessions`, not ordinary CLI chats. [ACP][acp]
- CLI history path:
  `~/.cursor/chats/<workspace-hash>/<chat-id>/`.
  The workspace hash is MD5 of `path.resolve(cwd)`, but global discovery
  does not need to reverse it.
- Each chat has a `meta.json` sidecar containing `cwd`, `title`,
  `createdAtMs`, `updatedAtMs`, and `hasConversation`. Subagent records
  may also have `isSubagent: true`.
- Cursor's native all-chat view scans every bucket and reads these
  sidecars, excluding empty chats and subagents. Last-update time falls
  back to the database modification time when missing.
- The Rex reader follows that pattern without writing or backfilling
  anything. It no longer opens SQLite databases. Tests cover discovery
  from unrelated directories, duplicate UUIDs across projects, launch
  arguments, corrupt metadata, and unchanged history file contents.
- Legacy chats without an absolute saved `cwd`, or whose project path
  no longer exists, are skipped instead of using the caller's directory.
  Open legacy chats in Cursor to refresh their metadata.

These storage facts were verified against the installed first-party
bundles `8839.index.js` (paths and serialization), `9976.index.js`
(ACP history listing), and `826.index.js` (native all-chat scanning and
sidecar parsing), plus read-only checks against the local chat. A live
check from home found the existing dotfiles chat with its saved path.
The bundles are under
`~/.local/share/cursor-agent/versions/2026.11.19-f005e9d/`.

This is a private storage format and may change after Cursor updates.
A supported CLI history API would be preferable if one becomes
available.

The investigation used official Cursor docs directly; no background
agent tool was available. Markdown-suffixed CLI URLs returned 404 during
this check. Extensionless URLs with `Accept: text/markdown` returned
the docs.

[install]: https://cursor.com/docs/cli/installation
[overview]: https://cursor.com/docs/cli/overview
[usage]: https://cursor.com/docs/cli/using
[parameters]: https://cursor.com/docs/cli/reference/parameters
[output]: https://cursor.com/docs/cli/reference/output-format
[auth]: https://cursor.com/docs/cli/reference/authentication
[acp]: https://cursor.com/docs/cli/acp
