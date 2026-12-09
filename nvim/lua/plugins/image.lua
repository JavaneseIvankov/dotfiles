return {
	{
		"3rd/image.nvim",
		build = false, -- so that it doesn't build the rock https://github.com/3rd/image.nvim/issues/91#issuecomment-2453430239
		-- image.nvim ships no plugin/ or ftplugin/ file, so nothing calls setup() on
		-- its own. lazy.nvim only invokes setup(opts) when `config` is present.
		config = function(_, opts)
			require("image").setup(opts)
		end,
		opts = {
			backend = "kitty",
			processor = "magick_cli",
			integrations = {
				markdown = {
					enabled = true,
					clear_in_insert_mode = false,
					download_remote_images = true,
					only_render_image_at_cursor = false,
					floating_windows = false,
					filetypes = { "markdown", "vimwiki", "quarto" },
				},
				typst = { enabled = true, filetypes = { "typst" } },
				rst = { enabled = true },
				asciidoc = { enabled = false },
				html = { enabled = false },
				css = { enabled = false },
			},
			max_height_window_percentage = 50,
			scale_factor = 1.0,
			window_overlap_clear_enabled = true,
			hijack_file_patterns = { "*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp", "*.avif" },
		},
	},
	{
		"ekickx/clipboard-image.nvim",
		keys = {
			{ "<leader>ip", "<cmd>PasteImg<cr>", desc = "Paste image from clipboard" },
		},
		opts = {
			-- img_dir is absolute (resolved from the current file's dir) so that
			-- pasting works from nested markdown files; the text reference is
			-- rebuilt as a repo-relative path in img_handler.
			default = {
				img_dir = function()
					return vim.fn.expand("%:p:h") .. "/img_pasted"
				end,
				img_dir_txt = "img_pasted",
				img_name = function()
					return "pasted-" .. os.date("%Y-%m-%d-%H%M%S")
				end,
				affix = "%s",
			},
			markdown = {
				-- affix is left empty on purpose: img_handler inserts the full
				-- ![name](path) reference so the alt text carries the file name.
				-- NOTE: the plugin ignores img_dir_txt (paste.lua uses img_dir for
				-- the inserted text too), so the relative path is rebuilt here.
				affix = "",
				img_handler = function(img)
					local rel = img.path:gsub("^" .. vim.pesc(vim.fn.expand("%:p:h")) .. "/", "")
					local link = string.format("![%s](%s)", img.name, rel)
					vim.schedule(function()
						vim.api.nvim_put({ link }, "", true, true)
					end)
				end,
			},
			tex = {
				affix = "\\\\includegraphics[width=0.8\\\\textwidth]{%s}",
			},
		},
	},
}
