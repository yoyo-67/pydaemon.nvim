local inlay = require("pydaemon.inlay")
local ui = require("pydaemon.ui")

local M = {}

local RUN_TIMEOUT_MS = 60000

local state = {
  running = false,
  timeout_timer = nil,
}

function M.is_running()
  return state.running
end

function M.reset()
  state.running = false
  if state.timeout_timer then
    state.timeout_timer:stop()
    state.timeout_timer:close()
    state.timeout_timer = nil
  end
end

local function finish(err, result, filepath, bufnr, line, start_time)
  M.reset()
  local duration = ((vim.uv or vim.loop).hrtime() - start_time) / 1e9

  if err then
    inlay.set_error(bufnr, line)
    vim.notify("pydaemon: " .. tostring(err), vim.log.levels.ERROR)
    return
  end

  result.script = filepath
  result.duration = duration

  if result.ok then
    inlay.set_success(bufnr, line, duration)
  else
    inlay.set_error(bufnr, line)
  end

  ui.render(result)
end

function M.run(filepath)
  if state.running then
    vim.notify("pydaemon: script already running (use :PyDaemon reset to force)", vim.log.levels.WARN)
    return
  end

  filepath = filepath or vim.api.nvim_buf_get_name(0)
  if not filepath:match("%.py$") then
    vim.notify("pydaemon: not a Python file", vim.log.levels.WARN)
    return
  end

  local bufnr = vim.api.nvim_get_current_buf()
  filepath = vim.fn.fnamemodify(filepath, ":p")

  local code = nil
  if vim.bo[bufnr].modified then
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    code = table.concat(lines, "\n") .. "\n"
  end

  local line = 1
  local start_time = (vim.uv or vim.loop).hrtime()

  state.running = true
  inlay.set_running(bufnr, line)

  state.timeout_timer = (vim.uv or vim.loop).new_timer()
  state.timeout_timer:start(RUN_TIMEOUT_MS, 0, vim.schedule_wrap(function()
    if state.running then
      M.reset()
      inlay.set_error(bufnr, line)
      vim.notify("pydaemon: timed out", vim.log.levels.WARN)
    end
  end))

  local cmd = { "pydaemon", "run", filepath, "--cwd", vim.fn.fnamemodify(filepath, ":h") }
  if code then table.insert(cmd, "--code-from-stdin") end

  local stdout_chunks = {}
  local stderr_chunks = {}

  local job_id = vim.fn.jobstart(cmd, {
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = function(_, data) if data then vim.list_extend(stdout_chunks, data) end end,
    on_stderr = function(_, data) if data then vim.list_extend(stderr_chunks, data) end end,
    on_exit = function(_, exit_code)
      vim.schedule(function()
        if exit_code ~= 0 then
          local err_text = table.concat(stderr_chunks, "\n")
          finish("pydaemon CLI failed: " .. err_text, nil, filepath, bufnr, line, start_time)
          return
        end
        local json_str = table.concat(stdout_chunks, "\n")
        local ok_decode, result = pcall(vim.json.decode, json_str)
        if not ok_decode then
          finish("invalid JSON from pydaemon CLI: " .. json_str, nil, filepath, bufnr, line, start_time)
          return
        end
        finish(nil, result, filepath, bufnr, line, start_time)
      end)
    end,
  })

  if code and job_id > 0 then
    vim.fn.chansend(job_id, code)
    vim.fn.chanclose(job_id, "stdin")
  end
end

return M
