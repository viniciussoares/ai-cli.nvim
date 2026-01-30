local config = require("ai-cli.config")
local terminal = require("ai-cli.terminal")

local M = {}

local function notify_error(msg)
  vim.api.nvim_echo({ { msg, "ErrorMsg" } }, true, {})
end

local function get_buffer_path()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" then
    return nil
  end
  return path
end

local function get_range_text(line1, line2)
  local lines = vim.api.nvim_buf_get_lines(0, line1 - 1, line2, false)
  return table.concat(lines, "\n")
end

local function is_full_buffer(line1, line2)
  return line1 == 1 and line2 == vim.api.nvim_buf_line_count(0)
end

local function is_multiline(line1, line2, text)
  return line1 ~= line2 or text:find("\n") ~= nil
end

local function ensure_session(tool, tool_cfg)
  return terminal.ensure(tool, tool_cfg.cmd, {
    return_to = true,
    open_mode = config.get().open_mode,
  })
end

function M.send(tool, line1, line2)
  local tool_cfg = config.get_tool(tool)
  if not tool_cfg then
    notify_error("Error: unknown tool '" .. tool .. "'")
    return
  end

  local session = ensure_session(tool, tool_cfg)
  if not session then
    return
  end

  local text = get_range_text(line1, line2)
  if config.get().send_context then
    local path = get_buffer_path()
    if not path then
      notify_error("Error: current buffer has no file path")
      return
    end
    if is_full_buffer(line1, line2) then
      text = path
    elseif is_multiline(line1, line2, text) then
      text = string.format("%s:%d-%d\n```\n%s\n```", path, line1, line2, text)
    else
      text = string.format("%s:%d-%d = %s", path, line1, line2, text)
    end
  end

  vim.api.nvim_chan_send(session.job_id, text .. "\n")
end

function M.send_file(tool)
  local tool_cfg = config.get_tool(tool)
  if not tool_cfg then
    notify_error("Error: unknown tool '" .. tool .. "'")
    return
  end

  local session = ensure_session(tool, tool_cfg)
  if not session then
    return
  end

  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local text = table.concat(lines, "\n")
  if config.get().send_context then
    local path = get_buffer_path()
    if not path then
      notify_error("Error: current buffer has no file path")
      return
    end
    text = path
  end

  vim.api.nvim_chan_send(session.job_id, text .. "\n")
end

return M
