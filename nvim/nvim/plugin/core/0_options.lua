-- Most of the options are set in .vimrc
vim.o.confirm = true
-- ui2-only items of 'messagesopt'. maxheight default is already 50.
vim.opt.messagesopt:append('timeout:5000')
-- Diagnostic with virtual text.
vim.diagnostic.config({ virtual_text = true })
-- fold options
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldmethod = 'expr'
vim.o.foldlevel = 99
-- spell
vim.o.spelllang = 'en'
vim.o.spellfile =
  vim.fs.joinpath(vim.fn.stdpath('config'), 'spell', 'en.utf-8.add')
