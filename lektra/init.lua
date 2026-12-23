-- init.lua — Lektra configuration in Lua.
--
-- Loaded together with config.toml: [keybindings], [filetype.*] and every
-- other option still come from config.toml, this file only adds behaviour and
-- rebinds keys. (Only `lektra -c <file>.toml` skips init.lua, and
-- `lektra -c <file>.lua` skips config.toml.)

-- Smart close for "x": close the focused split, and close the tab once a
-- single split is left. Registered as a real command, so it also appears in
-- the command palette and can be rebound like any other command.
--
-- Why not `lektra.tabs.current():close()`: `Tab:close()` calls
-- QTabWidget::removeTab() directly and skips the current-view update, the
-- UI enable/disable refresh and `behavior.close_on_last_tab` (startup widget
-- vs. quit). `tab_close` goes through Lektra::Tab_close() and does the whole
-- job, so delegate to it.
lektra.cmd.register("close_smart", function()
    local view      = lektra.view.current()
    local container = view and view:container() or nil

    -- More than one split in this tab: drop the focused split.
    -- Container:close_view() refuses to close the last remaining split and
    -- returns false, so check the count ourselves instead of relying on that.
    if container and container:view_count() > 1 then
        if container:close_view(view) then
            return
        end
    end

    -- Last split, or no document open: close the tab.
    lektra.cmd.execute("tab_close")
end, "Close the split, or the tab when it is the only split")

-- init.lua runs after [keybindings] (`Lektra::construct()`: initConfig()
-- then initLua()), so this takes "x" away from `tab_close`. Lektra's
-- setupKeybinding() drops the conflicting shortcut on its own.
lektra.keymap.set("close_smart", { "x" })

-- Want the same behaviour on the vim split key? Uncomment:
-- lektra.keymap.set("close_smart", { "x", "Ctrl+W,c" })
