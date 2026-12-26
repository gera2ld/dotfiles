local M = {}

local lsp = vim.lsp
local mason_packages = vim.fn.stdpath('data') .. '/mason/packages'

-- Servers installed by mason and enabled by mason-lspconfig
M.servers = {
  'astro',
  'cssls',
  'emmet_language_server',
  'eslint',
  'gopls',
  'html',
  'jsonls',
  'lua_ls',
  'marksman',
  'pyright',
  'svelte',
  'vtsls',
  'vue_ls',
}

function M.configure_servers()
  lsp.config('gopls', {
    settings = { gopls = { staticcheck = true } },
  })

  lsp.config('jsonls', {
    settings = {
      json = {
        schemas = require('schemastore').json.schemas(),
        validate = { enable = true },
      },
    },
  })

  lsp.config('lua_ls', {
    settings = {
      Lua = {
        runtime = { version = 'LuaJIT' },
        diagnostics = { globals = { 'vim' } },
        workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
      },
    },
  })

  -- vue_ls only handles template and style, scripts are handled by vtsls with this plugin
  lsp.config('vtsls', {
    filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue' },
    settings = {
      vtsls = {
        tsserver = {
          globalPlugins = {
            {
              name = '@vue/typescript-plugin',
              location = mason_packages .. '/vue-language-server/node_modules/@vue/language-server',
              languages = { 'vue' },
              configNamespace = 'typescript',
            },
          },
        },
      },
    },
  })

  -- not available in mason, comes from the opam switch
  if vim.fn.executable('opam') == 1 then
    lsp.config('ocamllsp', { cmd = { 'opam', 'exec', '--', 'ocamllsp' } })
    lsp.enable('ocamllsp')
  end
end

-- Apply a source action such as `source.organizeImports` to the whole buffer and wait for it,
-- so that it can be followed by formatting and saving.
function M.apply_source_action(kind)
  local bufnr = vim.api.nvim_get_current_buf()
  local method = 'textDocument/codeAction'
  for _, client in ipairs(lsp.get_clients({ bufnr = bufnr, method = method })) do
    local last = vim.api.nvim_buf_line_count(bufnr)
    local params = lsp.util.make_given_range_params({ 1, 0 }, { last, 0 }, bufnr, client.offset_encoding)
    params.context = { only = { kind }, diagnostics = {} }
    local response = client:request_sync(method, params, 3000, bufnr)
    for _, action in ipairs(response and response.result or {}) do
      if action.kind and vim.startswith(action.kind, kind) and not action.disabled then
        if not action.edit and client:supports_method('codeAction/resolve', bufnr) then
          local resolved = client:request_sync('codeAction/resolve', action, 3000, bufnr)
          action = resolved and resolved.result or action
        end
        if action.edit then
          lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
        end
        if type(action.command) == 'table' then
          client:request_sync('workspace/executeCommand', {
            command = action.command.command,
            arguments = action.command.arguments,
          }, 3000, bufnr)
        end
        return
      end
    end
  end
end

-- operatorfunc for code actions, e.g. `<leader>aap` for the current paragraph
local operator_kinds
function M.code_action_operator()
  local first = vim.api.nvim_buf_get_mark(0, '[')
  local last = vim.api.nvim_buf_get_mark(0, ']')
  lsp.buf.code_action({
    context = operator_kinds and { only = operator_kinds } or nil,
    range = { start = first, ['end'] = last },
  })
end

local function code_action_operator(kinds)
  return function()
    operator_kinds = kinds
    vim.o.operatorfunc = "v:lua.require'lsp_options'.code_action_operator"
    return 'g@'
  end
end

