local config = require("ai-cli.config")
local commands = require("ai-cli.commands")
local terminal = require("ai-cli.terminal")
local send = require("ai-cli.send")

local M = {}

local function notify_error(msg)
  vim.api.nvim_echo({ { msg, "ErrorMsg" } }, true, {})
end

function M.setup(opts)
  config.setup(opts)
  commands.register()
end

function M.toggle(tool)
  local tool_cfg = config.get_tool(tool)
  if not tool_cfg then
    notify_error("Error: unknown tool '" .. tool .. "'")
    return nil
  end
  return terminal.toggle(tool, tool_cfg.cmd, { open_mode = config.get().open_mode })
end

function M.send(tool, line1, line2)
  return send.send(tool, line1, line2)
end

function M.send_file(tool)
  return send.send_file(tool)
end

function M.is_running(tool)
  return terminal.is_running(tool)
end

function M.kill(tool)
  return terminal.kill(tool)
end

return M
