local config = require("ai-cli.config")

local M = {}

local function safe_del(command)
  pcall(vim.api.nvim_del_user_command, command)
end

function M.register()
  local tools = config.get().tools
  for key, tool in pairs(tools) do
    local base = tool.command_name or config.command_name(key)
    local toggle_name = base
    local send_name = base .. "Line"
    local send_file_name = base .. "File"
    local legacy_send_name = base .. "Send"
    local legacy_send_file_name = base .. "SendFile"

    safe_del(toggle_name)
    safe_del(send_name)
    safe_del(send_file_name)
    safe_del(legacy_send_name)
    safe_del(legacy_send_file_name)

    if tool.enabled then
      vim.api.nvim_create_user_command(toggle_name, function()
        require("ai-cli").toggle(key)
      end, { desc = "Toggle " .. base .. " CLI" })

      vim.api.nvim_create_user_command(send_name, function(opts)
        require("ai-cli").send(key, opts.line1, opts.line2)
      end, { range = true, desc = "Send selection to " .. base })

      vim.api.nvim_create_user_command(send_file_name, function()
        require("ai-cli").send_file(key)
      end, { desc = "Send current file to " .. base })
    end
  end
end

return M
