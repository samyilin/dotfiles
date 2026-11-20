local source = debug.getinfo(1, 'S').source:gsub('^@', '')
local dir = source:match('^(.*)/')
-- GUI servers lack the terminal's Homebrew/managed Node PATH.
local data_home = os.getenv('XDG_DATA_HOME')
if not data_home or data_home == '' then
  data_home = os.getenv('HOME') .. '/.local/share'
end
local node_path = data_home
  .. '/pi-node/current/bin'
  .. ':/opt/homebrew/bin:/usr/local/bin:'
  .. (os.getenv('PATH') or '/usr/bin:/bin')

local function register(app)
  rex.action({
    name = app.name,
    title = app.label .. ': Resume Session…',
    category = app.label,
    run = function(ctx)
      local process, err = rex.block.call(
        'com.superlogical.terminal',
        'process',
        { block_id = ctx.block_id }
      )
      if not process then error(err, 0) end
      local cwd = (process.foreground or {}).cwd
        or (process.child or {}).cwd
      if not cwd then
        error('Cannot determine the terminal directory', 0)
      end

      local result, exec_err = rex.exec(
        { 'node', dir .. '/' .. app.helper, cwd },
        { cwd = cwd, timeout = 20, env = { PATH = node_path } }
      )
      if not result then error(exec_err, 0) end
      if not result.ok then
        error(
          result.stderr ~= '' and result.stderr
            or (
              'Could not list '
              .. app.label
              .. ' sessions (possibly timed out)'
            ),
          0
        )
      end
      local data, decode_err = rex.json.decode(result.stdout)
      if
        type(data) ~= 'table'
        or type(data.items) ~= 'table'
        or type(data.directories) ~= 'table'
      then
        error(
          decode_err or ('Invalid ' .. app.label .. ' session list'),
          0
        )
      end
      if #data.items == 0 then
        error(
          'No saved '
            .. app.label
            .. ' sessions for '
            .. (app.scope or cwd),
          0
        )
      end

      local path, why, detail = rex.ui.pick({
        title = 'Resume '
          .. app.label
          .. ' session — '
          .. (app.scope or cwd),
        placeholder = 'Filter session names',
        items = data.items,
      })
      if path == nil then
        if why == 'cancelled' then return end
        error(detail or (app.label .. ' session picker: ' .. why), 0)
      end

      local directory = data.directories[path]
      if type(directory) ~= 'string' then
        error('Unknown ' .. app.label .. ' session selection', 0)
      end
      local window, window_err = rex.session.new_window({
        window_label = app.label,
        layout = rex.layout.block({
          flavor = 'com.superlogical.terminal.shell',
          options = {
            cwd = directory,
            command = app.command(path, directory),
          },
        }),
      })
      if not window then error(window_err, 0) end
      return window
    end,
  })
end

register({
  name = 'pi_resume',
  label = 'Pi',
  helper = 'pi-sessions.mjs',
  command = function(path) return { 'pi', '--session', path } end,
})
register({
  name = 'cursor_resume',
  label = 'Cursor',
  helper = 'cursor-sessions.mjs',
  scope = 'All projects',
  command = function(path, directory)
    return {
      'agent',
      '--resume',
      path:match('[^/]+$'),
      '--workspace',
      directory,
    }
  end,
})
