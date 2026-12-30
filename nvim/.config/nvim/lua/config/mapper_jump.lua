-- MyBatis Mapper 接口 <-> XML 语句 双向跳转（<leader>mm）
--
-- 正向：在 Java 接口的方法行上按 <leader>mm，找到同名 namespace 的 mapper XML，
--       跳到 id="方法名" 的 <select|insert|update|delete> 那一行。
-- 反向：在 XML 的语句里按 <leader>mm，按当前语句 id 找到接口方法并跳回去。
-- 两个方向都用 :edit，跳转进入 jumplist，也可以用 <C-o> 回退。

local M = {}

local function notify(msg, level)
  vim.notify("mapper-jump: " .. msg, level or vim.log.levels.WARN)
end

-- 从当前文件向上找 pom.xml 当工程根；找不到就用 cwd
local function project_root()
  local file = vim.api.nvim_buf_get_name(0)
  local pom = vim.fs.find("pom.xml", { upward = true, path = vim.fs.dirname(file), type = "file" })[1]
  return pom and vim.fs.dirname(pom) or vim.fn.getcwd()
end

local function read_lines(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  return ok and lines or {}
end

local function open_at(path, lnum)
  vim.cmd.edit(vim.fn.fnameescape(path))
  if lnum and lnum > 0 then
    vim.api.nvim_win_set_cursor(0, { lnum, 0 })
    vim.cmd("normal! zz")
  end
end

-- 方法名：从光标行向上找最近的签名行（兼容参数换行写的声明），跳过注解里的 "("
local function java_method_name()
  local keywords = { ["if"] = true, ["for"] = true, ["while"] = true, switch = true, ["return"] = true }
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local lines = vim.api.nvim_buf_get_lines(0, math.max(1, row - 12) - 1, row, false)
  for i = #lines, 1, -1 do
    local name = lines[i]:match("([%w_]+)%s*%(")
    if name and not keywords[name] and not lines[i]:find("@" .. name .. "%s*%(") then
      return name
    end
  end
  local word = vim.fn.expand("<cword>")
  return word ~= "" and word or nil
end

-- 接口的 namespace = package + 类名
local function java_namespace()
  local package
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, 60, false)) do
    package = line:match("^%s*package%s+([%w_%.]+)%s*;")
    if package then
      break
    end
  end
  local class = vim.fn.expand("%:t:r")
  return package and (package .. "." .. class) or class
end

-- 在 mapper XML 里按 namespace 找文件、再按 id 找语句；找不到语句时返回文件但不带行号
local function find_statement(fqcn, method, root)
  local namespace = 'namespace="' .. fqcn .. '"'
  local statement = 'id="' .. method .. '"'
  for _, file in ipairs(vim.fn.globpath(root .. "/src/main/resources", "mapper/**/*.xml", false, true)) do
    local lines = read_lines(file)
    local matched = false
    for _, line in ipairs(lines) do
      if line:find(namespace, 1, true) then
        matched = true
        break
      end
    end
    if matched then
      for i, line in ipairs(lines) do
        if line:find(statement, 1, true) then
          return file, i
        end
      end
      return file
    end
  end
end

-- 当前 XML 的 namespace
local function xml_namespace()
  for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, 60, false)) do
    local ns = line:match('namespace="([^"]+)"')
    if ns then
      return ns
    end
  end
end

-- 光标所在语句的 id：向上找最近的语句起始标签，id 允许写在下一行
local function xml_statement_id()
  local statements = { select = true, insert = true, update = true, delete = true }
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  for i = row, math.max(1, row - 300), -1 do
    local tag = lines[i]:match("^%s*<([%a]+)")
    if statements[tag] then
      for j = i, math.min(#lines, i + 8) do
        local id = lines[j]:match('id="([^"]+)"')
        if id then
          return id
        end
        if lines[j]:find(">", 1, true) then
          return nil
        end
      end
      return nil
    end
  end
end

local function java_to_xml(root)
  local method = java_method_name()
  if not method then
    return notify("当前行没有方法名")
  end
  local fqcn = java_namespace()
  local file, lnum = find_statement(fqcn, method, root)
  if not file then
    return notify(("找不到 mapper XML（namespace=%s）"):format(fqcn), vim.log.levels.INFO)
  end
  if not lnum then
    return notify(('XML 里没有 id="%s" 的语句：%s'):format(method, vim.fn.fnamemodify(file, ":t")))
  end
  open_at(file, lnum)
end

local function xml_to_java(root)
  local namespace = xml_namespace()
  if not namespace then
    return notify("当前 XML 没有 namespace 属性", vim.log.levels.INFO)
  end
  local id = xml_statement_id()
  if not id then
    return notify("光标不在 <select|insert|update|delete> 语句内", vim.log.levels.INFO)
  end
  local java = root .. "/src/main/java/" .. namespace:gsub("%.", "/") .. ".java"
  if vim.fn.filereadable(java) == 0 then
    return notify("找不到接口文件：" .. java)
  end
  for i, line in ipairs(read_lines(java)) do
    if line:find("%f[%w_]" .. vim.pesc(id) .. "%s*%(") then
      return open_at(java, i)
    end
  end
  return notify(("接口 %s 里没有方法 %s"):format(vim.fn.fnamemodify(java, ":t"), id))
end

function M.jump()
  local root = project_root()
  local name = vim.api.nvim_buf_get_name(0)
  if name:match("%.java$") then
    return java_to_xml(root)
  end
  if name:match("%.xml$") then
    return xml_to_java(root)
  end
  notify("只支持 .java / .xml 文件", vim.log.levels.INFO)
end

return M
