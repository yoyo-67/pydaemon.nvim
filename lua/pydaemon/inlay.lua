local M = {}

local NS = vim.api.nvim_create_namespace("pydaemon_inlay")

local HL = {
  running = "DiagnosticWarn",
  success = "DiagnosticOk",
  error = "DiagnosticError",
}

M.clear = function(bufnr)
  vim.api.nvim_buf_clear_namespace(bufnr, NS, 0, -1)
end

M.set_running = function(bufnr, line)
  M.clear(bufnr)
  vim.api.nvim_buf_set_extmark(bufnr, NS, line - 1, 0, {
    virt_text = { { " ⏳ running...", HL.running } },
    hl_mode = "combine",
  })
end

M.set_success = function(bufnr, line, duration)
  M.clear(bufnr)
  local text = string.format(" ✔ %.2fs", duration)
  vim.api.nvim_buf_set_extmark(bufnr, NS, line - 1, 0, {
    virt_text = { { text, HL.success } },
    hl_mode = "combine",
  })
end

M.set_error = function(bufnr, line)
  M.clear(bufnr)
  vim.api.nvim_buf_set_extmark(bufnr, NS, line - 1, 0, {
    virt_text = { { " ✘ error", HL.error } },
    hl_mode = "combine",
  })
end

return M
