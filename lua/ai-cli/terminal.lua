local config = require("ai-cli.config")

local M = {}

local sessions = {}

local function notify_error(msg)
  vim.api.nvim_echo({ { msg, "ErrorMsg" } }, true, {})
end

local function is_buf_valid(bufnr)
  return bufnr and vim.api.nvim_buf_is_valid(bufnr)
end

local function find_window_for_buf(bufnr)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_buf(win) == bufnr then
      return win
    end
  end
  return nil
end

local function parse_cmd(cmd)
  if type(cmd) == "table" then
    return cmd, cmd[1]
  end
  local parts = vim.fn.split(cmd, "\\s\\+")
  return cmd, parts[1]
end

local function tool_display_name(tool)
  return tool:sub(1, 1):upper() .. tool:sub(2)
end

local function ensure_statusline_autocmd()
  if M._statusline_autocmd then
    return
  end
  M._statusline_autocmd = vim.api.nvim_create_autocmd("BufWinEnter", {
    callback = function(args)
      local value = vim.b[args.buf].ai_cli_statusline
      if value then
        vim.opt_local.statusline = value
      end
    end,
  })
end

local function apply_statusline(bufnr, tool)
  local statusline = config.get().terminal_statusline
  if not statusline then
    return
  end

  local value = statusline
  if type(statusline) == "function" then
    value = statusline(tool)
  elseif type(statusline) == "string" then
    value = statusline:gsub("{tool}", tool_display_name(tool))
  end

  if type(value) ~= "string" then
    return
  end

  vim.b[bufnr].ai_cli_statusline = value
  ensure_statusline_autocmd()
  if vim.api.nvim_get_current_buf() == bufnr then
    vim.opt_local.statusline = value
  end
end

local function apply_terminal_keymaps(bufnr, job_id)
  local mappings = config.get().terminal_mappings
  if not mappings then
    return
  end

  if mappings.exit then
    vim.keymap.set("t", mappings.exit, [[<C-\><C-n>]], {
      buffer = bufnr,
      noremap = true,
      silent = true,
    })
  end

  if mappings.send_escape then
    vim.keymap.set("t", mappings.send_escape, function()
      if job_id and job_id > 0 then
        vim.api.nvim_chan_send(job_id, "\x1b")
      end
    end, {
      buffer = bufnr,
      noremap = true,
      silent = true,
    })
  end
end

local function resolve_open_mode(opts)
  if opts and opts.open_mode then
    return opts.open_mode
  end
  return "tabpage"
end

local function open_location(open_mode)
  if open_mode == "buffer" then
    local win = vim.api.nvim_get_current_win()
    local prev_buf = vim.api.nvim_get_current_buf()
    vim.cmd("enew")
    return {
      restore = function()
        if vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_set_current_win(win)
          if vim.api.nvim_buf_is_valid(prev_buf) then
            vim.api.nvim_set_current_buf(prev_buf)
          end
        end
      end,
    }
  end

  local current_tab = vim.api.nvim_get_current_tabpage()
  vim.cmd("tabnew")
  return {
    restore = function()
      if vim.api.nvim_tabpage_is_valid(current_tab) then
        vim.api.nvim_set_current_tabpage(current_tab)
      end
    end,
  }
end

function M.is_running(tool)
  local session = sessions[tool]
  if not session then
    return false
  end
  if not is_buf_valid(session.bufnr) then
    sessions[tool] = nil
    return false
  end
  return session.job_id and session.job_id > 0
end

function M.get_session(tool)
  return sessions[tool]
end

function M.open(tool, cmd, opts)
  local resolved_cmd, binary = parse_cmd(cmd)
  if not binary or binary == "" or vim.fn.executable(binary) ~= 1 then
    notify_error(string.format("Error: '%s' not found in PATH", binary or cmd))
    return nil
  end

  local open_mode = resolve_open_mode(opts)
  local restore_ctx = open_location(open_mode)

  local bufnr = vim.api.nvim_get_current_buf()
  local job_id = vim.fn.termopen(resolved_cmd, {
    on_exit = function()
      sessions[tool] = nil
    end,
  })

  if job_id <= 0 then
    notify_error("Error: failed to start terminal for " .. tool)
    return nil
  end

  apply_terminal_keymaps(bufnr, job_id)

  vim.api.nvim_set_option_value("bufhidden", "hide", { buf = bufnr })
  vim.api.nvim_set_option_value("buftype", "terminal", { buf = bufnr })
  vim.api.nvim_set_option_value("swapfile", false, { buf = bufnr })
  vim.api.nvim_set_option_value("buflisted", true, { buf = bufnr })

  local display_name = tool_display_name(tool)
  pcall(vim.api.nvim_buf_set_name, bufnr, display_name)

  apply_statusline(bufnr, tool)

  sessions[tool] = { bufnr = bufnr, job_id = job_id }

  if opts and opts.return_to and restore_ctx and restore_ctx.restore then
    restore_ctx.restore()
  end

  return sessions[tool]
end

function M.ensure(tool, cmd, opts)
  if M.is_running(tool) then
    return sessions[tool]
  end
  return M.open(tool, cmd, opts)
end

function M.show(tool, cmd, opts)
  if M.is_running(tool) then
    local session = sessions[tool]
    local win = find_window_for_buf(session.bufnr)
    if win then
      vim.api.nvim_set_current_win(win)
    else
      if resolve_open_mode(opts) == "tabpage" then
        vim.cmd("tabnew")
      end
      vim.api.nvim_set_current_buf(session.bufnr)
    end
    return session
  end
  return M.open(tool, cmd, opts)
end

function M.toggle(tool, cmd, opts)
  return M.show(tool, cmd, opts)
end

function M.kill(tool)
  local session = sessions[tool]
  if not session then
    return
  end
  if session.job_id and session.job_id > 0 then
    pcall(vim.fn.jobstop, session.job_id)
  end
  if session.bufnr and vim.api.nvim_buf_is_valid(session.bufnr) then
    pcall(vim.api.nvim_buf_delete, session.bufnr, { force = true })
  end
  sessions[tool] = nil
end

return M
