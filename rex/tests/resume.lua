-- Run: luajit rex/tests/resume.lua
local dir = debug.getinfo(1, 'S').source:sub(2):match('^(.*)/')
local actions, state, window, picker_title = {}
local helper = dir .. '/../rex/pi-sessions.mjs'
local expected_node_prefix
local cwd = "/tmp/project 'quoted'; $name"
local path = "/tmp/session 'quoted'; $name.jsonl"
local directory = '/tmp/recorded project'
local item = { id = path, subtitle = 'assistant: Latest reply' }

rex = {
  action = function(spec) actions[spec.name] = spec end,
  block = {
    call = function(creator, method, args)
      assert(creator == 'com.superlogical.terminal')
      assert(method == 'process' and args.block_id == 'origin')
      if state == 'process' then return nil, 'process failed' end
      if state == 'missing_cwd' then return {} end
      if state == 'child' then return { child = { cwd = cwd } } end
      return { foreground = { cwd = cwd } }
    end,
  },
  exec = function(argv, opts)
    assert(argv[1] == 'node' and argv[2] == helper)
    assert(argv[3] == cwd and opts.cwd == cwd and opts.timeout == 20)
    assert(opts.env.PATH:find('/opt/homebrew/bin', 1, true))
    assert(opts.env.PATH:find('/pi-node/current/bin', 1, true))
    if expected_node_prefix then
      assert(
        opts.env.PATH:sub(1, #expected_node_prefix)
          == expected_node_prefix,
        'empty XDG Node PATH'
      )
    end
    if state == 'exec' then return nil, 'node missing' end
    return {
      ok = state ~= 'exit' and state ~= 'deadline',
      stderr = state == 'deadline' and '' or 'listing failed',
      stdout = 'json',
    }
  end,
  json = {
    decode = function(text)
      assert(text == 'json')
      if state == 'json' then return nil, 'invalid JSON' end
      if state == 'shape' then return { items = { item } } end
      return {
        items = state == 'empty' and {} or { item },
        directories = { [path] = directory },
      }
    end,
  },
  ui = {
    pick = function(opts)
      assert(opts.items[1] == item)
      assert(opts.title == picker_title)
      if state == 'cancel' then return nil, 'cancelled' end
      if state == 'timeout' then return nil, 'timeout' end
      if state == 'invalid' then return '/not-offered.jsonl' end
      return path
    end,
  },
  layout = { block = function(spec) return { block = spec } end },
  session = {
    new_window = function(spec)
      if state == 'window' then return nil, 'window failed' end
      window = spec
      return { window_id = 'new' }
    end,
  },
}
dofile(dir .. '/../rex/resume.lua')
local function run(mode, name)
  state, window = mode, nil
  picker_title = name == 'cursor_resume'
      and 'Resume Cursor session — All projects'
    or ('Resume Pi session — ' .. cwd)
  return actions[name].run({ block_id = 'origin' })
end
local apps = {
  {
    name = 'pi_resume',
    label = 'Pi',
    helper = 'pi-sessions.mjs',
    command = 'pi',
    flag = '--session',
  },
  {
    name = 'cursor_resume',
    label = 'Cursor',
    helper = 'cursor-sessions.mjs',
    command = 'agent',
    flag = '--resume',
  },
}
for _, app in ipairs(apps) do
  helper = dir .. '/../rex/' .. app.helper
  assert(actions[app.name].title == app.label .. ': Resume Session…')
  assert(run('ok', app.name).window_id == 'new')
  assert(window.window_label == app.label)
  assert(
    window.layout.block.flavor == 'com.superlogical.terminal.shell'
  )
  assert(window.layout.block.options.cwd == directory)
  local argv = window.layout.block.options.command
  assert(argv[1] == app.command and argv[2] == app.flag)
  if app.name == 'cursor_resume' then
    assert(#argv == 5 and argv[3] == path:match('[^/]+$'))
    assert(argv[4] == '--workspace' and argv[5] == directory)
  else
    assert(#argv == 3 and argv[3] == path)
  end
  assert(run('child', app.name).window_id == 'new')
  assert(run('cancel', app.name) == nil and window == nil)
  for mode, message in pairs({
    process = 'process failed',
    missing_cwd = 'Cannot determine',
    exec = 'node missing',
    exit = 'listing failed',
    deadline = 'Could not list ' .. app.label .. ' sessions',
    json = 'invalid JSON',
    shape = 'Invalid ' .. app.label .. ' session list',
    empty = 'No saved ' .. app.label .. ' sessions',
    timeout = 'timeout',
    invalid = 'Unknown ' .. app.label .. ' session',
    window = 'window failed',
  }) do
    local ok, err = pcall(run, mode, app.name)
    assert(not ok and err:find(message, 1, true), mode)
    assert(window == nil, mode)
  end
end
-- Rex's Lua runtime omits LuaJIT's leading @ on source paths.
local getinfo, getenv = debug.getinfo, os.getenv
local rex_source = { source = '/tmp/r/resume.lua' }
debug.getinfo = function() return rex_source end
os.getenv = function(key)
  if key == 'XDG_DATA_HOME' then return '' end
  return getenv(key)
end
expected_node_prefix = getenv('HOME')
  .. '/.local/share/pi-node/current/bin:'
dofile(dir .. '/../rex/resume.lua')
debug.getinfo, os.getenv = getinfo, getenv
for _, app in ipairs(apps) do
  helper = '/tmp/r/' .. app.helper
  assert(run('ok', app.name).window_id == 'new')
end
print('Resume pickers: paths, argv, cancellation, and errors OK')
