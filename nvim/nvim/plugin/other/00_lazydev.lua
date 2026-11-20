-- Match ~/.config/rex and its real dotfiles path, including new files.
-- Resolve each time to recognize symlinks created after startup.
Config.rex_root = function(path)
  local dir =
    vim.fs.normalize((vim.env.XDG_CONFIG_HOME or '~/.config') .. '/rex')
  local real = vim.uv.fs_realpath(dir) or dir
  path = vim.fs.normalize(path)
  for _, root in ipairs({ dir, real }) do
    local inside = path == root or vim.startswith(path, root .. '/')
    if inside then return real end
  end
end

Config.now(function()
  vim.pack.add({ { src = 'https://github.com/folke/lazydev.nvim' } })
  require('lazydev').setup({
    -- Only Rex opts out; Neovim/plugin browsing keeps lazydev.
    enabled = function(root)
      if Config.rex_root(root) then return false end
      return vim.g.lazydev_enabled ~= false
    end,
    -- Isolate Rex before lazydev can reuse the dotfiles workspace.
    integrations = { lspconfig = false },
  })
end)
