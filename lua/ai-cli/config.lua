local M = {}

M.defaults = {
  tools = {
    claude = {
      cmd = "claude",
      enabled = true,
    },
    codex = {
      cmd = "codex",
      enabled = true,
    },
  },
  send_context = true,
  open_mode = "tabpage",
  terminal_mappings = {
    exit = "<Esc>",
    send_escape = "<C-c>",
  },
  terminal_statusline = "{tool} %{mode() == 't' and 'AI' or 'NVIM'}",
}

M.state = {
  config = vim.deepcopy(M.defaults),
}

local function split_key(key)
  local parts = {}
  for part in string.gmatch(key, "[A-Za-z0-9]+") do
    parts[#parts + 1] = part
  end
  if #parts == 1 then
    local k = parts[1]
    local lower = string.lower(k)
    local suffixes = { "tool", "cli" }
    for _, suffix in ipairs(suffixes) do
      if #k > #suffix and lower:sub(-#suffix) == suffix then
        parts = { k:sub(1, #k - #suffix), k:sub(#k - #suffix + 1) }
        break
      end
    end
  end
  return parts
end

function M.command_name(key)
  local parts = split_key(key)
  for i, part in ipairs(parts) do
    parts[i] = part:sub(1, 1):upper() .. part:sub(2)
  end
  return table.concat(parts, "")
end

function M.normalize_tools(tools)
  local normalized = {}
  for key, tool in pairs(tools or {}) do
    local entry = vim.tbl_deep_extend("force", {}, tool or {})
    entry.cmd = entry.cmd or key
    if entry.enabled == nil then
      entry.enabled = true
    end
    entry.command_name = entry.command_name or M.command_name(key)
    normalized[key] = entry
  end
  return normalized
end

function M.setup(opts)
  opts = opts or {}
  local merged = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts)
  merged.tools = M.normalize_tools(merged.tools)
  M.state.config = merged
  return merged
end

function M.get()
  return M.state.config
end

function M.get_tool(tool)
  return M.state.config.tools[tool]
end

function M.tool_names()
  return vim.tbl_keys(M.state.config.tools)
end

return M
