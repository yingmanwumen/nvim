-- Neovide does not implement Nvim's `ui-event-connect`, so builtin `:connect` detaches and freezes the UI.
-- Wrap `:connect` in Neovide to host the SSH tunnel in a detached headless Nvim and open `neovide --server`.

local function list_ssh_hosts()
  local hosts = {}
  local seen = {}
  local cfg = vim.fn.expand("~/.ssh/config")
  if vim.fn.filereadable(cfg) ~= 1 then
    return hosts
  end
  for _, line in ipairs(vim.fn.readfile(cfg)) do
    local rest = line:match("^%s*[Hh]ost%s+(.+)$")
    if rest then
      for host in rest:gmatch("%S+") do
        if not host:find("[*?!]") and not seen[host] then
          seen[host] = true
          table.insert(hosts, host)
        end
      end
    end
  end
  return hosts
end

local function launch_neovide_server(addr)
  vim.fn.jobstart({ "neovide", "--server", addr }, { detach = true })
end

local function connect_ssh(target)
  local uri = target:match("^ssh://") and target or ("ssh://" .. target)
  local out_file = vim.fn.tempname()
  local lua_cmd = string.format(
    [[lua local s = require("vim.net._ssh").connect(%q); vim.fn.writefile({ s or "ERR" }, %q); if not s then vim.cmd.qall() end]],
    uri,
    out_file
  )

  vim.notify("Connecting to " .. uri .. "...", vim.log.levels.INFO)
  vim.fn.jobstart({ vim.v.progpath, "--headless", "-c", lua_cmd }, { detach = true })

  local timer = vim.uv.new_timer()
  local elapsed = 0
  local poll_ms = 150
  local timeout_ms = 60000

  timer:start(
    poll_ms,
    poll_ms,
    vim.schedule_wrap(function()
      elapsed = elapsed + poll_ms
      if vim.fn.filereadable(out_file) == 1 then
        local lines = vim.fn.readfile(out_file)
        vim.uv.fs_unlink(out_file)
        timer:stop()
        timer:close()
        local sock = lines[1]
        if sock and sock ~= "" and sock ~= "ERR" then
          launch_neovide_server(sock)
        else
          vim.notify("Failed to connect to " .. uri, vim.log.levels.ERROR)
        end
        return
      end
      if elapsed >= timeout_ms then
        timer:stop()
        timer:close()
        pcall(vim.uv.fs_unlink, out_file)
        vim.notify("Timed out connecting to " .. uri, vim.log.levels.ERROR)
      end
    end)
  )
end

local function connect_target(target)
  if not target or target == "" then
    return
  end
  if vim.uv.fs_stat(target) then
    launch_neovide_server(target)
    return
  end
  connect_ssh(target)
end

vim.api.nvim_create_user_command("Connect", function(opts)
  local target = vim.trim(opts.args or "")
  if target ~= "" then
    connect_target(target)
    return
  end

  local items = {}
  for _, srv in ipairs(vim.fn.serverlist()) do
    if srv:match("nvim%-ssh%.") then
      table.insert(items, { label = "server: " .. srv, value = srv })
    end
  end
  for _, host in ipairs(list_ssh_hosts()) do
    table.insert(items, { label = "ssh://" .. host, value = "ssh://" .. host })
  end

  if #items == 0 then
    vim.notify("No SSH hosts or remote servers found", vim.log.levels.WARN)
    return
  end

  vim.ui.select(items, {
    prompt = "Connect to:",
    format_item = function(item)
      return item.label
    end,
  }, function(choice)
    if choice then
      connect_target(choice.value)
    end
  end)
end, { nargs = "?", desc = "Connect Neovide to remote Nvim over SSH" })

vim.cmd([[cnoreabbrev <expr> connect getcmdtype() == ':' && getcmdline() ==# 'connect' ? 'Connect' : 'connect']])
