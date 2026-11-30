local M = {
	"neovim/nvim-lspconfig",
	event = { "BufReadPre", "BufNewFile" },
	dependencies = {
		{ "folke/lazydev.nvim", opts = {} },
		"hrsh7th/cmp-nvim-lsp",
	},
}

local function local_lsp_cfg()
	local path = vim.fn.getcwd() .. '/.lspconfig.lua'
	local contents = vim.secure.read(path)
	if type(contents) ~= 'string' then return {} end

	local chunk, err = loadstring(contents, '@' .. path)
	local ok, config = false, err
	if chunk then ok, config = pcall(chunk) end
	if not ok or type(config) ~= 'table' then
		vim.notify('Could not load ' .. path .. ': ' .. tostring(config), vim.log.levels.WARN)
		return {}
	end
	return config
end

local function lsp_keymaps()
	vim.api.nvim_create_autocmd('LspAttach', {
		group = vim.api.nvim_create_augroup('utk-lsp-keymap-attach', { clear = true }),
		callback = function(event)
			local map = function(keys, func, desc)
				vim.keymap.set('n', keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
			end

			local builtin = require('telescope.builtin')
			map('gd', builtin.lsp_definitions, '[G]oto [D]efinition')
			map('gr', builtin.lsp_references, '[G]oto [R]eferences')
			map('gI', builtin.lsp_implementations, '[G]oto [I]mplementation')
			map('<leader>D', builtin.lsp_type_definitions, 'Type [D]efinitions')
			map('<leader>ds', builtin.lsp_document_symbols, '[D]ocument [S]ymbols')
			map('<leader>ws', builtin.lsp_dynamic_workspace_symbols, '[W]orkspace [S]ymbols')
			map('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame')
			map('<leader>ca', vim.lsp.buf.code_action, '[C]ode [A]ction')
			map('<leader>cla', vim.lsp.codelens.run, 'Run Code[L]ens Action')
			map('<leader>ih', M.toggle_inlay_hints, 'Toggle [I]nlay [H]ints')
			map('<leader>dn', function()
				vim.diagnostic.jump({ count = 1, float = true })
			end, '[D]iagnostic [N]ext')
			map('<leader>dp', function()
				vim.diagnostic.jump({ count = -1, float = true })
			end, '[D]iagnostic [P]revious')
			map('<leader>dq', vim.diagnostic.setloclist, '[D]iagnostic [Q]uickfix')

			map('K', function()
				vim.lsp.buf.hover({ border = 'rounded', max_height = 25, max_width = 120 })
			end, 'Hover Documentation')
			vim.keymap.set({ 'n', 'i' }, '<C-s>', function()
				vim.lsp.buf.signature_help({ border = 'rounded' })
			end, { buffer = event.buf, desc = 'LSP: Signature Help' })

			map('J', vim.diagnostic.open_float, 'Diagnostic Information')

			map('gD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

			-- Document Highlighting logic
			local client = vim.lsp.get_client_by_id(event.data.client_id)
			if client and client:supports_method('textDocument/documentHighlight', event.buf) then
				local group = vim.api.nvim_create_augroup('utk-lsp-highlight', { clear = false })
				vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
					buffer = event.buf,
					group = group,
					callback = vim.lsp.buf.document_highlight,
				})
				vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
					buffer = event.buf,
					group = group,
					callback = vim.lsp.buf.clear_references,
				})
			end
		end,
	})
end

local function lsp_user_commands()
	vim.api.nvim_create_autocmd('LspAttach', {
		group = vim.api.nvim_create_augroup('utk-lsp-attach-usercmds', { clear = true }),
		callback = function(event)
			vim.api.nvim_buf_create_user_command(event.buf, 'Format', function(_)
				vim.lsp.buf.format()
			end, { desc = 'Format current buffer with LSP' })
		end
	})
end

function M.common_capabilities()
	return vim.tbl_deep_extend('force', vim.lsp.protocol.make_client_capabilities(),
		require('cmp_nvim_lsp').default_capabilities())
end

function M.toggle_inlay_hints()
	local bufnr = vim.api.nvim_get_current_buf()
	vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
end

function M.config()
	lsp_keymaps()
	lsp_user_commands()

	local icons = require "user.icons"
	local servers = {
		"cssls", "html", "bashls", "jsonls", "clangd",
		"gopls", "rust_analyzer", "lua_ls", "ts_ls"
	}

	-- Diagnostic Config
	vim.diagnostic.config({
		signs = {
			text = {
				[vim.diagnostic.severity.ERROR] = icons.diagnostics.Error,
				[vim.diagnostic.severity.WARN]  = icons.diagnostics.Warning,
				[vim.diagnostic.severity.HINT]  = icons.diagnostics.Hint,
				[vim.diagnostic.severity.INFO]  = icons.diagnostics.Information,
			},
		},
		virtual_text = false,
		update_in_insert = false,
		underline = true,
		severity_sort = true,
		float = { border = "rounded", source = true },
	})

	local project_config = local_lsp_cfg()
	for _, server in ipairs(servers) do
		local opts = {
			capabilities = M.common_capabilities(),
		}

		-- Load custom settings
		local require_ok, settings = pcall(require, "user.lspsettings." .. server)
		if require_ok then
			opts = vim.tbl_deep_extend("force", opts, settings)
		end

		-- Load local project overrides
		local lcfg = project_config[server]
		if type(lcfg) == 'table' then
			opts = vim.tbl_deep_extend("force", opts, lcfg)
		end

		-- This replaces lspconfig[server].setup(opts)
		-- It defines the config in core and enables it
		vim.lsp.config(server, opts)
		vim.lsp.enable(server)
	end
end

return M
