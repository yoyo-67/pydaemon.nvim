local M = {}

local state = {
  bufnr = nil,
}

local function socket_path_for_cwd()
  local out = vim.fn.system({ "pydaemon", "info" })
  if vim.v.shell_error ~= 0 then return nil end
  local ok, info = pcall(vim.json.decode, out)
  if not ok then return nil end
  return info.socket_path
end

function M.start()
  local sock = socket_path_for_cwd()
  if sock and vim.uv.fs_stat(sock) then
    vim.notify("pydaemon: already running", vim.log.levels.INFO)
    return
  end

  local cmd = { "pydaemon", "serve" }

  local ok_snacks, Snacks = pcall(require, "snacks")
  if ok_snacks and Snacks.terminal then
    local term = Snacks.terminal(cmd, {
      cwd = vim.fn.getcwd(),
      win = { position = "bottom", height = 0.3 },
    })
    if term and term.buf then state.bufnr = term.buf end
  else
    vim.cmd.split()
    vim.cmd.terminal(table.concat(cmd, " "))
    state.bufnr = vim.api.nvim_get_current_buf()
    vim.cmd.wincmd("p")
  end

  -- Poll until socket appears
  local timer = vim.uv.new_timer()
  local attempts = 0
  timer:start(500, 500, vim.schedule_wrap(function()
    attempts = attempts + 1
    local current_sock = socket_path_for_cwd()
    if current_sock and vim.uv.fs_stat(current_sock) then
      timer:stop()
      timer:close()
      vim.notify("pydaemon: ready", vim.log.levels.INFO)
    elseif attempts > 60 then
      timer:stop()
      timer:close()
      vim.notify("pydaemon: daemon didn't start (30s timeout)", vim.log.levels.WARN)
    end
  end))
end

function M.stop()
  if state.bufnr and vim.api.nvim_buf_is_valid(state.bufnr) then
    vim.api.nvim_buf_delete(state.bufnr, { force = true })
    state.bufnr = nil
    vim.notify("pydaemon: stopped", vim.log.levels.INFO)
    return
  end
  -- Fallback: ask CLI to stop by PID file
  vim.fn.jobstart({ "pydaemon", "stop" }, {
    on_exit = function(_, code)
      if code == 0 then
        vim.schedule(function() vim.notify("pydaemon: stopped", vim.log.levels.INFO) end)
      end
    end,
  })
end

function M.restart()
  M.stop()
  vim.defer_fn(M.start, 500)
end

return M
