local M = {}

-- A "real" buffer: a normal, listed buffer that is named or has unsaved text.
local function is_real(buf)
  return vim.bo[buf].buflisted
    and vim.bo[buf].buftype == ''
    and (vim.api.nvim_buf_get_name(buf) ~= '' or vim.bo[buf].modified)
end

local function real_buffers()
  return vim.tbl_filter(is_real, vim.api.nvim_list_bufs())
end

local function echo_error(msg)
  vim.api.nvim_echo({ { msg, 'ErrorMsg' } }, true, {})
end

local function run(cmd)
  local ok, err = pcall(vim.cmd, cmd)
  if not ok then
    echo_error(tostring(err):match('E%d+:.*') or tostring(err))
  end
  return ok
end

-- Most recently used real buffer other than `buf`, preferring the alternate buffer.
local function replacement_for(buf)
  local alt = vim.fn.bufnr('#')
  if alt > 0 and alt ~= buf and is_real(alt) then
    return alt
  end
  local best, best_used = nil, -1
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if info.bufnr ~= buf and is_real(info.bufnr) and info.lastused > best_used then
      best, best_used = info.bufnr, info.lastused
    end
  end
  return best
end

function M.close_buffer_or_quit(bang)
  if bang then
    return run('quit!')
  end

  local buf = vim.api.nvim_get_current_buf()
  if not is_real(buf) then
    return run('quit')
  end

  local replacement = replacement_for(buf)
  if not replacement then
    return run('quitall')
  end

  if vim.bo[buf].modified then
    return echo_error('E37: No write since last change (add ! to override)')
  end

  -- Swap the buffer out of every window showing it so the window layout is preserved.
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_win_set_buf(win, replacement)
  end
  return run('bdelete ' .. buf)
end

function M.setup(_)
  vim.api.nvim_create_user_command('CloseBufferOrQuit', function(opts)
    M.close_buffer_or_quit(opts.bang)
  end, { bang = true, force = true })

  vim.keymap.set('ca', 'q', function()
    if vim.fn.getcmdtype() == ':' and vim.fn.getcmdline() == 'q' then
      return 'CloseBufferOrQuit'
    end
    return 'q'
  end, { expr = true })
end

return M
