local function worktrees()
  local out = vim.fn.systemlist({ "git", "worktree", "list", "--porcelain" })
  if vim.v.shell_error ~= 0 then
    return {}
  end
  local items, cur = {}, nil
  for _, line in ipairs(out) do
    local path = line:match("^worktree (.+)")
    if path then
      cur = { path = path, name = vim.fs.basename(path), branch = "(detached)" }
      items[#items + 1] = cur
    elseif cur and line:match("^branch ") then
      cur.branch = line:gsub("^branch refs/heads/", "")
    elseif cur and line:match("^prunable") then
      cur.prunable = true
    end
  end
  return vim.tbl_filter(function(i) return not i.prunable end, items)
end

local function switch(path)
  local old = vim.fn.getcwd()
  if path == old then
    return
  end
  for _, b in ipairs(vim.fn.getbufinfo({ bufmodified = 1 })) do
    if vim.bo[b.bufnr].buftype == "" then
      vim.notify("Unsaved changes: " .. b.name, vim.log.levels.WARN)
      return
    end
  end

  local persistence = require("persistence")
  local rel = vim.fs.relpath(old, vim.api.nvim_buf_get_name(0))

  persistence.save()
  vim.lsp.stop_client(vim.lsp.get_clients())
  vim.cmd("silent! %bwipeout")
  vim.cmd.cd(vim.fn.fnameescape(path))

  -- Restore this worktree's own session, or else open the same file there
  if vim.fn.filereadable(persistence.current()) == 1 then
    persistence.load()
  elseif rel and vim.fn.filereadable(path .. "/" .. rel) == 1 then
    vim.cmd.edit(vim.fn.fnameescape(rel))
  end
  vim.notify("Worktree: " .. vim.fs.basename(path))
end

-- Shows the worktree in the tab title
vim.o.title = true
vim.o.titlestring = "nvim: %{fnamemodify(getcwd(), ':t')}"

return {
  "folke/snacks.nvim",
  keys = {
    {
      "<leader>gw",
      function()
        vim.ui.select(worktrees(), {
          prompt = "Worktree",
          format_item = function(i)
            return (i.path == vim.fn.getcwd() and "● " or "  ") .. i.name .. "  [" .. i.branch .. "]"
          end,
        }, function(i)
          if i then switch(i.path) end
        end)
      end,
      desc = "Switch Git Worktree",
    },
  },
}
