-- Rex configuration — mirrors keybindings/behavior from ../tmux/tmux.conf
-- so muscle memory carries over between tmux and Rex.
--
-- Apply changes with `rex config reload` (or prefix+r). Validate with
-- `rex config check`; `rex keymap` shows what the running app actually loaded.
-- A shortcut set inside the app (Change Shortcut…) outranks this file.
--
-- Rex is the terminal itself, so these tmux.conf lines need no counterpart:
--   default-terminal / terminal-overrides / terminal-features / extended-keys /
--   xterm-keys / allow-passthrough / escape-time / set-clipboard
--                             nothing sits between the program and the terminal
--   default-shell, default-command   Rex starts the login shell, which is fish
--   mouse on, mode-keys vi           native; copy mode is vi-style by default
--   base-index 1, renumber-windows   tabs count from 1, by position
--   tmux-sensible, tmux-yank, tpm    nothing to fix; yank goes to the clipboard
--
-- Set in the app, not in this file (Rex 1.0 only reads key bindings, actions
-- and resume rules from init.lua):
--   pane-active-border-style #fc5d7c  Settings > Interface > Active Pane
--                                     (highlight color: Red)
--   automatic-rename on               Settings > Terminal > Titles
--   status bar position/visibility    Settings > Interface > Toolbar
--   font, theme, color space          the "Apply Dotfiles Settings" action at
--                                     the end of this file (same as Ghostty)
--
-- No equivalent in Rex:
--   history-limit 100000   scrollback is a fixed ~64 MiB per terminal
--   status-format/-style   the toolbar takes no custom format or colors
--   tmux-thumbs            (cmd+y Quick Look covers paths and links only)
--   tmux-fzf, tmux-claude-session-manager
--                          use cmd+k (sessions), cmd+p (go to anything) and
--                          the sidebar's activity view instead
--   prefix+d detach        sessions live on the server; just close the window

local TERMINAL = "com.superlogical.terminal"
local SHELL = "com.superlogical.terminal.shell"

-- tmux: unbind C-b / set -g prefix C-s
-- A prefix is the first key of a sequence: "ctrl+s>h" is ctrl+s, then h.
local P = "ctrl+s>"

-- tmux: #{pane_current_path} — the directory of the pane's foreground program.
-- (The terminal's `pwd` method returns a file:// URL, so ask `process`.)
local function pane_process()
  local p = rex.block.call(TERMINAL, "process", {})
  return p and p.foreground or nil
end

local function shell_block(cwd)
  local block = { flavor = SHELL }
  if cwd then
    block.options = { cwd = cwd }
  end
  return rex.layout.block(block)
end

-- ---------------------------------------------------------------------------
-- Prefix
-- ---------------------------------------------------------------------------

-- tmux: bind C-s send-prefix (press it twice to send one ctrl+s through)
rex.bind(P .. "ctrl+s", "pane.send_key", { key = "ctrl+s" })

-- tmux: bind r source-file ~/.config/tmux/tmux.conf
rex.bind(P .. "r", "client.config.reload")

-- ---------------------------------------------------------------------------
-- Panes
-- ---------------------------------------------------------------------------

-- tmux: bind h/j/k/l select-pane -L/-D/-U/-R
rex.bind(P .. "h", "pane.focus", { direction = "left" })
rex.bind(P .. "j", "pane.focus", { direction = "down" })
rex.bind(P .. "k", "pane.focus", { direction = "up" })
rex.bind(P .. "l", "pane.focus", { direction = "right" })

-- tmux: split-window ... -c "#{pane_current_path}"
-- A custom action instead of the stock pane.split so the new pane is
-- guaranteed to start in the directory of the pane it was split from.
rex.action{
  name  = "split_here",
  title = "Split Pane in Current Directory",
  args  = { direction = "string" },
  run   = function(ctx, args)
    local fg = pane_process()
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = args.direction == "down" and "vertical" or "horizontal",
      side      = "after",
      layout    = shell_block(fg and fg.cwd),
      focus     = true,
    }
    if err ~= nil then error(err, 0) end
  end,
}

-- tmux: bind '"' split-window -v (stacked top/bottom)
-- tmux: bind %   split-window -h (side by side)
-- On the Brazilian - Pro layout ' and " are dead keys, so the quote is bound
-- by its physical key ([Quote]) rather than by the character it types.
-- prefix+minus is the same fallback herdr/config.toml uses, in case the dead
-- key never reaches Rex.
rex.bind(P .. "shift+[Quote]", "split_here", { direction = "down" })
rex.bind(P .. "-", "split_here", { direction = "down" })
rex.bind(P .. "shift+5", "split_here", { direction = "right" })

-- tmux: bind -n M-Left/M-Down/M-Up/M-Right resize-pane -L/-D/-U/-R 1
-- `amount` is a percentage of the split, not cells. alt+left/alt+right are
-- Rex's default word-jump keys; like in tmux, resizing takes them over.
rex.bind("alt+left", "pane.resize", { direction = "left", amount = 2 })
rex.bind("alt+down", "pane.resize", { direction = "down", amount = 2 })
rex.bind("alt+up", "pane.resize", { direction = "up", amount = 2 })
rex.bind("alt+right", "pane.resize", { direction = "right", amount = 2 })

-- tmux defaults: prefix+z resize-pane -Z, prefix+x kill-pane
rex.bind(P .. "z", "pane.zoom")
rex.bind(P .. "x", "pane.close")

-- ---------------------------------------------------------------------------
-- Tabs (tmux windows)
-- ---------------------------------------------------------------------------

