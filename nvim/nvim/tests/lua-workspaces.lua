-- From nvim/nvim:
-- nvim --headless -u NONE -i NONE -n -l tests/lua-workspaces.lua
local config_dir =
  vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)))
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, 'p')
tmp = assert(vim.uv.fs_realpath(tmp))
local repo, config = tmp .. '/dotfiles', tmp .. '/config'
local rex, nvim = repo .. '/rex/rex', repo .. '/nvim/nvim'
for _, dir in ipairs({ rex, nvim, repo .. '/.git', config }) do
  vim.fn.mkdir(dir, 'p')
end
vim.fn.writefile({}, rex .. '/init.lua')
vim.fn.writefile({}, nvim .. '/init.lua')
vim.fn.writefile({}, nvim .. '/.stylua.toml')
assert(vim.uv.fs_symlink(rex, config .. '/rex'))
assert(vim.uv.fs_symlink(nvim, config .. '/nvim'))
vim.env.XDG_CONFIG_HOME = config

-- Use installed packages without downloads or lockfile changes.
vim.pack.add = function(specs)
  for _, spec in ipairs(specs) do
    vim.cmd.packadd(spec.src:match('/([^/]+)$'))
  end
end
local function immediate(fn) fn() end
_G.Config = { now = immediate, later = immediate }
dofile(config_dir .. '/plugin/other/00_lazydev.lua')
dofile(config_dir .. '/plugin/other/10_nvim-lspconfig.lua')
vim.wait(50)

local lazydev = require('lazydev.config')
local lsp = vim.lsp.config.lua_ls
local function root(path)
  local buf = vim.api.nvim_create_buf(false, false)
  vim.api.nvim_buf_set_name(buf, path)
  local result
  lsp.root_dir(buf, function(dir) result = dir end)
  vim.api.nvim_buf_delete(buf, { force = true })
  return result
end
local rex_paths = { rex, rex .. '/init.lua', config .. '/rex/new.lua' }
for _, path in ipairs(rex_paths) do
  assert(Config.rex_root(path) == rex, path)
  assert(not lazydev.is_enabled(path), path)
end
assert(root(config .. '/rex/init.lua') == rex)
assert(root(rex .. '/new.lua') == rex)
local nvim_root = root(config .. '/nvim/init.lua')
assert(vim.uv.fs_realpath(nvim_root) == nvim)
assert(root(repo .. '/tool.lua') == repo)
assert(not Config.rex_root(repo .. '/rex/rex-other/init.lua'))
assert(lazydev.is_enabled(nvim))
vim.g.lazydev_enabled = false
assert(not lazydev.is_enabled(nvim))
vim.g.lazydev_enabled = nil

-- Neovim/plugin workspaces stay reusable, but cannot absorb Rex.
local workspace = require('lazydev.workspace')
local ws = workspace.get(-2, nvim)
local files = vim.api.nvim_get_runtime_file('lua/lazydev/*.lua', false)
local plugin = assert(files[1])
ws:add(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(plugin))))
assert(root(plugin) == nvim)
workspace.get(-3, repo)
assert(root(config .. '/rex/new.lua') == rex)
assert(not lazydev.integrations.lspconfig)

-- Disabled workspaces can still match the global runtime library.
workspace.get(-4, rex)
for key, value in pairs(workspace.workspaces) do
  if not workspace.is_special(value.root) and value.root ~= rex then
    workspace.workspaces[key] = nil
  end
end
local runtime = vim.env.VIMRUNTIME .. '/lua/vim/lsp.lua'
local runtime_buf = vim.api.nvim_create_buf(false, false)
vim.api.nvim_buf_set_name(runtime_buf, runtime)
assert(require('lazydev').find_workspace(runtime_buf) == rex)
vim.api.nvim_buf_delete(runtime_buf, { force = true })
assert(root(runtime) ~= rex)

for _, dir in ipairs({ rex, config .. '/rex', nvim, repo }) do
  local settings = { Lua = { hint = { enable = true } } }
  lsp.before_init({}, { root_dir = dir, settings = settings })
  assert(settings.Lua.hint.enable)
  if Config.rex_root(dir) then
    assert(settings.Lua.runtime.version == 'Lua 5.1')
    assert(vim.deep_equal(settings.Lua.diagnostics.globals, { 'rex' }))
    assert(settings.Lua.workspace.library == nil)
  else
    assert(settings.Lua.runtime == nil)
  end
end
lsp.before_init({}, { settings = {} })

local home = vim.env.HOME
vim.env.HOME = tmp .. '/home'
local fallback = vim.env.HOME .. '/.config/rex'
vim.fn.mkdir(vim.fs.dirname(fallback), 'p')
assert(vim.uv.fs_symlink(rex, fallback))
vim.env.XDG_CONFIG_HOME = ''
assert(Config.rex_root(fallback .. '/new.lua') == rex, 'empty XDG')
vim.env.XDG_CONFIG_HOME = nil
assert(Config.rex_root(fallback .. '/new.lua') == rex, 'unset XDG')
vim.env.HOME = home
vim.env.XDG_CONFIG_HOME = config
vim.fn.delete(tmp, 'rf')
print('Lua workspaces: symlinks, roots, plugin reuse, and settings OK')
vim.cmd('qa!')
