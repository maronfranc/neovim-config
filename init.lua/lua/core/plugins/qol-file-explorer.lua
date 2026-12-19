local keymap = require("core.keymap.plugins.neo-tree")
local helper = require("core.utils.helper")

---How many paths are handed to one delete invocation.
---`rm` and `trash-put` accept many paths, but very large selections would blow up the argument list.
local DELETE_CHUNK_SIZE = 100

---How many file names are listed in the confirmation prompt before it falls back to a count.
local DELETE_PROMPT_NAMES = 5

---File extensions that `system_open` hands to `markdown-viewer` instead of the system handler.
local MARKDOWN_VIEWER_EXTENSIONS = { md = true, mermaid = true, mmd = true }

---Opens `path` with `markdown-viewer` when it is a markdown-ish file.
---`markdown-viewer` is a terminal UI, so it runs in a floating terminal instead of detached.
---@param path string
---@param node_type string|nil neo-tree node type
---@return boolean handled true when `markdown-viewer` was launched
local function open_with_markdown_viewer(path, node_type)
	if node_type ~= "file" then return false end
	local extension = vim.fn.fnamemodify(path, ":e"):lower()
	if not MARKDOWN_VIEWER_EXTENSIONS[extension] then return false end
	if vim.fn.executable("markdown-viewer") == 0 then
		vim.notify("`markdown-viewer` is not installed, cannot open " .. path, vim.log.levels.ERROR)
		return true
	end

	local cmd = "markdown-viewer " .. vim.fn.shellescape(path)
	local ok, terminal = pcall(require, "toggleterm.terminal")
	if ok then
		terminal.Terminal:new({ cmd = cmd, direction = "float", close_on_exit = true }):toggle()
	else
		vim.cmd("botright split")
		vim.fn.termopen(cmd)
	end
	return true
end

