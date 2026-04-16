local daemon = require("pydaemon.daemon")
local runner = require("pydaemon.runner")
local ui = require("pydaemon.ui")
local lualine = require("pydaemon.lualine")

local M = {}

-- Cache the last-fetched CLI info per-buffer dir to avoid spawning on every keystroke
local info_cache = { value = nil, fetched_at = 0 }

local function fetch_info(force)
  local now = vim.uv.hrtime() / 1e9
  if not force and info_cache.value and (now - info_cache.fetched_at) < 5 then
    return info_cache.value
  end
  local out = vim.fn.system({ "pydaemon", "info" })
  if vim.v.shell_error ~= 0 then return nil end
  local ok, info = pcall(vim.json.decode, out)
  if not ok then return nil end
  info_cache.value = info
  info_cache.fetched_at = now
  return info
end

-- Public API
M.run = runner.run
M.reset = runner.reset
M.start = daemon.start
M.stop = daemon.stop
M.restart = daemon.restart
M.toggle_output = ui.toggle

function M.select_args()
  local out = vim.fn.system({ "pydaemon", "args", "list" })
  if vim.v.shell_error ~= 0 then
    vim.notify("pydaemon: args list failed", vim.log.levels.ERROR)
    return
  end
  local ok, data = pcall(vim.json.decode, out)
  if not ok or not data.options then
    vim.notify("pydaemon: no args_options configured", vim.log.levels.WARN)
    return
  end
  local labels = vim.tbl_keys(data.options)
  table.sort(labels)
  if #labels == 0 then
    vim.notify("pydaemon: no args_options configured", vim.log.levels.WARN)
    return
  end
  vim.ui.select(labels, { prompt = "Daemon args:" }, function(choice)
    if choice then
      vim.notify("pydaemon: args → '" .. data.options[choice] .. "' (edit .pydaemon.json then restart daemon)", vim.log.levels.INFO)
    end
  end)
end

function M.info()
  local info = fetch_info(true)
  if not info then
    vim.notify("pydaemon: info failed (is `pydaemon` CLI installed?)", vim.log.levels.ERROR)
    return
  end
  local lines = {
    "pydaemon:",
    "  config:     " .. tostring(info.config_file),
    "  socket:     " .. info.socket_path .. " (running: " .. tostring(info.socket_running) .. ")",
    "  daemon:     " .. tostring(info.daemon_cmd),
    "  daemon_cwd: " .. tostring(info.daemon_cwd),
    "  args:       " .. tostring(info.args),
    "  python:     " .. info.python_resolved,
  }
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO)
end

function M.status()
  local info = fetch_info(false)
  return {
    connected = info and info.socket_running or false,
    running = runner.is_running(),
  }
end

local SUBCOMMANDS = {
  run = function(arg) M.run(arg ~= "" and arg or nil) end,
  start = function() M.start() end,
  stop = function() M.stop() end,
  restart = function() M.restart() end,
  args = function() M.select_args() end,
  toggle = function() M.toggle_output() end,
  info = function() M.info() end,
  reset = function() M.reset() end,
}

function M.setup(_)
  vim.api.nvim_create_user_command("PyDaemon", function(c)
    local sub = c.fargs[1]
    local rest = table.concat(vim.list_slice(c.fargs, 2), " ")
    local handler = SUBCOMMANDS[sub]
    if not handler then
      vim.notify("pydaemon: unknown subcommand '" .. tostring(sub) .. "'. Try: " .. table.concat(vim.tbl_keys(SUBCOMMANDS), ", "), vim.log.levels.ERROR)
      return
    end
    handler(rest)
  end, {
    nargs = "+",
    complete = function(arg_lead)
      return vim.tbl_filter(function(k) return vim.startswith(k, arg_lead) end, vim.tbl_keys(SUBCOMMANDS))
    end,
  })

  lualine.setup()
end

return M
