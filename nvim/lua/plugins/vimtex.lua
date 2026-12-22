return {
  "lervag/vimtex",
  lazy = false,     -- we don't want to lazy load VimTeX
  -- tag = "v2.15", -- uncomment to pin to a specific release
  init = function()
    -- Viewer dokumen: lektra (lihat specs/keymaps.md, $DOC_VIEWER).
    -- Forward search: nvim -> lektra lewat --synctex-forward=<pdf>#<tex>:<line>:<col>
    -- Reverse search: klik Shift+LeftButton di lektra -> [synctex].editor_command
    vim.g.vimtex_view_method = "general"
    vim.g.vimtex_view_general_viewer = "lektra"
    vim.g.vimtex_view_general_options = "--synctex-forward=@pdf#@tex:@line:@col"
  end
}
