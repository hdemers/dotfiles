"""Real-WhichKey tests for the tab-aware tour menu.

Run with: uv run --with pynvim python3 .config/nvim.symlink/tests/test_tour_which_key.py
Set WHICH_KEY_ROOT if which-key.nvim is not installed in the usual lazy directory.
"""

from __future__ import annotations

import os
import tempfile
import unittest
from pathlib import Path

import pynvim

CONFIG_DIR = Path(__file__).resolve().parents[1]
WHICH_KEY_ROOT = Path(os.environ.get(
  'WHICH_KEY_ROOT',
  str(Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share'))
      / 'nvim/lazy/which-key.nvim'),
))


@unittest.skipUnless(WHICH_KEY_ROOT.is_dir(), 'which-key.nvim is not installed')
class TourWhichKeyTests(unittest.TestCase):
  def setUp(self):
    self.directory = tempfile.TemporaryDirectory(prefix='tour-which-key-')
    self.addCleanup(self.directory.cleanup)
    self.nvim = pynvim.attach('child', argv=[
      'env', f'XDG_STATE_HOME={self.directory.name}',
      'nvim', '--embed', '--headless', '--clean', '-n', '-u', 'NONE', '-i', 'NONE',
    ])
    self.addCleanup(self.close)
    self.nvim.exec_lua("""
      local config, which_key = ...
      vim.opt.rtp:prepend(which_key)
      vim.g.mapleader = ','
      local function spec(filename, name)
        for _, plugin in ipairs(dofile(config .. '/lua/custom/plugins/default/' .. filename)) do
          if plugin[1] == name then return plugin end
        end
        error('Missing plugin: ' .. name)
      end
      local editor = spec('editor.lua', 'folke/which-key.nvim')
      editor.init()
      spec('debug.lua', 'nvim-neotest/neotest').init()
      vim.keymap.set('n', '<leader>tt', function() vim.g.test_runs = true end,
        { desc = 'Neotest: run file' })
      vim.keymap.set('n', '<leader>tT', function() end, { desc = 'Neotest: run all files' })
      vim.keymap.set('n', '<leader>tO', function() end, { desc = 'Neotest: output panel' })
      vim.keymap.set('n', '<leader>bx', function() end, { desc = 'Buffer action' })
      require('which-key').add { { '<leader>tt', desc = 'Neotest: virtual run file' } }
      require('which-key').setup(vim.tbl_deep_extend('force', editor.opts, {
        triggers = {}, notify = false,
      }))
      assert(vim.wait(1000, function() return require('which-key.config').loaded end))

      -- Model ShowMe's tab-local ownership and temporary source-buffer mappings.
      local function install()
        vim.keymap.set('n', '<leader>tt', function() end,
          { buffer = true, desc = 'ShowMe: Toggle tour sidebar' })
        vim.keymap.set('n', '<leader>tcl', function() end,
          { buffer = true, desc = 'ShowMe: Copy last comment' })
      end
      _G.enter_test_tour = function()
        vim.cmd 'tab split'
        -- A real tour publishes its metadata after TabEnter has fired.
        vim.t.show_me_id = 'test-tour-' .. vim.api.nvim_get_current_tabpage()
        install()
      end
      vim.api.nvim_create_autocmd('TabLeave', { callback = function()
        if vim.t.show_me_id then
          vim.keymap.del('n', '<leader>tt', { buffer = true })
          vim.keymap.del('n', '<leader>tcl', { buffer = true })
        end
      end })
      vim.api.nvim_create_autocmd('TabEnter', { callback = function()
        if vim.t.show_me_id then install() end
      end })
    """, str(CONFIG_DIR), str(WHICH_KEY_ROOT))

  def close(self):
    try:
      self.nvim.command('qa!')
    except (EOFError, OSError):
      pass
    finally:
      self.nvim.close()

  def menu(self):
    return self.nvim.exec_lua("""
      vim.wait(10, function() return false end)
      local mode = require('which-key.buf').get { mode = 'n' }
      local node = assert(mode.tree:find(vim.g.mapleader .. 't'))
      local entries = {}
      local function collect(parent)
        for _, child in pairs(parent._children) do
          if not child:is_group() then entries[child.keys] = child.desc end
          collect(child)
        end
      end
      collect(node)
      return {
        title = type(node.desc) == 'function' and node.desc() or node.desc,
        entries = entries,
        other = mode.tree:find(vim.g.mapleader .. 'bx') ~= nil,
      }
    """)

  def assert_unit_test_menu(self):
    menu = self.menu()
    self.assertEqual('Unit test', menu['title'])
    self.assertEqual({',tt', ',tT', ',tO'}, set(menu['entries']))
    self.assertTrue(menu['other'])

  def assert_tour_menu(self):
    menu = self.menu()
    self.assertEqual('Tour', menu['title'])
    self.assertEqual({',tt': 'ShowMe: Toggle tour sidebar',
                      ',tcl': 'ShowMe: Copy last comment'}, menu['entries'])
    self.assertTrue(menu['other'])

  def test_normal_tab_preserves_the_test_menu(self):
    self.assert_unit_test_menu()

  def test_new_tour_filters_global_maps_and_virtual_metadata_without_deleting_maps(self):
    self.assert_unit_test_menu()  # Populate the cache before reusing the buffer.
    self.nvim.exec_lua('enter_test_tour()')
    self.assert_tour_menu()
    self.assertEqual('Neotest: run all files',
                     self.nvim.call('maparg', ',tT', 'n', False, True)['desc'])
    self.assertEqual('Neotest: run file', self.nvim.exec_lua("""
      for _, map in ipairs(vim.api.nvim_get_keymap('n')) do
        if map.lhs == ',tt' then return map.desc end
      end
    """))

  def test_shared_buffer_switching_restores_both_menus(self):
    buffer = self.nvim.current.buffer.number
    self.assert_unit_test_menu()
    self.nvim.exec_lua('enter_test_tour()')
    self.assertEqual(buffer, self.nvim.current.buffer.number)
    self.assert_tour_menu()
    self.nvim.command('tabprevious')
    self.assertEqual(buffer, self.nvim.current.buffer.number)
    self.assert_unit_test_menu()
    self.nvim.command('tabnext')
    self.assert_tour_menu()
    self.nvim.command('tabclose')
    self.assert_unit_test_menu()
    self.nvim.input(',tt')
    self.assertTrue(self.nvim.eval('g:test_runs'))

  def test_filter_normalizes_named_keys_and_keeps_the_group(self):
    self.assertEqual([False, False, True, True], self.nvim.exec_lua("""
      vim.g.mapleader = ' '
      vim.t.show_me_id = 'tour'
      local filter = require('which-key.config').options.filter
      return {
        filter { lhs = '<Space>tO', mode = 'n', desc = 'Neotest: output' },
        filter { lhs = '<leader>tO', mode = 'n' },
        filter { lhs = '<leader>t', mode = 'n', group = true },
        filter { lhs = '<leader>tcl', mode = 'n', desc = 'ShowMe: Copy last comment' },
      }
    """))

  def test_filter_accepts_alternative_leaders_and_does_not_affect_visual_mode(self):
    self.nvim.exec_lua("""
      vim.g.mapleader = ';'
      vim.t.show_me_id = 'tour'
    """)
    self.assertEqual([False, True, True, True], self.nvim.exec_lua("""
      local filter = require('which-key.config').options.filter
      return {
        filter { lhs = ';tO', mode = 'n', desc = 'Neotest: output' },
        filter { lhs = ';tt', mode = 'n', desc = 'ShowMe: Toggle tour sidebar' },
        filter { lhs = ';tO', mode = 'v', desc = 'Visual test action' },
        filter { lhs = ',tO', mode = 'n', desc = 'Unrelated prefix' },
      }
    """))


if __name__ == '__main__':
  unittest.main()
