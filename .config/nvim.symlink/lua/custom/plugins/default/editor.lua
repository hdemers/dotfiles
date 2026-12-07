return {
  -- Detect tabstop and shiftwidth automatically
  { 'tpope/vim-sleuth', enabled = true },
  -- This plugin adds which-key entries for vim-unimpaired, which is a dependency.
  -- {
  --   'afreakk/unimpaired-which-key.nvim',
  --   dependencies = { 'tpope/vim-unimpaired' },
  --   config = function()
  --     local wk = require 'which-key'
  --     wk.add(require 'unimpaired-which-key')
  --   end,
  -- },
  { -- Useful plugin to show you pending keybinds.
    'folke/which-key.nvim',
    event = 'VeryLazy',
    opts = {
      preset = 'modern',
      filter = function(mapping)
        if not vim.t.show_me_id or mapping.mode ~= 'n' then
          return true
        end
        local prefix = vim.keycode((vim.g.mapleader or '\\') .. 't')
        local lhs = vim.keycode(mapping.lhs)
        if lhs == prefix or lhs:sub(1, #prefix) ~= prefix then
          return true
        end
        -- Hide unrelated entries, not their actual mappings.
        return type(mapping.desc) == 'string' and mapping.desc:find '^ShowMe:' ~= nil
      end,
    },
    init = function()
      local wk = require 'which-key'

      -- Document existing key chains
      wk.add {
        { '<leader>b', group = 'Buffer' },
        { '<leader>c', group = 'Code' },
        { '<leader>s', group = 'Search' },
        { '<leader>a', group = 'AI' },
      }

      -- WhichKey caches by buffer, but a source buffer can also be in a tour tab.
      vim.api.nvim_create_autocmd('TabEnter', {
        group = vim.api.nvim_create_augroup('which-key-tour-context', { clear = true }),
        callback = function()
          -- Tour metadata and local mappings are installed after TabEnter.
          vim.schedule(function()
            local buffers = package.loaded['which-key.buf']
            if buffers then
              buffers.clear()
            end
          end)
        end,
      })
    end,
    keys = {
      {
        '<leader>?',
        function()
          require('which-key').show { global = false }
        end,
        desc = 'Buffer local keymaps (which-key)',
      },
    },
  },

  {
    'nvim-mini/mini.nvim',
    lazy = false,
    keys = {},
    config = function()
      -- Better Around/Inside textobjects
      require('mini.ai').setup { n_lines = 500 }

      -- Add/delete/replace surroundings (brackets, quotes, etc.)
      require('mini.surround').setup {
        -- Module mappings. Use `''` (empty string) to disable one.
        mappings = {
          add = 'gsa', -- Add surrounding in Normal and Visual modes
          delete = 'gsd', -- Delete surrounding
          find = 'gsf', -- Find surrounding (to the right)
          find_left = 'gsF', -- Find surrounding (to the left)
          highlight = 'gsh', -- Highlight surrounding
          replace = 'gsr', -- Replace surrounding
          update_n_lines = 'gsn', -- Update `n_lines`

          suffix_last = 'l', -- Suffix to search with "prev" method
          suffix_next = 'n', -- Suffix to search with "next" method
        },
      }
      -- Go forward/backward with square brackets
      require('mini.bracketed').setup {
        -- First-level elements are tables describing behavior of a target:
        --
        -- - <suffix> - single character suffix. Used after `[` / `]` in mappings.
        --   For example, with `b` creates `[B`, `[b`, `]b`, `]B` mappings.
        --   Supply empty string `''` to not create mappings.
        --
        -- - <options> - table overriding target options.
        --
        -- See `:h MiniBracketed.config` for more info.
        buffer = { suffix = '', options = {} },
        comment = { suffix = '', options = {} },
        conflict = { suffix = 'x', options = {} },
        diagnostic = { suffix = '', options = {} },
        file = { suffix = '', options = {} },
        indent = { suffix = '', options = {} },
        jump = { suffix = '', options = {} },
        location = { suffix = '', options = {} },
        oldfile = { suffix = 'o', options = {} },
        quickfix = { suffix = '', options = {} },
        treesitter = { suffix = '', options = {} },
        undo = { suffix = '', options = {} },
        window = { suffix = '', options = {} },
        yank = { suffix = '', options = {} },
      }

      -- Simple and easy statusline.
      --  You could remove this setup call if you don't like it,
      --  and try some other statusline plugin
      local statusline = require 'mini.statusline'
      -- set use_icons to true if you have a Nerd Font
      statusline.setup { use_icons = vim.g.have_nerd_font }

      -- Remove the file info section. Don't need that.
      statusline.section_fileinfo = function()
        return ''
      end
    end,
  },
  {
    'stevearc/oil.nvim',
    enabled = true,
    ---@module 'oil'
    ---@type oil.SetupOpts
    opts = {},
    -- Optional dependencies
    -- dependencies = { { 'echasnovski/mini.icons', opts = {} } },
    dependencies = { 'nvim-tree/nvim-web-devicons' }, -- use if prefer nvim-web-devicons
    config = function(_, opts)
      require('oil').setup(opts)
      vim.keymap.set('n', '-', '<CMD>Oil<CR>', { desc = 'Open parent directory' })
    end,
  },
  {
    'rcarriga/nvim-notify',
    enabled = true,
    keys = {},
    opts = {
      render = 'compact',
      timeout = 3000,
      max_height = function()
        return math.floor(vim.o.lines * 0.75)
      end,
      max_width = function()
        return math.floor(vim.o.columns * 0.75)
      end,
      on_open = function(win)
        vim.api.nvim_win_set_config(win, { zindex = 100 })
      end,
      -- top_down = false,
    },
    config = function(_, opts)
      local stages_util = require 'notify.stages.util'

      -- Custom stages to show notifications at the bottom left of the screen.
      local stages = {
        function(state)
          local next_row = stages_util.available_slot(
            state.open_windows,
            state.message.height + 2,
            stages_util.DIRECTION.BOTTOM_UP
          )

          if not next_row then
            return nil
          end

          return {
            relative = 'editor',
            anchor = 'NE',
            width = state.message.width,
            height = state.message.height,
            col = 1,
            row = next_row,
            border = 'rounded',
            style = 'minimal',
            opacity = 0,
          }
        end,
        function(state, win)
          return {
            opacity = { 100 },
            col = { 1 },
            row = {
              stages_util.slot_after_previous(
                win,
                state.open_windows,
                stages_util.DIRECTION.BOTTOM_UP
              ),
              frequency = 3,
              complete = function()
                return true
              end,
            },
          }
        end,
        function(state, win)
          return {
            col = { 1 },
            time = true,
            row = {
              stages_util.slot_after_previous(
                win,
                state.open_windows,
                stages_util.DIRECTION.BOTTOM_UP
              ),
              frequency = 3,
              complete = function()
                return true
              end,
            },
          }
        end,
        function(state, win)
          return {
            width = {
              1,
              frequency = 2.5,
              damping = 0.9,
              complete = function(cur_width)
                return cur_width < 3
              end,
            },
            opacity = {
              0,
              frequency = 2,
              complete = function(cur_opacity)
                return cur_opacity <= 4
              end,
            },
            col = { 1 },
            row = {
              stages_util.slot_after_previous(
                win,
                state.open_windows,
                stages_util.DIRECTION.BOTTOM_UP
              ),
              frequency = 3,
              complete = function()
                return true
              end,
            },
          }
        end,
      }

      opts.stages = stages
      require('notify').setup(opts)
    end,
  },
  {
    'folke/noice.nvim',
    event = 'VeryLazy',
    dependencies = {
      -- if you lazy-load any plugin below, make sure to add proper `module="..."` entries
      'MunifTanjim/nui.nvim',
      -- OPTIONAL:
      --   `nvim-notify` is only needed, if you want to use the notification view.
      --   If not available, we use `mini` as the fallback
      'rcarriga/nvim-notify',
    },
    opts = {
      lsp = {
        override = {
          ['vim.lsp.util.convert_input_to_markdown_lines'] = true,
          ['vim.lsp.util.stylize_markdown'] = true,
          ['cmp.entry.get_documentation'] = true,
        },
      },
      routes = {
        {
          filter = {
            event = 'msg_show',
            any = {
              { find = '%d+L, %d+B' },
              { find = '; after #%d+' },
              { find = '; before #%d+' },
            },
          },
          view = 'mini',
        },
      },
      presets = {
        bottom_search = true,
        command_palette = true,
        long_message_to_split = true,
        inc_rename = true,
      },
      cmdline = {
        format = {
          cmdline = {
            icon = '>',
          },
        },
      },
    },
    -- stylua: ignore
    keys = {
      -- { '<S-Enter>', function() require('noice').redirect(vim.fn.getcmdline()) end, mode = 'c', desc = 'Redirect Cmdline', },
      { '<leader>snl', function() require('noice').cmd 'last' end, desc = 'Noice Last Message', },
      { '<leader>sni', function() require('noice').cmd 'history' end, desc = 'Noice History', },
      { '<leader>sna', function() require('noice').cmd 'all' end, desc = 'Noice All', },
      { '<leader>snd', function() require('noice').cmd 'dismiss' end, desc = 'Dismiss All', },
      {
        '<c-f>',
        function()
          if not require('noice.lsp').scroll(4) then
            return '<c-f>'
          end
        end,
        silent = true,
        expr = true,
        desc = 'Scroll forward',
        mode = { 'i', 'n', 's' },
      },
      {
        '<c-b>',
        function()
          if not require('noice.lsp').scroll(-4) then
            return '<c-b>'
          end
        end,
        silent = true,
        expr = true,
        desc = 'Scroll backward',
        mode = { 'i', 'n', 's' },
      },
    },
    init = function()
      require('which-key').add { { '<leader>sn', group = 'Noice' } }
    end,
  },
  {
    'ggandor/leap.nvim',
    enabled = false,
    config = function()
      vim.keymap.set({ 'n', 'x', 'o' }, 'f', '<Plug>(leap)')
      -- vim.keymap.set({ 'n', 'x', 'o' }, 'F', '<Plug>(leap-backward)')
      vim.keymap.set({ 'n', 'x', 'o' }, 'gl', '<Plug>(leap-from-window)')
    end,
  },
  {
    'tzachar/highlight-undo.nvim',
    enabled = false,
    opts = {
      duration = 700,
      undo = {
        hlgroup = 'CurSearch',
        mode = 'n',
        lhs = 'u',
        map = 'undo',
        opts = {},
      },
      redo = {
        hlgroup = 'IncSearch',
        mode = 'n',
        lhs = '<C-r>',
        map = 'redo',
        opts = {},
      },
      highlight_for_count = true,
    },
  },
  { 'jeffrom/nvim-osc7577', lazy = false },
  {
    'stevearc/resession.nvim',
    opts = {
      autosave = {
        enabled = true,
        interval = 60,
        notify = false,
      },
      extensions = {
        plugin = {},
      },
    },
    config = function(_, opts)
      local resession = require 'resession'
      resession.setup(opts)

      vim.keymap.set('n', '<leader>Sd', resession.delete)
      vim.keymap.set('n', '<leader>Sg', resession.list)

      -- Load a dir-specific session when we open Neovim, save it when we exit.
      vim.api.nvim_create_autocmd('VimEnter', {
        callback = function()
          local argc = vim.fn.argc(-1)
          local argv = vim.v.argv
          local has_options = false
          for i = 2, #argv do
            if argv[i]:sub(1, 1) == '-' and argv[i] ~= '--embed' then
              has_options = true
              break
            end
          end
          if argc == 0 and not has_options then
            resession.load(vim.fn.getcwd(), { dir = 'dirsession', silence_errors = true })
          end
        end,
        nested = true,
      })

      vim.api.nvim_create_autocmd('VimLeavePre', {
        callback = function()
          local session_name = vim.fn.getcwd()
          -- Close transient jj-log views before serializing the remaining tabs.
          -- Do not load the plugin just to close it, or do this during autosave.
          local jujutsu = package.loaded.jujutsu
          if jujutsu and jujutsu.close_all then
            jujutsu.close_all()
          end
          resession.save(session_name, { dir = 'dirsession', notify = false })
        end,
      })
    end,
  },
  {
    'folke/flash.nvim',
    event = 'VeryLazy',
    ---@type Flash.Config
    opts = {
      modes = {
        char = {
          keys = { 'f', 'F', ';', ',' },
        },
      },
    },
    -- stylua: ignore
    keys = {
      { 't', mode = { 'n', 'x', 'o' }, function() require('flash').jump() end, desc = 'Flash', },
      { 'T', mode = { 'n', 'x', 'o' }, function() require('flash').treesitter() end, desc = 'Flash Treesitter', },
      { 'r', mode = 'o', function() require('flash').remote() end, desc = 'Remote Flash', },
      { 'R', mode = { 'o', 'x' }, function() require('flash').treesitter_search() end, desc = 'Treesitter Search', },
      { '<c-s>', mode = { 'c' }, function() require('flash').toggle() end, desc = 'Toggle Flash Search', },
    },
  },
  {
    'MeanderingProgrammer/render-markdown.nvim',
    dependencies = {
      'nvim-treesitter/nvim-treesitter',
      'nvim-tree/nvim-web-devicons',
      'folke/snacks.nvim',
    },
    config = function()
      -- Helper to darken a hex color by a percentage
      local function darken_color(hex, percent)
        hex = hex:gsub('#', '')
        local r = tonumber(hex:sub(1, 2), 16)
        local g = tonumber(hex:sub(3, 4), 16)
        local b = tonumber(hex:sub(5, 6), 16)
        r = math.floor(r * (1 - percent))
        g = math.floor(g * (1 - percent))
        b = math.floor(b * (1 - percent))
        return string.format('#%02x%02x%02x', r, g, b)
      end

      -- Set darker code block background if colorscheme doesn't provide one
      local function setup_code_block_bg()
        local normal = vim.api.nvim_get_hl(0, { name = 'Normal' })
        local code_hl = vim.api.nvim_get_hl(0, { name = 'RenderMarkdownCode' })
        -- Only override if Normal has bg and code block doesn't have a distinct one
        if normal.bg and (not code_hl.bg or code_hl.bg == normal.bg) then
          local darker_bg = darken_color(string.format('#%06x', normal.bg), 0.1)
          vim.api.nvim_set_hl(0, 'RenderMarkdownCode', { bg = darker_bg })
        end
      end

      vim.api.nvim_create_autocmd('ColorScheme', {
        desc = 'Ensure render-markdown code blocks have darker background',
        callback = setup_code_block_bg,
      })

      -- Run once for current colorscheme
      setup_code_block_bg()

      ---@module 'render-markdown'
      ---@type render.md.UserConfig
      require('render-markdown').setup {
        latex = {
          enabled = false,
          converter = 'latex2text',
        },
        anti_conceal = { ignore = { table_border = true } },
        heading = {
          signs = { '§' },
        },
        file_types = {
          'markdown',
          'quarto',
          'rmd',
          'codecompanion',
          'copilot-chat',
          'Avante',
        },
        code = {
          language_name = false,
          language_icon = false,
          language_pad = 0,
          sign = false,
          border = 'thick',
        },
      }

      -- Keep wrapped table replacements visible in Normal mode when anti-conceal is off.
      -- This patches a private API; virtual rows are not directly editable.
      local updater = require('render-markdown.core.ui').updater
      local original_hide = updater.hide
      updater.hide = function(self, extmark, range)
        local mark = extmark:get()
        if mark.replace and not self.config.anti_conceal.enabled and self.mode == 'n' then
          -- Let the original function check render modes without its cursor-row exception.
          local proxy = setmetatable({
            get = function()
              local copy = vim.tbl_extend('force', {}, mark)
              copy.replace = nil
              return copy
            end,
          }, { __index = extmark })
          return original_hide(self, proxy, range)
        end
        return original_hide(self, extmark, range)
      end

      local snacks = require 'snacks'
      local state = require 'render-markdown.state'
      local render = require 'render-markdown.api'
      local concealcursor_by_buffer = {}
      snacks
        .toggle({
          name = 'Markdown anti-conceal',
          get = function()
            return state.get(vim.api.nvim_get_current_buf()).anti_conceal.enabled
          end,
          set = function(enabled)
            local buf = vim.api.nvim_get_current_buf()
            local config = state.get(buf)
            local concealcursor = config.win_options.concealcursor
            if concealcursor_by_buffer[buf] == nil then
              concealcursor_by_buffer[buf] = concealcursor.rendered
            end
            config.anti_conceal.enabled = enabled
            concealcursor.rendered = enabled and concealcursor_by_buffer[buf] or 'nvic'
            render.render { buf = buf }
          end,
        })
        :map '<leader>uM'
    end,
  },
  {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    opts = {
      files = { ignored = false },
      styles = {},
      bigfile = { enabled = true },
      bufdelete = { enabled = true },
      explorer = { enabled = true },
      notifier = {
        enabled = true,
        style = 'fancy',
        top_down = false,
        layout = { top = 1 },
      },
      quickfile = { enabled = true },
      statuscolumn = { enabled = true },
      words = { enabled = true },
      scroll = { enabled = true },
      scope = { enabled = true },
      picker = {
        win = {
          -- input window
          input = {
            keys = {
              ['<C-\\>'] = { { 'pick_win', 'jump' }, mode = { 'n', 'i' } },
            },
          },
        },
        sources = {
          undo = {
            win = {
              input = {
                keys = {
                  ['<a-y>'] = {
                    'yank_del',
                    mode = { 'n', 'i' },
                    desc = 'Yank deleted lines',
                  },
                },
              },
              list = {
                keys = {
                  ['yd'] = { 'yank_del', desc = 'Yank deleted lines' },
                  ['ya'] = { 'yank_add', desc = 'Yank added lines' },
                  ['<a-y>'] = { 'yank_del', desc = 'Yank deleted lines' },
                  ['<c-y>'] = { 'yank_add', desc = 'Yank added lines' },
                },
              },
            },
          },
        },
      },
      indent = { enabled = false },
      dashboard = { enabled = true },
    },
    -- stylua: ignore
    keys = { { '<leader>Q', function() Snacks.bufdelete() end, desc = 'Delete buffer' },
      { '<leader><leader>', function() Snacks.picker.buffers() end, desc = 'Buffers', },
      { "<leader>se", function() Snacks.explorer() end, desc = "File Explorer" },
      { '<leader>sf', function() Snacks.picker.files() end, desc = 'Search files', },
      { '<leader>sF', function() Snacks.picker.files { hidden = true } end, desc = 'Search files including hidden', },
      { '<leader>si', function()
          local jj_root = vim.fn.system('jj root 2>/dev/null'):gsub('\n$', '')
          if vim.v.shell_error == 0 then
            Snacks.picker.pick({
              title = 'JJ Files',
              finder = function(opts, ctx)
                return require('snacks.picker.source.proc').proc(
                  ctx:opts({
                    cmd = 'jj',
                    args = { 'file', 'list' },
                    cwd = jj_root,
                    transform = function(item)
                      item.cwd = jj_root
                      item.file = item.text
                    end,
                  }),
                  ctx
                )
              end,
              format = 'file',
              cwd = jj_root,
            })
          else
            Snacks.picker.git_files()
          end
        end, desc = 'Search index files' },
      { '<leader>sC', function() Snacks.picker.files { cwd = vim.fn.stdpath 'config' } end, desc = 'Search config files', },
      { '<leader>ss', function() Snacks.picker.smart() end, desc = 'Search smart', },
      { '<leader>s.', function() Snacks.picker.recent() end, desc = 'Search recent files ("." for repeat)', },
      { '<leader>sg', function() Snacks.picker.grep() end, desc = 'Search with grep', },
      { '<leader>sG', function() Snacks.picker.grep { hidden = true } end, desc = 'Search with grep including hidden', },
      { '<leader>s/', function() Snacks.picker.grep_buffers() end, desc = 'Search buffers with grep', },
      { '<leader>sw', function() Snacks.picker.grep_word() end, desc = 'Grep for word', mode = { 'n', 'x' }, },
      { '<leader>/', function() Snacks.picker.lines() end, desc = 'Fuzzy search of current buffer', },
      { '<leader>sl', function() Snacks.picker.colorschemes() end, desc = 'Search colorschemes', },
      { '<leader>sa', function() Snacks.picker.highlights() end, desc = 'Search highlights', },
      { 'gW', function()
        Snacks.picker.lsp_workspace_symbols {
          -- Drop symbols living in test files (return false to exclude an item)
          transform = function(item)
            local file = item.file or ''
            if file:match '_test%.[%w]+$' or file:match '%.test%.[%w]+$' or file:match '%.spec%.[%w]+$'
              or file:match '/test_[^/]+$' or file:match '/tests?/' or file:match '/__tests__/' then
              return false
            end
          end,
        }
      end, desc = 'Search lsp symbols (no tests)', },
      { 'gO', function() Snacks.picker.lsp_symbols() end, desc = 'Search lsp document symbols', },
      { '<leader>sk', function() Snacks.picker.keymaps() end, desc = 'Search keymaps', },
      { '<leader>sh', function() Snacks.picker.help() end, desc = 'Search help', },
      { '<leader>sr', function() Snacks.picker.resume() end, desc = 'Search resume', },
      { '<leader>su', function() Snacks.picker.undo() end, desc = 'Search undo', },
      { '<leader>sq', function() Snacks.picker.qflist() end, desc = 'Search quickfix', },
      { '<leader>sd', function() Snacks.picker.diagnostics() end, desc = 'Search diagnostics', },
      { '<leader>sD', function() Snacks.picker.diagnostics_buffer() end, desc = 'Search diagnostics in buffer', },
      { '<leader>snh', function() Snacks.notifier.show_history() end, desc = 'Show notification history', },
      { 'grr', function() Snacks.picker.lsp_references() end, nowait = true, desc = 'Go to references', },
      { 'gd', function() Snacks.picker.lsp_definitions() end, desc = 'Go to definition', },
      { "<leader>bsn",  function() Snacks.scratch.open({ft='markdown'}) end, desc = "Open Markdown Scratch Buffer" },
      { "<leader>bss",  function() Snacks.scratch.select() end, desc = "Select Scratch Buffer" },
      -- { "<leader>gr", function() Snacks.picker.gh_pr() end, desc = "GitHub Pull Requests (open)" },
      -- { "<leader>gR", function() Snacks.picker.gh_pr({ state = "all" }) end, desc = "GitHub Pull Requests (all)" },
      { "]r",         function() Snacks.words.jump(vim.v.count1) end, desc = "Next Reference", mode = { "n", "t" } },
      { "[r",         function() Snacks.words.jump(-vim.v.count1) end, desc = "Prev Reference", mode = { "n", "t" } },
      { '<leader>sb', function() Snacks.picker.files { cwd = ',reports', sort = { fields = { 'file:desc' } }, matcher = { sort_empty = true } } end, desc = 'Search reports', },
      {
        '<leader>sc',
        function()
          Snacks.picker.files {
            cwd = 'openspec/changes',
            exclude = { 'archive' },
            title = 'OpenSpec Changes',
            format = function(item, picker)
              local ret = Snacks.picker.format.file(item, picker)
              for _, hl in ipairs(ret) do
                if type(hl.resolve) == 'function' then
                  local old_resolve = hl.resolve
                  hl.resolve = function(max_width)
                    local resolved = old_resolve(max_width)
                    for _, r in ipairs(resolved) do
                      if r[2] == 'SnacksPickerFile' then
                        r[2] = 'SnacksPickerDir'
                      elseif r[2] == 'SnacksPickerDir' then
                        r[2] = 'SnacksPickerFile'
                      end
                    end
                    return resolved
                  end
                end
              end
              return ret
            end,
          }
        end,
        desc = 'Search Openspec changes',
      },
      {
        '<leader>sA',
        function()
          Snacks.picker.files {
            cwd = 'docs/adr',
            title = 'ADRs',
            format = function(item, picker)
              local ret = Snacks.picker.format.file(item, picker)
              for _, hl in ipairs(ret) do
                if type(hl.resolve) == 'function' then
                  local old_resolve = hl.resolve
                  hl.resolve = function(max_width)
                    local resolved = old_resolve(max_width)
                    for _, r in ipairs(resolved) do
                      if r[2] == 'SnacksPickerFile' then
                        r[2] = 'SnacksPickerDir'
                      elseif r[2] == 'SnacksPickerDir' then
                        r[2] = 'SnacksPickerFile'
                      end
                    end
                    return resolved
                  end
                end
              end
              return ret
            end,
          }
        end,
        desc = 'Search ADRs',
      },
      {
        '<leader>sS',
        function()
          Snacks.picker.files {
            cwd = 'openspec/specs',
            title = 'OpenSpec Specs',
            format = function(item, picker)
              local ret = Snacks.picker.format.file(item, picker)
              for _, hl in ipairs(ret) do
                if type(hl.resolve) == 'function' then
                  local old_resolve = hl.resolve
                  hl.resolve = function(max_width)
                    local resolved = old_resolve(max_width)
                    for _, r in ipairs(resolved) do
                      if r[2] == 'SnacksPickerFile' then
                        r[2] = 'SnacksPickerDir'
                      elseif r[2] == 'SnacksPickerDir' then
                        r[2] = 'SnacksPickerFile'
                      end
                    end
                    return resolved
                  end
                end
              end
              return ret
            end,
          }
        end,
        desc = 'Search specs',
      },
    },
    init = function()
      vim.api.nvim_create_autocmd('User', {
        pattern = 'VeryLazy',
        callback = function()
          -- Setup some globals for debugging (lazy-loaded)
          _G.dd = function(...)
            Snacks.debug.inspect(...)
          end
          _G.bt = function()
            Snacks.debug.backtrace()
          end
          vim.print = _G.dd -- Override print to use snacks for `:=` command

          -- Create some toggle mappings
          local wk = require 'which-key'
          wk.add {
            { '<leader>u', group = 'Toggles' },
          }
          Snacks.toggle.option('spell', { name = 'Spelling' }):map '<leader>us'
          Snacks.toggle.option('wrap', { name = 'Wrap' }):map '<leader>uw'
          Snacks.toggle
            .option('relativenumber', { name = 'Relative Number' })
            :map '<leader>uL'
          Snacks.toggle.diagnostics():map '<leader>ud'
          Snacks.toggle.line_number():map '<leader>ul'
          Snacks.toggle
            .option(
              'conceallevel',
              { off = 0, on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2 }
            )
            :map '<leader>uc'
          Snacks.toggle.treesitter():map '<leader>uT'
          Snacks.toggle
            .option('background', { off = 'light', on = 'dark', name = 'Dark Background' })
            :map '<leader>ub'
          Snacks.toggle.inlay_hints():map '<leader>uh'
          Snacks.toggle.indent():map '<leader>ug'
          Snacks.toggle.dim():map '<leader>um'
          Snacks.toggle.zen():map '<leader>uz'
          Snacks.toggle
            .option('cursorcolumn', { name = 'Cursor column' })
            :map '<leader>uo'
          Snacks.toggle.option('cursorline', { name = 'Cursor line' }):map '<leader>ur'
          Snacks.toggle.scroll():map '<leader>ua'
        end,

        vim.keymap.set('n', '<leader>uD', function()
          local bufnr = vim.api.nvim_get_current_buf()
          vim.diagnostic.enable(
            not vim.diagnostic.is_enabled { bufnr = bufnr },
            { bufnr = bufnr }
          )
        end, { desc = 'Toggle diagnostics for current buffer' }),
      })
    end,
  },
  {
    'swaits/zellij-nav.nvim',
    lazy = true,
    event = 'VeryLazy',
    keys = {
      {
        '<a-h>',
        '<cmd>ZellijNavigateLeft<cr>',
        { silent = true, desc = 'navigate left or tab' },
      },
      {
        '<a-j>',
        '<cmd>ZellijNavigateDown<cr>',
        { silent = true, desc = 'navigate down' },
      },
      {
        '<a-k>',
        '<cmd>ZellijNavigateUp<cr>',
        { silent = true, desc = 'navigate up' },
      },
      {
        '<a-l>',
        '<cmd>ZellijNavigateRight<cr>',
        { silent = true, desc = 'navigate right or tab' },
      },
    },
    opts = {},
  },
  {
    'yousefhadder/markdown-plus.nvim',
    ft = 'markdown',
    opts = {}, -- Required: calls setup() with default options
  },
  {
    '2kabhishek/nerdy.nvim',
    dependencies = {
      'folke/snacks.nvim',
    },
    cmd = 'Nerdy',
    opts = {
      max_recents = 30, -- Configure recent icons limit
      copy_to_clipboard = false, -- Copy glyph to clipboard instead of inserting
      copy_register = '+', -- Register to use for copying (if `copy_to_clipboard` is true)
    },
    keys = {
      { '<leader>in', ':Nerdy list<CR>', desc = 'Browse nerd icons' },
      { '<leader>iN', ':Nerdy recents<CR>', desc = 'Browse recent nerd icons' },
    },
  },
  {
    'f-person/auto-dark-mode.nvim',
    opts = {
      -- your configuration comes here
      -- or leave it empty to use the default settings
      -- refer to the configuration section below
    },
  },
  {
    'afonsofrancof/OSC11.nvim',
    opts = {
      -- Function to call when switching to dark theme
      on_dark = function()
        vim.opt.background = 'dark'
      end,
      -- Function to call when switching to light theme
      on_light = function()
        vim.opt.background = 'light'
      end,
    },
  },
  {
    'cavanaug/render-markdown-mermaid.nvim',
    ft = 'markdown',
    dependencies = {
      'nvim-treesitter/nvim-treesitter',
      'MeanderingProgrammer/render-markdown.nvim',
    },
    config = function(_, opts)
      -- Ensure the global lovely-mermaid npm package exists; install it once if missing.
      local wrapper = vim.fn.stdpath 'config' .. '/mermaid/lovely-render.mjs'
      if vim.fn.executable 'node' == 0 or vim.fn.executable 'npm' == 0 then
        vim.notify(
          'render-markdown-mermaid: node/npm not found, mermaid diagrams will not render',
          vim.log.levels.WARN
        )
      elseif vim.system({ 'node', wrapper, '--check' }):wait().code ~= 0 then
        vim.notify 'Installing lovely-mermaid (npm install -g lovely-mermaid)…'
        local install = vim.system({ 'npm', 'install', '-g', 'lovely-mermaid' }):wait()
        if install.code == 0 then
          vim.notify 'lovely-mermaid installed globally'
        else
          vim.notify(
            'Failed to install lovely-mermaid: ' .. vim.trim(install.stderr or ''),
            vim.log.levels.ERROR
          )
        end
      end
      require('render-markdown-mermaid').setup(opts)
    end,
    opts = {
      -- Keep the render-markdown.nvim setup above; don't let this plugin override it.
      auto_setup_render_markdown = false,
      placement = 'below',
      replace = true,
      -- The plugin only knows selkie/bm/termaid/mermaid-ascii/merman-cli, and picks the
      -- argv from the executable's name. 'selkie' as an extra argument makes it use the
      -- selkie argv (`-i - -e ascii -o -`), which `sh -c` ignores as positional
      -- parameters, so the lovely-render.mjs wrapper (global lovely-mermaid npm
      -- package, auto-installed by the config hook above) reads the diagram on stdin.
      -- 110 is the maximum diagram width; wider ones fall back to framed source.
      cmd = {
        'sh',
        '-c',
        ('exec node %s 110'):format(
          vim.fn.shellescape(vim.fn.stdpath 'config' .. '/mermaid/lovely-render.mjs')
        ),
        'selkie',
      },
    },
  },
  {
    'LintaoAmons/scratch.nvim',
    event = 'VeryLazy',

    keys = {
      {
        '<leader>sT',
        '<cmd>ScratchOpen<cr>',
        { silent = true, desc = 'Open scratch file' },
      },
    },
    config = function()
      require('scratch').setup {
        scratch_file_dir = vim.fn.stdpath 'cache' .. '/scratch',
        file_picker = 'snacks',
        filetypes = { 'md', 'py' },
      }
    end,
  },
  {
    'techwizrd/render-latex.nvim',
    ft = 'markdown',
    opts = {
      render = {
        text_scale = 0.7,
      },
    },
  },
}
