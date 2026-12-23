rex.action({
  name = 'file_viewer',
  title = 'Open File Viewer',
  description = "Browse files and folders in Rex's built-in viewer",
  category = 'Files',
  keywords = 'file folder browser view preview',
  args = {
    type = 'object',
    properties = {
      path = { type = 'string' },
      direction = {
        type = 'string',
        enum = { 'right', 'left', 'below', 'above' },
      },
    },
    additionalProperties = false,
  },
  run = function(ctx, args)
    local direction = args.direction
      or rex.ui.pick({
        title = 'Place File Viewer',
        items = {
          { id = 'right', title = 'Right' },
          { id = 'left', title = 'Left' },
          { id = 'below', title = 'Below' },
          { id = 'above', title = 'Above' },
        },
      })
    if not direction then return end

    local target_block = ctx.block_id
    if not target_block then
      local view, err = rex.session.view({})
      if err then error(err, 0) end
      for _, window in ipairs(view.windows or {}) do
        if window.window_id == view.active_window_id then
          target_block = window.focused_block_id
          break
        end
      end
    end

    local path = args.path
    if not path and target_block then
      local process = rex.block.call(
        'com.superlogical.terminal',
        'process',
        { block_id = target_block }
      )
      path = process and process.foreground and process.foreground.cwd
    end
    if not path then
      error(
        "Could not determine the focused pane's working directory",
        0
      )
    end

    local horizontal = direction == 'right' or direction == 'left'
    local layout = rex.layout.block({
      flavor = 'com.superlogical.viewer.file',
      options = { path = path },
    })
    local block, err
    if target_block then
      block, err = rex.session.new_split({
        anchor_id = target_block,
        direction = horizontal and 'horizontal' or 'vertical',
        side = (direction == 'right' or direction == 'below')
            and 'after'
          or 'before',
        layout = layout,
      })
    else
      block, err = rex.session.new_window({ layout = layout })
    end
    if err then error(err, 0) end
    return block
  end,
})
