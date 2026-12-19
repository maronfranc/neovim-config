local helper = require("core.utils.helper")

vim.g.mapleader = " "
vim.keymap.set("n", "Q", "<nop>")
vim.keymap.set({ "n", "v" }, "s", "<nop>")
vim.keymap.set({ "n", "v" }, "S", "<nop>")
vim.keymap.set("n", "c", "<nop>")

-- ===== ===== ===== ===== Motions ===== ===== ===== ===== --
-- - Move between panels: "./plugins/navigator.lua".
-- ===== ===== ===== ===== ====== ===== ===== ===== ===== --
vim.keymap.set({ "n", "v" }, "<C-d>", "<C-d>zz")
vim.keymap.set("i", "<C-k>", "<ESC>5k", {
	desc = 'Change to "n" and move up faster. [may conflict with cmp completion]',
})
vim.keymap.set({ "n", "v" }, "<C-k>", "5k", { desc = "Move 5 up" })
vim.keymap.set({ "n", "v" }, "<C-j>", "5jzz", { desc = "Move 5 down" })
vim.keymap.set({ "n", "v" }, "<A-k>", "10k", { desc = "Move 10 up" })
vim.keymap.set({ "n", "v" }, "<A-j>", "10jzz", { desc = "Move 10 down" })
vim.keymap.set({ "n", "v" }, "<A-u>", "30k", { desc = "Move 30 up" })
vim.keymap.set({ "n", "v" }, "<A-d>", "30jzz", { desc = "Move 30 down" })

-- <C-H>~=<C-BS>. SEE: https://vi.stackexchange.com/questions/8603/what-does-ctrl-h-do
-- Comment: there are certain control characters that map exactly to other keys, and console vim can not tell the difference between them <C-m> == <CR>, and <C-h> == <BS> and <C-[> == <ESC> and <C-j> is a newline. This means you cannot map to one of these key combos without getting the other one - DJMcMayhem.
local ctrl_backspace = "<C-H>"
vim.keymap.set("i", ctrl_backspace, "<ESC>dvbi", { desc = "Delete previous word." })
vim.keymap.set("i", "<C-BS>", "<ESC>dvbi", { desc = "Delete previous word." })
vim.keymap.set("i", "<A-h>", "<C-o>0", { desc = "Move to the beginning of the line." })
vim.keymap.set("n", "<A-h>", "0", { desc = "Move to the beginning of the line." })
vim.keymap.set("i", "<A-l>", "<ESC>A", { desc = "Move to the end of the line." })
vim.keymap.set("n", "<A-l>", "$", { desc = "Move to the end of the line." })

-- ===== ===== ===== ===== Code edit ===== ===== ===== ===== --
-- - Comment helper: "./plugins/comment.lua".
-- - Autocompletion: "./plugins/cmp.lua".
-- ===== ===== ===== ===== ====== ===== ===== ===== ===== --
vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", {
	desc = "Move highlighted lines downwards.",
})
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", {
	desc = "Move highlighted lines upwards.",
})
vim.keymap.set("n", "J", "mzJ`z", {
	desc = 'Same as "J" but cursor keep its current position.',
})
vim.keymap.set("n", "<CR>", "a<CR><ESC>", { desc = "Insert new line at the cursor." })
vim.keymap.set("i", "<C-j>", "<ESC>o", { desc = "Insert and move to new line." })
-- - 'm`o<Esc>``': desc = 'Insert new line at the bottom of the cursor'}
-- - 'm`O<Esc>``': desc = 'Insert new line at the top of the cursor'}
local undo_opts = { desc = "Undo.", silent = true }
vim.keymap.set({ "n", "v" }, "<C-z>", "u", undo_opts)
vim.keymap.set("i", "<C-z>", "<ESC>ui", undo_opts)
---@see https://neovim.io/doc/user/various/#_3.-commenting
vim.keymap.set("n", "cs", "gcc", { remap = true, desc = "Comment line" })
vim.keymap.set("v", "cs", "gc", { remap = true, desc = "Comment selection" })

-- ===== ===== ===== ===== Window ===== ===== ===== ===== --
-- - Open terminal: "./plugins/toggleterm.lua".
-- - Open side file explorer: "./plugins/neo-tree.lua".
-- ===== ===== ===== ===== ====== ===== ===== ===== ===== --
vim.keymap.set("n", "<C-h>", "<CMD>:vertical resize +10<CR>", { silent = true })
vim.keymap.set("n", "<C-l>", "<CMD>:vertical resize -10<CR>", { silent = true })

local quit_without_saving = "Quit without saving."
vim.keymap.set("n", "<C-q>", ":q!", { desc = quit_without_saving })
vim.keymap.set("i", "<C-q>", "<ESC>:q!", { desc = quit_without_saving })
vim.keymap.set("n", "<C-w>", ":wq", { desc = "Quit and save." })

