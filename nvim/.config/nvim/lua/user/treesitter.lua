local M = {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
}

local ensure_installed = {
	"bash",
	"c",
	"html",
	"lua",
	"luadoc",
	"markdown",
	"markdown_inline",
	"vim",
	"vimdoc",
	"rust",
	"go",
	"javascript",
	"typescript",
	"json",
	"yaml",
	"toml",
	"python",
	"query",
}

function M.config()
	local treesitter = require('nvim-treesitter')
	treesitter.setup {}
	treesitter.install(ensure_installed)

	local function try_attach(buf, language)
		-- Installation may finish after the buffer was closed or changed filetype.
		if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then return end
		if vim.treesitter.language.get_lang(vim.bo[buf].filetype) ~= language then return end
		if not vim.treesitter.language.add(language) then return end

		vim.treesitter.start(buf, language)
		if vim.treesitter.query.get(language, 'indents') then
			vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
		end
	end

	local available = treesitter.get_available()
	vim.api.nvim_create_autocmd('FileType', {
		group = vim.api.nvim_create_augroup('utk-treesitter', { clear = true }),
		callback = function(args)
			local language = vim.treesitter.language.get_lang(args.match)
			if not language then return end

			if vim.list_contains(treesitter.get_installed('parsers'), language) then
				try_attach(args.buf, language)
			elseif vim.list_contains(available, language) then
				treesitter.install(language):await(function(err, installed)
					if err or installed == false then return end
					vim.schedule(function() try_attach(args.buf, language) end)
				end)
			else
				-- A parser may be provided by Neovim or another plugin.
				try_attach(args.buf, language)
			end
		end,
	})
end

return M
