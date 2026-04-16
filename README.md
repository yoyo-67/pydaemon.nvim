# pydaemon.nvim

Neovim plugin for [pydaemon](https://github.com/yoyo-67/pydaemon) — run Python scripts via a warm daemon.

> This repo is auto-mirrored from `packages/nvim/` in the [monorepo](https://github.com/yoyo-67/pydaemon). Issues and PRs go there.

## Prereq

Install the `pydaemon` CLI first:

```bash
pipx install git+https://github.com/yoyo-67/pydaemon.git#subdirectory=packages/python
```

## Install (lazy.nvim)

```lua
{
  "yoyo-67/pydaemon.nvim",
  ft = "python",
  config = function() require("pydaemon").setup() end,
}
```

## Usage

In a Python file:

| Keybinding | Action |
|---|---|
| `<leader>dr` | Run current file via daemon |
| `<leader>ds` | Start daemon |
| `<leader>dx` | Stop daemon |
| `<leader>do` | Toggle output split |
| `<leader>dd` | Select daemon args |

Or use the dispatcher: `:PyDaemon run | start | stop | restart | info | reset | toggle`.

### In the output buffer

| Key | Action |
|---|---|
| `q` | Close split |
| `L` / `<S-h>` | Next/prev tab |
| `O` / `E` | Jump to Output / Error tab |

## Project config

Drop a `.pydaemon.json` at your project root. See the [main README](https://github.com/yoyo-67/pydaemon#project-config-pydaemonjson) for full field reference.

## Lualine integration

If lualine is installed, a `D:on/off/running..` indicator is injected automatically into `lualine_x`.

## Development

The source of truth is `packages/nvim/` in the [monorepo](https://github.com/yoyo-67/pydaemon). This repo is a one-way mirror.