-- tmux: bind -n S-Left previous-window / S-Right next-window
rex.bind("shift+left", "client.tab.previous")
rex.bind("shift+right", "client.tab.next")

-- tmux: bind -n M-H previous-window / M-L next-window
rex.bind("alt+shift+h", "client.tab.previous")
rex.bind("alt+shift+l", "client.tab.next")

-- tmux defaults: prefix+c new-window, n/p next/previous, 1-9 select-window,
-- prefix+, rename-window, prefix+& kill-window
rex.bind(P .. "c", "client.tab.new")
rex.bind(P .. "n", "client.tab.next")
rex.bind(P .. "p", "client.tab.previous")
for i = 1, 9 do
  rex.bind(P .. "[Digit" .. i .. "]", "client.tab.goto", { index = i })
end
rex.bind(P .. ",", "client.tab.rename")
rex.bind(P .. "shift+7", "client.tab.close")

-- ---------------------------------------------------------------------------
-- Sessions
-- ---------------------------------------------------------------------------

-- tmux defaults: prefix+s choose-session, prefix+w choose-window,
-- prefix+$ rename-session
rex.bind(P .. "s", "session.switch")
rex.bind(P .. "w", "pane.go_to")
rex.bind(P .. "shift+4", "session.rename")

-- ---------------------------------------------------------------------------
-- Popups (tmux display-popup -> a floating pane)
-- ---------------------------------------------------------------------------

rex.action{
  name  = "popup_shell",
  title = "Open Shell in Floating Pane",
  args  = { size = "number?", here = "boolean?" },
  run   = function(ctx, args)
    local size = args.size or 0.5
    local margin = (1 - size) / 2
    local fg = args.here and pane_process() or nil
    local _, err = rex.session.new_layer{
      bounds = { margin, margin, size, size },
      layout = shell_block(fg and fg.cwd),
      focus  = true,
    }
    if err ~= nil then error(err, 0) end
  end,
}

-- tmux: bind i display-popup -E "fish"
-- (-E: the pane closes when the shell exits, which is Rex's default)
rex.bind(P .. "i", "popup_shell")

-- tmux: bind S-Z display-popup -d "#{pane_current_path}" -w 75% -h 75% -E "fish"
rex.bind(P .. "shift+z", "popup_shell", { size = 0.75, here = true })

-- ---------------------------------------------------------------------------
-- Copy mode
-- ---------------------------------------------------------------------------

-- tmux defaults: prefix+[ copy-mode, prefix+] paste-buffer
rex.bind(P .. "[", "pane.copy_mode.enter")
rex.bind(P .. "]", "pane.paste")

-- tmux: bind -T copy-mode-vi v begin-selection / C-v rectangle-toggle /
--       y copy-selection-and-cancel
-- These are already Rex's copy mode defaults (v, ctrl+v, y), nothing to bind.

-- ---------------------------------------------------------------------------
-- christoomey/vim-tmux-navigator
-- ---------------------------------------------------------------------------

-- ctrl+h/j/k/l move between panes, unless the pane is running vim or fzf —
-- then the key goes through and the program handles it. Same program list
-- as the plugin's is_vim check. Neovim hands focus back to Rex at the edge
-- of its own windows: see nvim/lua/plugins/tmux-navigator.lua.
-- Rex reports the foreground job's leader, so vim started by another program
-- (git commit, sh -c ...) is seen as that program and is not passed through.
-- (The plugin's ctrl+\ "previous pane" is not ported.)
local PASSTHROUGH = { nvim = true, vim = true, vi = true, view = true, fzf = true }

local function navigate(direction)
  return function(ctx, ev)
    local fg = pane_process()
    if fg and PASSTHROUGH[fg.name] then
      return false
    end
    rex.session.focus_direction{ direction = direction, wrap = true }
    return true
  end
end

rex.bind("ctrl+h", navigate("left"))
rex.bind("ctrl+j", navigate("down"))
rex.bind("ctrl+k", navigate("up"))
rex.bind("ctrl+l", navigate("right"))

-- ---------------------------------------------------------------------------
-- Misc tmux defaults
-- ---------------------------------------------------------------------------

-- tmux default: prefix+: command-prompt
rex.bind(P .. "shift+;", "client.palette.toggle")

-- ---------------------------------------------------------------------------
-- App settings
-- ---------------------------------------------------------------------------

-- ghostty: theme = bzarro. Rex imports the Ghostty theme file itself, so the
-- palette lives only in ../ghostty/themes/bzarro (install.conf.yaml links
-- ../ghostty to ~/.config/ghostty). The import needs an absolute path.
local GHOSTTY_THEME = os.getenv("HOME") .. "/.config/ghostty/themes/bzarro"

-- Rex keeps these in the app, not in this file, so this action re-applies
-- them on a fresh install: run "Apply Dotfiles Settings" from the command
-- palette. Values mirror ../ghostty/config.
rex.action{
  name  = "dotfiles_settings",
  title = "Apply Dotfiles Settings",
  run   = function(ctx, args)
    -- ghostty: font-family = "Hack Nerd Font Mono"
    rex.client.queue("client.setting.terminal.typography.font", {
      value = "Hack Nerd Font Mono",
    })
    -- ghostty: font-size = 14.5
    rex.client.queue("client.setting.terminal.typography.size", { value = 14.5 })
    -- ghostty: window-colorspace = "display-p3"
    -- Without it the same hex values are read as sRGB and look duller.
    rex.client.queue("client.setting.terminal.colors.display_p3", { value = true })
    -- ghostty: theme = bzarro
    -- Adds the palette to Rex's custom themes and selects it.
    rex.client.queue("client.theme.import", { path = GHOSTTY_THEME })
  end,
}