-- Select the innermost symbol of the given kinds around the cursor
local function select_symbol(kinds, inner)
  local bufnr = vim.api.nvim_get_current_buf()
  local method = 'textDocument/documentSymbol'
  local row = vim.api.nvim_win_get_cursor(0)[1] - 1
  local found
  local function visit(symbols)
    for _, symbol in ipairs(symbols) do
      local range = symbol.range or symbol.location.range
      if range.start.line <= row and row <= range['end'].line then
        if vim.tbl_contains(kinds, lsp.protocol.SymbolKind[symbol.kind]) then
          if not found or range.start.line >= found.start.line then found = range end
        end
        visit(symbol.children or {})
      end
    end
  end
  for _, client in ipairs(lsp.get_clients({ bufnr = bufnr, method = method })) do
    local params = { textDocument = lsp.util.make_text_document_params(bufnr) }
    local response = client:request_sync(method, params, 1000, bufnr)
    visit(response and response.result or {})
    if found then break end
  end

  if vim.fn.mode():match('^[vV\22]') then vim.cmd('normal! \27') end
  if not found then return end
  local first, last = found.start.line + 1, found['end'].line + 1
  if inner then
    first, last = first + 1, last - 1
    if first > last then return end
  end
  vim.cmd(('normal! %dGV%dG'):format(first, last))
end

-- Scroll the hover window if there is one
local function scroll_float(key)
  return function()
    local win = vim.b.lsp_floating_preview
    if win and vim.api.nvim_win_is_valid(win) then
      vim.schedule(function()
        vim.api.nvim_win_call(win, function()
          vim.cmd.normal({ vim.keycode(key), bang = true })
        end)
      end)
      return ''
    end
    return key
  end
end

local function on_attach(event)
  local bufnr = event.buf
  local client = assert(lsp.get_client_by_id(event.data.client_id))

  local function map(mode, lhs, rhs, opts)
    vim.keymap.set(mode, lhs, rhs, vim.tbl_extend('force', { buffer = bufnr, silent = true }, opts or {}))
  end

  -- GoTo code navigation, `nowait` because of the default `gr*` mappings
  local fzf = require('fzf-lua')
  map('n', 'gd', function() fzf.lsp_definitions() end)
  map('n', '<leader>wgd', function() fzf.lsp_definitions({ jump1_action = fzf.actions.file_tabedit }) end)
  map('n', '<leader>vgd', function() fzf.lsp_definitions({ jump1_action = fzf.actions.file_vsplit }) end)
  map('n', 'gy', function() fzf.lsp_typedefs() end)
  map('n', 'gi', function() fzf.lsp_implementations() end)
  map('n', 'gr', function() fzf.lsp_references() end, { nowait = true })

  map('n', 'K', function() lsp.buf.hover({ border = 'rounded' }) end)
  map('n', '<C-f>', scroll_float('<C-f>'), { expr = true })
  map('n', '<C-b>', scroll_float('<C-b>'), { expr = true })

  map('n', '<leader>rn', lsp.buf.rename)

  -- `gq` uses the language server through 'formatexpr'
  if client:supports_method('textDocument/rangeFormatting', bufnr) then
    map({ 'n', 'x' }, '<leader>f', 'gq')
  end

  -- Code actions for a motion or the selection
  map('n', '<leader>a', code_action_operator(), { expr = true })
  map('x', '<leader>a', lsp.buf.code_action)
  map('n', '<leader>r', code_action_operator({ 'refactor' }), { expr = true })
  map('x', '<leader>r', function() lsp.buf.code_action({ context = { only = { 'refactor' } } }) end)
  -- Code actions at the cursor, for the whole file, and quickfix
  map('n', '<leader>ac', lsp.buf.code_action)
  map('n', '<leader>as', function() lsp.buf.code_action({ context = { only = { 'source' } } }) end)
  map('n', '<leader>re', function() lsp.buf.code_action({ context = { only = { 'refactor' } } }) end)
  map('n', '<leader>qf', function()
    lsp.buf.code_action({
      context = { only = { 'quickfix' } },
      filter = function(action) return action.isPreferred == true end,
      apply = true,
    })
  end)
  map('n', '<leader>cl', lsp.codelens.run)

  -- Function and class text objects
  local functions = { 'Function', 'Method', 'Constructor' }
  local classes = { 'Class', 'Interface', 'Struct' }
  map({ 'x', 'o' }, 'if', function() select_symbol(functions, true) end)
  map({ 'x', 'o' }, 'af', function() select_symbol(functions, false) end)
  map({ 'x', 'o' }, 'ic', function() select_symbol(classes, true) end)
  map({ 'x', 'o' }, 'ac', function() select_symbol(classes, false) end)

  -- Highlight the symbol and its references when the cursor is idle
  if client:supports_method('textDocument/documentHighlight', bufnr) then
    local group = vim.api.nvim_create_augroup('LspHighlight', { clear = false })
    vim.api.nvim_clear_autocmds({ group = group, buffer = bufnr })
    vim.api.nvim_create_autocmd('CursorHold', {
      group = group,
      buffer = bufnr,
      callback = lsp.buf.document_highlight,
    })
    vim.api.nvim_create_autocmd({ 'CursorMoved', 'InsertEnter', 'BufLeave' }, {
      group = group,
      buffer = bufnr,
      callback = lsp.buf.clear_references,
    })
  end
