local M = {}

local BUF_NAME = "pydaemon://output"

local state = {
  buf = nil,
  win = nil,
  current_view = "output",
  last_result = nil,
}

local function setup_highlights()
  vim.api.nvim_set_hl(0, "PyDaemonTab", { link = "TabLine" })
  vim.api.nvim_set_hl(0, "PyDaemonTabSel", { link = "TabLineSel" })
end

local function get_or_create_buf()
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then return state.buf end

  state.buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(state.buf, BUF_NAME)
  vim.bo[state.buf].buftype = "nofile"
  vim.bo[state.buf].buflisted = false
  vim.bo[state.buf].swapfile = false
  vim.bo[state.buf].filetype = "pydaemon"

  local opts = { buffer = state.buf, silent = true }
  vim.keymap.set("n", "q", function() M.close() end, opts)
  vim.keymap.set("n", "O", function() M.show_view("output") end, opts)
  vim.keymap.set("n", "E", function() M.show_view("error") end, opts)
  vim.keymap.set("n", "L", function() M.next_tab() end, opts)
  vim.keymap.set("n", "<S-l>", function() M.next_tab() end, opts)
  vim.keymap.set("n", "<S-h>", function() M.prev_tab() end, opts)

  return state.buf
end

local function build_winbar()
  local tabs = { "Output", "Error" }
  local keys = { "output", "error" }
  local parts = {}

  for i, label in ipairs(tabs) do
    local hl = keys[i] == state.current_view and "%#PyDaemonTabSel#" or "%#PyDaemonTab#"
    table.insert(parts, hl .. " " .. label .. " %*")
  end

  return table.concat(parts, "")
end

local function win_is_valid()
  return state.win and vim.api.nvim_win_is_valid(state.win)
end

local function open_split()
  local original_win = vim.api.nvim_get_current_win()
  local buf = get_or_create_buf()

  vim.cmd("botright vsplit")
  state.win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(state.win, buf)
  vim.api.nvim_win_set_width(state.win, math.floor(vim.o.columns * 0.4))
  vim.wo[state.win].wrap = true
  vim.wo[state.win].number = false
  vim.wo[state.win].relativenumber = false
  vim.wo[state.win].signcolumn = "no"
  vim.wo[state.win].winbar = build_winbar()

  vim.api.nvim_set_current_win(original_win)
end

local function update_winbar()
  if win_is_valid() then
    vim.wo[state.win].winbar = build_winbar()
  end
end

local function set_buf_lines(lines)
  local buf = get_or_create_buf()
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
end

local function render_output(entry)
  if not entry then return set_buf_lines({ "No output yet." }) end

  local lines = {}
  local script_name = vim.fn.fnamemodify(entry.script or "", ":t")
  local status = entry.ok and "✔ success" or "✘ error"
  local duration = entry.duration and string.format("%.2fs", entry.duration) or "?"

  table.insert(lines, "# " .. script_name .. "  " .. status .. "  " .. duration)
  table.insert(lines, string.rep("─", 60))
  table.insert(lines, "")

  for _, line in ipairs(vim.split(entry.output or "", "\n", { trimempty = false })) do
    table.insert(lines, line)
  end

  set_buf_lines(lines)
end

local function render_error(entry)
  if not entry then return set_buf_lines({ "No output yet." }) end
  if entry.ok then return set_buf_lines({ "No errors — script ran successfully." }) end

  local lines = {}
  table.insert(lines, "# Error: " .. vim.fn.fnamemodify(entry.script or "", ":t"))
  table.insert(lines, string.rep("─", 60))
  table.insert(lines, "")

  if entry.output and #entry.output > 0 then
    table.insert(lines, "-- stdout before error --")
    for _, line in ipairs(vim.split(entry.output, "\n", { trimempty = false })) do
      table.insert(lines, line)
    end
    table.insert(lines, "")
  end

  if entry.error then
    table.insert(lines, "-- traceback --")
    for _, line in ipairs(vim.split(entry.error, "\n", { trimempty = false })) do
      table.insert(lines, line)
    end
  end

  set_buf_lines(lines)
end

M.open = function()
  if win_is_valid() then return end
  open_split()
end

M.close = function()
  if win_is_valid() then
    vim.api.nvim_win_close(state.win, true)
  end
  state.win = nil
end

local TABS = { "output", "error" }

M.next_tab = function()
  local idx = vim.fn.index(TABS, state.current_view) + 1
  M.show_view(TABS[(idx % #TABS) + 1])
end

M.prev_tab = function()
  local idx = vim.fn.index(TABS, state.current_view) + 1
  M.show_view(TABS[((idx - 2) % #TABS) + 1])
end

M.toggle = function()
  if win_is_valid() then
    M.close()
  else
    M.open()
    M.show_view(state.current_view)
  end
end

M.render = function(result)
  state.last_result = result
  M.open()

  if not result.ok then
    state.current_view = "error"
  else
    state.current_view = "output"
  end

  M.show_view(state.current_view)
end

M.show_view = function(view)
  state.current_view = view

  if view == "output" then
    render_output(state.last_result)
  elseif view == "error" then
    render_error(state.last_result)
  end

  update_winbar()
end

setup_highlights()

return M