local save_file_opts = { desc = "Save file", silent = true }
-- `silent write` is the same as `:w`.
vim.keymap.set("n", "<C-s>", "<CMD>silent write<CR>", save_file_opts)
vim.keymap.set("n", "<A-s>", "<CMD>silent write<CR>", save_file_opts)
local save_file_normal_mode_opts = {
	desc = "Save file and change to normal mode",
	silent = true,
}
vim.keymap.set("i", "<C-s>", "<ESC><CMD>silent write<CR>", save_file_normal_mode_opts)
vim.keymap.set("i", "<A-s>", "<ESC><CMD>silent write<CR>", save_file_normal_mode_opts)

vim.keymap.set("n", "<LEADER>tt", helper.open_terminal_in_pwd, { desc = "Open $TERMINAL" })

-- ===== ===== ===== ===== Yank, Paste ===== ===== ===== ===== --
local copy_to_clipboard_opts = { desc = "Copy to clipboard. `xclip` or similar required" }
vim.keymap.set({ "n", "v" }, "<C-c>", [["+y]], copy_to_clipboard_opts)
vim.keymap.set({ "n", "v" }, "<C-C>", [["+y]], copy_to_clipboard_opts)
vim.keymap.set({ "n", "v" }, "<LEADER>y", [["+y]], copy_to_clipboard_opts)
vim.keymap.set({ "n", "v" }, "<LEADER>Y", [["+Y]], copy_to_clipboard_opts)

local function copy_messages_to_clipboard()
	local messages = vim.fn.execute("messages")
	vim.fn.setreg("+", vim.trim(messages))
	vim.print("Copied `:messages` to clipboard")
end
vim.keymap.set("n", "<LEADER>m", copy_messages_to_clipboard, {
	desc = "Copy `:messages` text to clipboard.",
})
-- vim.keymap.set({ 'n', "v" }, "<C-v>", [["+p]], { desc = "Paste from clipboard" })
vim.keymap.set("i", "<C-v>", [[<ESC>"+pa]], { desc = "Paste from clipboard" })
vim.keymap.set({ "n", "v" }, "x", [["_x]], {
	desc = 'Same as "x" but skip yank. Use dl and dh if you want to yank.',
})
vim.keymap.set({ "n", "v" }, "<LEADER>d", [["_d]], {
	desc = 'Same as "d" but skip yank.',
})
vim.keymap.set({ "i", "n" }, "<C-DEL>", "<C-o>de", {
	desc = "Delete next word.",
	silent = true,
})
vim.keymap.set("x", "<LEADER>p", [["_dP]], {
	desc = "Delete word and paste keeping word in the buffer",
})
vim.keymap.set("n", "<LEADER>rp", [["_dawP]], {
	desc = "Replace word with yanked value.",
})
vim.keymap.set("n", "<LEADER>,", [[f,a<CR><ESC>]], {
	desc = 'Add Enter after comma ",<enter>".',
})
vim.keymap.set("n", "<LEADER>|", [[f|ha<CR><ESC>]], {
	desc = 'Add Enter before pipe "<enter>|".',
})
vim.keymap.set("n", "<LEADER>)", [[f)ha,<CR><ESC>]], {
	desc = 'Add "," Enter before pipe "<,><enter>)".',
})
local enter_before_lessthan = 'Add Enter before "less than" sign "<ENTER>>".'
vim.keymap.set("n", "<LEADER>>", [[f<ha<CR><ESC>]], { desc = enter_before_lessthan })
vim.keymap.set("n", "<LEADER><", [[f<ha<CR><ESC>]], { desc = enter_before_lessthan })

-- ===== ===== ===== ===== Replace ===== ===== ===== ===== --
vim.keymap.set("n", "<LEADER>cts", [[:%s/[a-z]\@<=[A-Z]/_\l\0/g]], {
	desc = [[Change file: all cammelCase occurrences to snake_case.
---@see https://www.reddit.com/r/vim/comments/lwr56a/search_and_replace_camelcase_to_snake_case/]],
})

---Escaping `nil` with `vim.fn.escape()` returns the literal string "v:null",
---so a cancelled prompt (`<ESC>`) must be filtered out before any escaping.
local function is_cancelled(input)
	return input == nil or input == vim.NIL or input == ""
end

---`\V` (very nomagic) makes every character of the pattern literal, so regex
---metacharacters like `. * [ ]` in the searched text need no escaping.
---@param text string literal text to match, may span multiple lines.
---@return string
local function to_literal_pattern(text)
	-- `\V` still honours backslash escapes: `\\` is a literal backslash, `\/`
	-- protects the delimiter and `\n` matches a line break.
	local escaped = text:gsub([[\]], [[\\]]):gsub("/", [[\/]]):gsub("\n", [[\n]])
	return [[\V]] .. escaped
end

---@param text string literal text to insert, may span multiple lines.
---@return string
local function to_literal_replacement(text)
	-- `&` is the whole match and `\` starts an escape, a line break is
	-- inserted with `\r` (`\n` would insert a NUL).
	return (text:gsub([[\]], [[\\]]):gsub("&", [[\&]]):gsub("/", [[\/]]):gsub("\n", [[\r]]))
end

---@param search string literal text to find, may span multiple lines.
---@param input string literal text to replace it with, may span multiple lines.
local function perform_replace(search, input)
	if is_cancelled(input) then return end
	vim.cmd(string.format("%%s/%s/%s/g", to_literal_pattern(search), to_literal_replacement(input)))
end

---Restores the cursor, clamped to the buffer because the substitution may have
---added or removed lines.
---@param cursor_pos integer[] { row, col } from `vim.api.nvim_win_get_cursor`.
local function restore_cursor(cursor_pos)
	local row = math.min(cursor_pos[1], vim.api.nvim_buf_line_count(0))
	pcall(vim.api.nvim_win_set_cursor, 0, { row, cursor_pos[2] })
end

local function search_and_replace()
	local cursor_pos = vim.api.nvim_win_get_cursor(0)
	local current_word = vim.fn.expand("<cword>")
	local input_opts = {
		prompt = "Replace '" .. current_word .. "' with: ",
		default = current_word,
	}
	vim.ui.input(input_opts, function(input) perform_replace(current_word, input) end)

	restore_cursor(cursor_pos) -- keep starting position.
end
vim.keymap.set("n", "<LEADER>s", search_and_replace, {
	desc = "Search and replace the same pattern with popup.",
})

local function search_and_replace_visual()
	local cursor_pos = vim.api.nvim_win_get_cursor(0)

	vim.cmd('silent! normal! "vy')
	local selected_text = vim.fn.getreg("v")

	vim.ui.input({
		prompt = "Replace '" .. selected_text .. "' with: ",
		default = selected_text,
	}, function(input) perform_replace(selected_text, input) end)

	restore_cursor(cursor_pos) -- keep starting position.
end
vim.keymap.set("v", "<LEADER>s", search_and_replace_visual, {
	desc = "Search and replace visual selection with popup.",
})

-- ===== ===== ===== ===== Quotes ===== ===== ===== ===== --
---@see https://stackoverflow.com/a/2148055
local function remove_quote_around()
	local cursor_pos = vim.api.nvim_win_get_cursor(0)
	local row, col = cursor_pos[1], cursor_pos[2]

	---@todo create a command combination that doesn't yank the value.
	if helper.is_cursor_in_between([["]]) then
		vim.cmd([[normal! di"hPl2"_x]])
	elseif helper.is_cursor_in_between([[']]) then
		vim.cmd([[normal! di'hPl2"_x]])
	elseif helper.is_cursor_in_between([[`]]) then
		vim.cmd([[normal! di`hPl2"_x]])
	else
		vim.print("Cursor not inside quotes")
	end

	local next_line = row + 1
	vim.api.nvim_win_set_cursor(0, { next_line, col })
end

vim.keymap.set("n", "<LEADER>dq", remove_quote_around, {
	noremap = true,
	silent = true,
	desc = [[Remove quotes(either ", ', or `) around cursor.]],
})
vim.keymap.set("n", "<LEADER>qd", helper.add_char_around([["]]), {
	desc = "Add `double quotes` around the word under the cursor.",
})
vim.keymap.set("n", "<LEADER>qs", helper.add_char_around([[']]), {
	desc = "Add `single quotes` around the word under the cursor.",
})
vim.keymap.set("n", "<LEADER>qb", helper.add_char_around([[`]]), {
	desc = "Add `backtick` around the word under the cursor.",
})
vim.keymap.set("n", "<LEADER>q[", helper.add_char_around("[", "]"), {
	desc = "Add `square brackets` around the word under the cursor.",
})
vim.keymap.set("n", "<LEADER>q9", helper.add_char_around("(", ")"), {
	desc = "Add `parethesis` around the word under the cursor.",
})
vim.keymap.set("n", "<LEADER>qc", helper.add_char_around("{", "}"), {
	desc = "Add `curly braces` around the word under the cursor.",
})

-- ===== ===== ===== ===== Search ===== ===== ===== ===== --
-- - Search pattern inside git workspace: "./plugins/telescope.lua".
-- ===== ===== ===== ===== ====== ===== ===== ===== ===== --
vim.keymap.set("n", "n", "nzzzv") -- Search: goes to the next search match.
vim.keymap.set("n", "N", "Nzzzv") -- Search: goes to the previous search match.