end

function M.setup()
  vim.diagnostic.config({
    virtual_text = true,
    severity_sort = true,
    float = { border = 'rounded' },
  })

  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('LspOptions', {}),
    callback = on_attach,
  })

  local map = vim.keymap.set
  local silent = { silent = true }

  local function jump(count)
    return function()
      vim.diagnostic.jump({
        count = count,
        on_jump = function(_, bufnr) vim.diagnostic.open_float({ bufnr = bufnr, scope = 'cursor', focus = false }) end,
      })
    end
  end
  map('n', '[g', jump(-1), silent)
  map('n', ']g', jump(1), silent)

  -- Grow the selection by syntax node
  map({ 'n', 'x' }, '<C-s>', function()
    if vim.fn.mode() == 'n' then vim.cmd('normal! v') end
    if vim.treesitter.get_parser(nil, nil, { error = false }) then
      vim.treesitter.select('parent', vim.v.count1)
    else
      lsp.buf.selection_range(vim.v.count1)
    end
  end, silent)

  -- Used by blink.cmp when there is no documentation to scroll
  map('i', '<C-f>', '<Right>', silent)
  map('i', '<C-b>', '<Left>', silent)

  -- `:Fold` to fold the current buffer, or `:Fold imports|comment|region`
  vim.api.nvim_create_user_command('Fold', function(args)
    vim.wo[0][0].foldmethod = 'expr'
    vim.wo[0][0].foldexpr = 'v:lua.vim.lsp.foldexpr()'
    if args.args == '' then
      vim.wo[0][0].foldlevel = 0
    else
      vim.wo[0][0].foldlevel = 99
      lsp.foldclose(args.args)
    end
  end, {
    nargs = '?',
    complete = function() return { 'comment', 'imports', 'region' } end,
  })

  -- `:OR` to organize imports of the current buffer
  vim.api.nvim_create_user_command('OR', function() M.apply_source_action('source.organizeImports') end, {})

  -- Lists
  map('n', '<space>a', '<cmd>FzfLua diagnostics_workspace<cr>', silent)
  map('n', '<space>e', '<cmd>Mason<cr>', silent)
  map('n', '<space>c', '<cmd>FzfLua commands<cr>', silent)
  map('n', '<space>s', '<cmd>FzfLua lsp_live_workspace_symbols<cr>', silent)
  map('n', '<space>j', '<cmd>cnext<cr>', silent)
  map('n', '<space>k', '<cmd>cprev<cr>', silent)
  map('n', '<space>p', '<cmd>FzfLua resume<cr>', silent)
  map('n', '<space>y', '<cmd>FzfLua registers<cr>', silent)
end

return M
