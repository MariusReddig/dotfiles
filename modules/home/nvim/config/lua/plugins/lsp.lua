local capabilities = require("cmp_nvim_lsp").default_capabilities(vim.lsp.protocol.make_client_capabilities())
local wk = require("which-key")
local augroup = vim.api.nvim_create_augroup("LspFormatting", {})

local code_filetypes = {
  "lua",
  "nix",
  "c",
  "cpp",
  "objc",
  "objcpp",
  "java",
  "python",
  "rust",
  "go",
  "javascript",
  "typescript",
  "html",
  "css",
  "json",
  "yaml",
  "toml",
  "sh",
  "bash",
  "zsh",
  "vim",
  "vimwiki",
}

-- Format on save
local function setup_formatting(client, bufnr, name)
  if client.supports_method("textDocument/formatting") then
    vim.api.nvim_clear_autocmds({ group = augroup, buffer = bufnr })
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = augroup,
      buffer = bufnr,
      callback = function()
        vim.lsp.buf.format({
          async = false,
          bufnr = bufnr,
          filter = function(c)
            return c.name == name
          end,
        })
      end,
    })
  end
end

-- Buffer-local keymaps
local function bufmap(bufnr, keys, func, desc)
  vim.keymap.set("n", keys, func, { buffer = bufnr, desc = desc })
end

-- Check if buffer is a code file
local function is_code_file(bufnr)
  local ft = vim.bo[bufnr].filetype
  return vim.tbl_contains(code_filetypes, ft)
end

-- LSP attach function
local function on_attach(client, bufnr)
  -- Format on save
  setup_formatting(client, bufnr, client.name)

  -- User command
  vim.api.nvim_buf_create_user_command(bufnr, "Format", function()
    vim.lsp.buf.format()
  end, {})

  -- Only add LSP keymaps for code files
  if is_code_file(bufnr) then
    -- LSP keymaps (which-key auto-detects them from the 'desc' parameter)
    bufmap(bufnr, "<localleader>r", vim.lsp.buf.rename, "Rename")
    bufmap(bufnr, "<localleader>a", vim.lsp.buf.code_action, "Code Action")
    bufmap(bufnr, "<localleader>f", function()
      vim.lsp.buf.format()
    end, "Format")

    bufmap(bufnr, "gd", vim.lsp.buf.definition, "Go to Definition")
    bufmap(bufnr, "gD", vim.lsp.buf.declaration, "Go to Declaration")
    bufmap(bufnr, "gI", vim.lsp.buf.implementation, "Go to Implementation")
    bufmap(bufnr, "gr", require("telescope.builtin").lsp_references, "Go to References")
    bufmap(bufnr, "gt", vim.lsp.buf.type_definition, "Go to Type Definition")

    bufmap(bufnr, "K", vim.lsp.buf.hover, "Hover Documentation")

    bufmap(bufnr, "<localleader>s", require("telescope.builtin").lsp_document_symbols, "Document Symbols")
    bufmap(bufnr, "<localleader>S", require("telescope.builtin").lsp_dynamic_workspace_symbols, "Workspace Symbols")

    -- Only need this to group LSP keymaps under <localleader>
    wk.add({ { "<localleader>", group = "LSP", buffer = bufnr } })
  end
end

-- ============================================================================
-- LSP Server Configurations
-- ============================================================================

-- Lua Language Server (with Hyprland stubs)
vim.lsp.config("lua_ls", {
  cmd = { "lua-language-server" },
  filetypes = { "lua" },
  root_markers = { ".luarc.json", ".git" },
  capabilities = capabilities,
  on_attach = on_attach,
  settings = {
    Lua = {
      runtime = { version = "LuaJIT" },
      diagnostics = {
        globals = { "vim", "hl" },
        disable = { "lowercase-global" },
      },
      workspace = {
        library = {
          [vim.fn.expand("$VIMRUNTIME/lua")] = true,
          [vim.fn.expand("$VIMRUNTIME/lua/vim/lsp")] = true,
          ["/run/current-system/usr/share/hypr/stubs"] = true,
        },
        maxPreload = 100000,
        preloadFileSize = 10000,
        checkThirdParty = false,
      },
      telemetry = { enable = false },
    },
  },
})