---Collects the paths a delete command should act on.
---Neo-tree hands the multi-selection (visual selection plus nodes tagged with `<Tab>`) to the
---`_visual` variant of a command, so `selected_nodes` is only set when more than the node under
---the cursor is targeted. Duplicates and paths already covered by a selected parent directory are
---dropped, and the tree root is never returned.
---@param state table neotree state
---@param selected_nodes table[]|nil nodes passed by neo-tree to the `_visual` variant
---@return string[] paths
local function collect_paths(state, selected_nodes)
	local nodes = {}
	for _, node in ipairs(selected_nodes or {}) do
		nodes[#nodes + 1] = node
	end
	if #nodes == 0 then
		local node = state.tree:get_node()
		if node then
			nodes[1] = node
		end
	end

	local roots = state.tree:get_nodes()
	local root_path = roots[1] and roots[1].path

	local paths, seen = {}, {}
	for _, node in ipairs(nodes) do
		local path = node.path
		if (node.type == "file" or node.type == "directory") and type(path) == "string" then
			local has_depth, depth = pcall(node.get_depth, node)
			if has_depth
				and depth
				and depth > 1
				and path ~= ""
				and path ~= "/"
				and path ~= root_path
				and not seen[path]
			then
				seen[path] = true
				paths[#paths + 1] = path
			end
		end
	end

	-- A parent always sorts before its children, so one pass removes nested selections.
	table.sort(paths)
	local filtered = {}
	for _, path in ipairs(paths) do
		local covered = false
		for _, kept in ipairs(filtered) do
			if vim.startswith(path, kept .. "/") then
				covered = true
				break
			end
		end
		if not covered then
			filtered[#filtered + 1] = path
		end
	end

	return filtered
end

---Builds the confirmation prompt for deleting `paths`.
---@param header string
---@param paths string[]
---@return string
local function confirm_message(header, paths)
	if #paths == 1 then
		return string.format("%s %s — Continue?", header, vim.fs.basename(paths[1]))
	end

	local names = vim.tbl_map(vim.fs.basename, paths)
	local listed = vim.list_slice(names, 1, DELETE_PROMPT_NAMES)
	local msg = string.format("%s %d items: %s", header, #paths, table.concat(listed, ", "))
	if #names > #listed then
		msg = msg .. string.format(" … +%d more", #names - #listed)
	end
	return msg .. " — Continue?"
end

---Confirms, then deletes the targeted nodes with `cmd`, chunked over `DELETE_CHUNK_SIZE` paths,
---and refreshes the source when the last chunk is done.
---@param state table neotree state
---@param selected_nodes table[]|nil nodes passed by neo-tree to the `_visual` variant
---@param cmd string[] delete program and its flags
---@param header string first part of the confirmation prompt
---@param done string notification prefix used when everything succeeded
local function delete_nodes(state, selected_nodes, cmd, header, done)
	local inputs = require("neo-tree.ui.inputs")
	local sources_manager = require("neo-tree.sources.manager")
	local uv = vim.uv or vim.loop

	local paths = collect_paths(state, selected_nodes)
	if #paths == 0 then
		vim.notify("No file selected", vim.log.levels.WARN)
		return
	end
	if vim.fn.executable(cmd[1]) == 0 then
		vim.notify(string.format("`%s` is not installed, cannot delete", cmd[1]), vim.log.levels.ERROR)
		return
	end

	local failed = 0
	local index = 0

	local function finish()
		-- Deleted nodes are still tagged, drop them so the selection stays usable.
		for id in pairs(state.selected or {}) do
			if not uv.fs_lstat(id) then
				state.selected[id] = nil
			end
		end
		sources_manager.refresh(state.name)
		if failed == 0 then
			vim.notify(string.format("%s %d item(s)", done, #paths), vim.log.levels.INFO)
		end
	end

	local function run_chunk()
		local chunk = {}
		for i = index + 1, math.min(index + DELETE_CHUNK_SIZE, #paths) do
			chunk[#chunk + 1] = paths[i]
		end
		index = index + #chunk

		local args = vim.list_extend({}, cmd)
		vim.list_extend(args, chunk)

		local function advance()
			if index >= #paths then
				finish()
			else
				run_chunk()
			end
		end

		local ok, job = pcall(vim.fn.jobstart, args, {
			detach = true,
			on_exit = function(_, code, _)
				vim.schedule(function()
					if code ~= 0 then
						failed = failed + 1
						vim.notify(
							string.format("Failed to delete %d path(s) with `%s` (exit %d)", #chunk, cmd[1], code),
							vim.log.levels.ERROR
						)
					end
					advance()
				end)
			end,
		})

		if not ok or job <= 0 then
			-- Program missing or could not be spawned, on_exit will never run.
			failed = failed + 1
			vim.schedule(function()
				vim.notify(string.format("Could not run `%s`", cmd[1]), vim.log.levels.ERROR)
				finish()
			end)
		end
	end

	inputs.confirm(confirm_message(header, paths), function(confirmed)
		if not confirmed then
			return
		end
		run_chunk()
	end)
end

---Neo-tree is a Neovim plugin to browse the file system and other tree like structures
---in whatever style suits you, including sidebars, floating windows, netrw split style,
---or all of them at once.
---@see https://github.com/nvim-neo-tree/neo-tree.nvim
local M = {
	"nvim-neo-tree/neo-tree.nvim",
	branch = "v3.x",
	cmd = "Neotree",
	dependencies = {
		"nvim-lua/plenary.nvim",
		"nvim-tree/nvim-web-devicons", -- Optional, but recommended.
		"MunifTanjim/nui.nvim",
	},
	opts = {
		-- If a user has a sources list it will replace this one.
		-- Only sources listed here will be loaded.
		-- You can also add an external source by adding it's name to this list.
		-- The name used here must be the same name you would use in a require() call.
		sources = { "filesystem", "buffers", "git_status" },
		add_blank_line_at_top = false, -- Add a blank line at the top of the tree.
		close_if_last_window = true, -- Close Neo-tree if it is the last window left in the tab
		default_source = "filesystem",
		enable_diagnostics = true,
		enable_git_status = true,
		enable_modified_markers = true, -- Show markers for files with unsaved changes.
		enable_refresh_on_write = true, -- Refresh the tree when a file is written. Only used if `use_libuv_file_watcher` is false.
		git_status_async = true,
		-- These options are for people with VERY large git repos
		git_status_async_options = {
			batch_size = 1000, -- how many lines of git status results to process at a time
			batch_delay = 10, -- delay in ms between batches. Spreads out the workload to let other processes run.
			max_lines = 10000, -- How many lines of git status results to process. Anything after this will be dropped.
			-- Anything before this will be used. The last items to be processed are the untracked files.
		},
		hide_root_node = false, -- Hide the root node.
		retain_hidden_root_indent = false, -- IF the root node is hidden, keep the indentation anyhow.
		-- This is needed if you use expanders because they render in the indent.
		log_level = "info", -- "trace", "debug", "info", "warn", "error", "fatal"
		log_to_file = false, -- true, false, "/path/to/file.log", use :NeoTreeLogs to show the file
		open_files_in_last_window = true, -- false = open files in top left window
		popup_border_style = "NC", -- "double", "none", "rounded", "shadow", "single" or "solid"
		resize_timer_interval = 500, -- in ms, needed for containers to redraw right aligned and faded content
		-- set to -1 to disable the resize timer entirely
		-- NOTE: this will speed up to 50 ms for 1 second following a resize
		sort_case_insensitive = false, -- used when sorting files and directories in the tree
		sort_function = nil, -- uses a custom function for sorting files and directories in the tree
		use_popups_for_input = true, -- If false, inputs will use vim.ui.input() instead of custom floats.
		use_default_mappings = true,
		-- source_selector provides clickable tabs to switch between sources.
		source_selector = {
			winbar = true, -- toggle to show selector on winbar
			statusline = false, -- toggle to show selector on statusline
			show_scrolled_off_parent_node = false, -- this will replace the tabs with the parent path
			--  of the top visible node when scrolled down.
			tab_labels = {
				-- Falls back to source_name if nil.
				filesystem = " Files ",
				buffers = " Buffers ",
				-- git_status = " Git ", -- Omitted git in favor of other plugins.
				diagnostics = " Diagnostics ",
			},
			content_layout = "start", -- only with `tabs_layout` = "equal", "focus"
			--                start  : |/ bufname     \/...
			--                end    : |/     bufname \/...
			--                center : |/   bufname   \/...
			tabs_layout = "equal", -- start, end, center, equal, focus
			--             start  : |/  a  \/  b  \/  c  \            |
			--             end    : |            /  a  \/  b  \/  c  \|
			--             center : |      /  a  \/  b  \/  c  \      |
			--             equal  : |/    a    \/    b    \/    c    \|
			--             active : |/  focused tab    \/  b  \/  c  \|
			truncation_character = "…", -- character to use when truncating the tab label
			tabs_min_width = nil, -- nil | int: if int padding is added based on `content_layout`
			tabs_max_width = nil, -- this will truncate text even if `text_trunc_to_fit = false`
			padding = 0, -- can be int or table `{ left = 2, right = 0 }`
			-- separator = "▕", -- can be string or table, see below
			separator = { left = "▏", right = "▕" },
			-- separator = { left = "/", right = "\\", override = nil },     -- |/  a  \/  b  \/  c  \...
			-- separator = { left = "/", right = "\\", override = "right" }, -- |/  a  \  b  \  c  \...
			-- separator = { left = "/", right = "\\", override = "left" },  -- |/  a  /  b  /  c  /...
			-- separator = { left = "/", right = "\\", override = "active" },-- |/  a  / b:active \  c  \...
			-- separator = "|",                                              -- ||  a  |  b  |  c  |...
			separator_active = nil, -- set separators around the active tab. nil falls back to `source_selector.separator`
			show_separator_on_edge = false,
			--                       true  : |/    a    \/    b    \/    c    \|
			--                       false : |     a    \/    b    \/    c     |
			sources = "NeoTreeTabSeparatorInactive",
			highlight_tab = "NeoTreeTabInactive",
			highlight_tab_active = "NeoTreeTabActive",
			highlight_background = "NeoTreeTabInactive",
			highlight_separator_active = "NeoTreeTabSeparatorActive",
		},
		default_component_configs = {
			container = { enable_character_fade = true, width = "100%", right_padding = 0 },
			indent = {
				indent_size = 1,
				padding = 1,
				-- indent guides
				with_markers = true,
				indent_marker = "│",
				last_indent_marker = "└",
				highlight = "NeoTreeIndentMarker",
				-- expander config, needed for nesting files
				with_expanders = nil, -- if nil and file nesting is enabled, will enable expanders
				expander_highlight = "NeoTreeExpander",
			},
			icon = {
				-- The next two settings are only a fallback, if you use nvim-web-devicons and configure default icons there
				-- then these will never be used.
				default = "*",
				highlight = "NeoTreeFileIcon",
			},
			modified = { symbol = "[+] ", highlight = "NeoTreeModified" },
			name = {
				trailing_slash = false,
				use_git_status_colors = true,
				highlight = "NeoTreeFileName",
			},
			git_status = {
				symbols = {
					-- NOTE: you can set any of these to an empty string to not show them
					-- Change type
					added = "A",
					deleted = "D",
					modified = "M",
					renamed = "R",
					-- Status type
					untracked = "U",
					ignored = "I",
					unstaged = "U",
					staged = "S",
					conflict = "C",
				},
				align = "right",
			},
		},
		renderers = {
			directory = {
				{ "indent" },
				{ "icon" },
				{ "current_filter" },
				{
					"container",
					content = {
						{ "name", zindex = 10 },
						{ "clipboard", zindex = 10 },
						{ "diagnostics", errors_only = true, zindex = 20, align = "right" },
						-- { "symlink_target", zindex = 10, highlight = "NeoTreeSymbolicLinkTarget", },
					},
				},
			},
			file = {
				{ "indent" },
				{ "icon" },
				{
					"container",
					content = {
						{ "name", zindex = 10 },
						{ "clipboard", zindex = 10 },
						{ "bufnr", zindex = 10 },
						{ "modified", zindex = 20, align = "right" },
						{ "diagnostics", zindex = 20, align = "right" },
						{ "git_status", zindex = 20, align = "right" },
						{ "symlink_target", zindex = 10, highlight = "NeoTreeSymbolicLinkTarget" },
					},
				},
			},
			message = {
				{ "indent", with_markers = false },
				{ "name", highlight = "NeoTreeMessage" },
			},
			terminal = { { "indent" }, { "icon" }, { "name" }, { "bufnr" } },
		},
		nesting_rules = {},
		window = {
			-- see https://github.com/MunifTanjim/nui.nvim/tree/main/lua/nui/popup for
			-- possible options. These can also be functions that return these options.
			position = "left", -- left, right, top, bottom, float, current
			width = 25, -- applies to left and right positions
			height = 15, -- applies to top and bottom positions
			popup = {
				-- settings that apply to float position only
				size = { height = "80%", width = "50%" },
				position = "50%", -- 50% means center it
				-- you can also specify border here, if you want a different setting from
				-- the global popup_border_style.
			},
			mapping_options = { noremap = true, nowait = true },
			mappings = keymap.explorer,
		},
		filesystem = {
			commands = {
				---Neo-tree calls these `_visual` variants with the multi-selection
				---(visual selection plus nodes tagged with `<Tab>`), so `d` and `D` also
				---work on many nodes at once, see `:h neo-tree-custom-mappings-visual`.
				delete_permanently = function(state)
					delete_nodes(
						state,
						nil,
						{ "rm", "-rf" },
						" PERMANENT DELETE (cannot be undone):",
						"Permanently deleted"
					)
				end,
				delete_permanently_visual = function(state, selected_nodes)
					delete_nodes(
						state,
						selected_nodes,
						{ "rm", "-rf" },
						" PERMANENT DELETE (cannot be undone):",
						"Permanently deleted"
					)
				end,
				---Override delete to use trash instead of rm.
				delete = function(state)
					delete_nodes(state, nil, { "trash-put" }, "Move to trash:", "Moved to trash")
				end,
				delete_visual = function(state, selected_nodes)
					delete_nodes(state, selected_nodes, { "trash-put" }, "Move to trash:", "Moved to trash")
				end,
				system_open = function(state)
					local node = state.tree:get_node()
					local path = node and node:get_id()
					if not path then
						vim.notify("No valid path selected", vim.log.levels.WARN)
						return
					end

					if open_with_markdown_viewer(path, node.type) then return end

					if vim.ui and vim.ui.open then
						local ok, _ = pcall(vim.ui.open, path)
						if ok then return end
						vim.notify("vim.ui.open failed, falling back", vim.log.levels.WARN)
					end
					-- Fallback (Linux/macOS)
					vim.fn.jobstart({ "xdg-open", path }, { detach = true })
				end,
			},
			window = { mappings = keymap.filesystem },
			async_directory_scan = "auto",
			-- "auto"   means refreshes are async, but it's synchronous when called from the Neotree commands.
			-- "always" means directory scans are always async.
			-- "never"  means directory scans are never async.
			bind_to_cwd = true, -- true creates a 2-way binding between vim's cwd and neo-tree's root
			cwd_target = {
				sidebar = "tab", -- sidebar is when position = left or right
				current = "window", -- current is when position = current
			},
			-- The renderer section provides the renderers that will be used to render the tree.
			--   The first level is the node type.
			--   For each node type, you can specify a list of components to render.
			--       Components are rendered in the order they are specified.
			--         The first field in each component is the name of the function to call.
			--         The rest of the fields are passed to the function as the "config" argument.
			filtered_items = {
				visible = false, -- when true, they will just be displayed differently than normal items
				force_visible_in_empty_folder = false, -- when true, hidden files will be shown if the root folder is otherwise empty
				show_hidden_count = true, -- when true, the number of hidden items in each folder will be shown as the last entry
				hide_dotfiles = false,
				hide_gitignored = false,
				hide_hidden = true, -- only works on Windows for hidden files/directories
				hide_by_name = { "node_modules", "target", "__pycache__" },
				hide_by_pattern = { -- uses glob style patterns
					"*.fls",
					"*.fdb_latexmk",
					"*.aux",
					"*.out",
					"*.synctex.gz",
					"*.dvi", -- LaTeX files
					-- "*.log",
				},
				always_show = { -- remains visible even if other settings would normally hide it
					".gitignored",
				},
				never_show = { -- remains hidden even if visible is toggled to true, this overrides always_show
					".git",
					--".DS_Store",
					--"thumbs.db"
				},
			},
			find_by_full_path_words = false, -- `false` means it only searches the tail of a path.
			-- `true` will change the filter into a full path
			-- search with space as an implicit ".*", so
			-- `fi init`
			-- will match: `./sources/filesystem/init.lua
			--find_command = "fd", -- this is determined automatically, you probably don't need to set it
			find_args = { -- you can specify extra args to pass to the find command.
				fd = { "--exclude", ".git", "--exclude", "node_modules" },
			},
			---- or use a function instead of list of strings
			--find_args = function(cmd, path, search_term, args)
			--  if cmd ~= "fd" then
			--    return args
			--  end
			--  --maybe you want to force the filter to always include hidden files:
			--  table.insert(args, "--hidden")
			--  -- but no one ever wants to see .git files
			--  table.insert(args, "--exclude")
			--  table.insert(args, ".git")
			--  -- or node_modules
			--  table.insert(args, "--exclude")
			--  table.insert(args, "node_modules")
			--  --here is where it pays to use the function, you can exclude more for
			--  --short search terms, or vary based on the directory
			--  if string.len(search_term) < 4 and path == "/home/cseickel" then
			--    table.insert(args, "--exclude")
			--    table.insert(args, "Library")
			--  end
			--  return args
			--end,
			search_limit = 50, -- Max number of search results when using filters.
			follow_current_file = { enabled = false }, -- This will find and focus the file in the active buffer every time
			-- "disabled", netrw disabled, opening a directory opens neo-tree in whatever position is specified in window.position
			-- netrw disabled, opening a directory opens within the window like netrw would, regardless of window.position
			hijack_netrw_behavior = "open_default", -- "open_current",
			use_libuv_file_watcher = true, -- This will use the OS level file watchers to detect changes
			--                                instead of relying on nvim autocmd events.
			group_empty_dirs = helper.is_java_project(), -- when true, empty directories(Files) will be grouped together.
			scan_mode = helper.is_java_project() and "deep" or nil, -- Enable when `group_empty_dirs = true`.
		},
		buffers = {
			bind_to_cwd = true,
			follow_current_file = { enabled = true }, -- This will find and focus the file in the
			--  active buffer every time the current file is changed while the tree is open.
			group_empty_dirs = true, -- When true, empty directories(Git) will be grouped together.
			window = { mappings = keymap.buffer },
		},
		git_status = {
			window = { mappings = keymap.git },
		},
		example = {
			renderers = {
				custom = {
					{ "indent" },
					{ "icon", default = "C" },
					{ "custom" },
					{ "name" },
				},
			},
			window = {
				mappings = {
					["<CR>"] = "toggle_node",
					["e"] = "example_command",
					["d"] = "show_debug_info",
				},
			},
		},
	},
}

return M
