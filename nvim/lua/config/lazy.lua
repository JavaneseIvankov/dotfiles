-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({
			{ "Failed to clone lazy.nvim:\n", "ErrorMsg" },
			{ out, "WarningMsg" },
			{ "\nPress any key to exit..." },
		}, true, {})
		vim.fn.getchar()
		os.exit(1)
	end
end
vim.opt.rtp:prepend(lazypath)

-- Make sure to setup `mapleader` and `maplocalleader` before
-- loading lazy.nvim so that mappings are correct.
-- This is also a good place to setup other settings (vim.opt)
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- clipboard-image.nvim (last upstream commit 2022) calls `require "health"` and
-- uses the pre-0.11 `health.report_*` API. Neovim >= 0.11 only ships
-- `vim.health` with the new `start/ok/error` names. Shim it so the plugin's
-- paste path and its `:checkhealth` handler both work.
if vim.health and not pcall(require, "health") then
	package.preload["health"] = function()
		return {
			report_start = vim.health.start,
			report_ok = vim.health.ok,
			report_warn = vim.health.warn,
			report_error = vim.health.error,
			report_info = vim.health.info,
		}
	end
end

-- Setup lazy.nvim
require("lazy").setup({
	spec = {
		-- import your plugins
		{ import = "plugins" },
	},
	-- Configure any other settings here. See the documentation for more details.
	-- colorscheme that will be used when installing plugins.
	-- install = { colorscheme = { "catppuccin" } },
	-- automatically check for plugin updates
	checker = { enabled = true },
	-- No luarocks/hererocks: image.nvim runs with build = false and the
	-- magick_cli processor, so the rock is never needed.
	rocks = { enabled = false },
})

vim.cmd.colorscheme("flexoki")
require("lualine").setup()
require("config.autocmds")
require("config.keymaps")
require("config.telescope")
require("luatab").setup({})
