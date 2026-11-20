Config.later(function()
  -- :h lsp-defaults
  vim.pack.add({ { src = 'https://github.com/neovim/nvim-lspconfig' } })
  vim.lsp.config('lua_ls', {
    root_dir = function(buf, on_dir)
      -- Isolate Rex even when dotfiles is the shared Git root.
      local root = Config.rex_root(vim.api.nvim_buf_get_name(buf))
      if not root then
        root = require('lazydev').find_workspace(buf)
        -- Disabled Rex workspaces can still match shared libraries.
        -- Never attach Neovim/plugin code to Rex's Lua 5.1 client.
        if root and Config.rex_root(root) then root = nil end
      end
      local markers = vim.lsp.config.lua_ls.root_markers
      on_dir(root or vim.fs.root(buf, markers))
    end,
    before_init = function(_, config)
      -- Per-client settings leave other open Lua buffers unchanged.
      local root = config.root_dir
      if not root or not Config.rex_root(root) then return end
      config.settings.Lua =
        vim.tbl_deep_extend('force', config.settings.Lua or {}, {
          runtime = { version = 'Lua 5.1' },
          -- Rex supplies this global; it is not a Lua module.
          diagnostics = { globals = { 'rex' } },
          workspace = { checkThirdParty = false },
        })
    end,
  })
  vim.lsp.enable({
    vim.fn.executable('lua-language-server') and 'lua_ls' or nil,
  })
  vim.lsp.codelens.enable(true)
end)
