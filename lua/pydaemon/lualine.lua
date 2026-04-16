local runner = require("pydaemon.runner")

local M = {}

local injected = false

-- Cache socket status; refresh every 2s to avoid fs_stat every redraw
local cache = { path = nil, running = false, checked_at = 0 }

local function get_socket_path()
  -- Cheap: read .pydaemon.json directly instead of spawning `pydaemon info`
  local path = vim.fn.findfile(".pydaemon.json", ".;")
  if path == "" then return "/tmp/pydaemon.sock" end
  local f = io.open(vim.fn.fnamemodify(path, ":p"), "r")
  if not f then return "/tmp/pydaemon.sock" end
  local content = f:read("*a")
  f:close()
  local ok, parsed = pcall(vim.json.decode, content)
  if not ok then return "/tmp/pydaemon.sock" end
  return parsed.socket_path or "/tmp/pydaemon.sock"
end

local function is_daemon_running()
  local now = vim.uv.hrtime() / 1e9
  if (now - cache.checked_at) < 2 then return cache.running end
  cache.path = get_socket_path()
  cache.running = vim.uv.fs_stat(cache.path) ~= nil
  cache.checked_at = now
  return cache.running
end

function M.setup()
  if injected then return end

  local ok, lualine = pcall(require, "lualine")
  if not ok then return end

  local lualine_config = lualine.get_config()
  if not lualine_config then return end

  table.insert(lualine_config.sections.lualine_x, 1, {
    function()
      if runner.is_running() then return "D:running.." end
      if is_daemon_running() then return "D:on" end
      return "D:off"
    end,
    color = function()
      if runner.is_running() then return { fg = "#FFDA7B" } end
      if is_daemon_running() then return { fg = "#3EFFDC" } end
      return { fg = "#555555" }
    end,
  })

  lualine.setup(lualine_config)
  injected = true
end

return M
