-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")
vim.api.nvim_create_autocmd("BufWinEnter", {
  callback = function(args)
    local buf = args.buf

    if vim.bo[buf].buftype ~= "" then
      return
    end

    local file = vim.api.nvim_buf_get_name(buf)
    if file == "" then
      return
    end

    file = vim.fn.fnamemodify(file, ":p")

    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
        local other_buf = vim.api.nvim_win_get_buf(win)

        if other_buf ~= buf then
          local other_file = vim.api.nvim_buf_get_name(other_buf)

          if other_file ~= "" and vim.fn.fnamemodify(other_file, ":p") == file then
            vim.api.nvim_set_current_tabpage(tab)
            vim.api.nvim_set_current_win(win)
            return
          end
        end
      end
    end
  end,
})