-- Nix
vim.lsp.config("nil_ls", {
  cmd = { "nil" },
  filetypes = { "nix" },
  capabilities = capabilities,
  on_attach = on_attach,
})

-- C/C++
vim.lsp.config("clangd", {
  cmd = {
    "clangd",
    "--background-index",
    "--clang-tidy",
    "--header-insertion=iwyu",
    "--header-insertion-decorators",
    "--completion-style=detailed",
    "--compile-commands-dir=build",
    "--function-arg-placeholders",
    "--limit-results=0",
  },
  filetypes = { "c", "cpp", "objc", "objcpp" },
  capabilities = capabilities,
  on_attach = function(client, bufnr)
    on_attach(client, bufnr)

    -- Clangd-specific keymap (only for code files)
    if is_code_file(bufnr) then
      vim.keymap.set("n", "<localleader>h", "<cmd>ClangdSwitchSourceHeader<cr>", {
        buffer = bufnr,
        desc = "Switch Source/Header",
      })
      -- No wk.add needed! which-key auto-detects it
    end

    vim.lsp.inlay_hint.enable(true)
  end,
  init_options = {
    usePlaceholders = true,
    completeUnimported = true,
    clangdFileStatus = true,
  },
})

-- Rust
vim.lsp.config("rust_analyzer", {
  cmd = { "rust-analyzer" },
  filetypes = { "rust" },
  capabilities = capabilities,
  on_attach = function(client, bufnr)
    on_attach(client, bufnr)
    if is_code_file(bufnr) then
      vim.lsp.inlay_hint.enable(true)
    end
  end,
  settings = {
    ["rust-analyzer"] = {
      check = { command = "clippy" },
    },
  },
})

-- Java
-- NOTE: no `cmd` override here on purpose: nvim-lspconfig's bundled jdtls
-- default (lsp/jdtls.lua) provides a `cmd` function that gives every project
-- root its own `-data` workspace dir. Overriding `cmd` with a plain table
-- would clobber that function and make all Java projects share one jdtls
-- workspace (stale-cache footgun).
vim.lsp.config("jdtls", {
  filetypes = { "java" },
  capabilities = capabilities,
  -- Root = nearest ancestor containing `src/main/java`, not the nearest
  -- `.git`. This repo holds multiple per-task subfolders (e.g. mastermind/)
  -- under one top-level .git, so git-based root detection picks the repo
  -- root instead of the task folder and breaks `sourcePaths` below.
  root_dir = function(bufnr, on_dir)
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local root = vim.fs.root(fname, function(name, path)
      return name == "src" and vim.uv.fs_stat(vim.fs.joinpath(path, "src", "main", "java")) ~= nil
    end)
    on_dir(root)
  end,
  settings = {
    java = {
      configuration = {
        updateBuildConfiguration = "automatic",
      },
      project = {
        -- Picks up jars sitting in the project (e.g. org.sat4j.core.jar)
        -- for projects with no Maven/Gradle build file.
        referencedLibraries = {
          "**/*.jar",
        },
        -- Projects with no pom.xml/build.gradle can't be auto-detected;
        -- without this jdtls guesses the source root per-file and gets it
        -- wrong whenever a directory mixes multiple packages.
        sourcePaths = {
          "src/main/java",
        },
      },
    },
  },
  on_attach = function(client, bufnr)
    on_attach(client, bufnr)
    vim.api.nvim_buf_set_option(bufnr, "omnifunc", "v:lua.vim.lsp.omnifunc")
    vim.diagnostic.config({
      virtual_text = true,
      signs = true,
      update_in_insert = false,
    })
  end,
})

-- ============================================================================
-- Enable LSP Servers
-- ============================================================================

vim.lsp.enable("lua_ls")
vim.lsp.enable("nil_ls")
vim.lsp.enable("clangd")
vim.lsp.enable("rust_analyzer")
vim.lsp.enable("jdtls")
