return {
  "mfussenegger/nvim-jdtls",
  init = function()
    -- jdtls 在 Maven 导入完成前就发出 ServiceReady，nvim-jdtls 此时查
    -- org.eclipse.jdt.ls.core.sourcePaths 必然拿到 code 969
    -- （"<项目名> does not exist"），只是拿不到路径、不影响 Java 功能，屏蔽这条噪音通知。
    local notify = vim.notify
    vim.notify = function(msg, level, opts)
      if type(msg) == "string" and msg:find("Couldn't retrieve source path settings", 1, true) then
        return
      end
      return notify(msg, level, opts)
    end
  end,
  opts = function(_, opts)
    -- 使用 Java 21 运行 jdtls
    vim.list_extend(opts.cmd, {
      "--java-executable",
      "/usr/lib/jvm/java-21-openjdk/bin/java",
    })

    -- 合并 settings（避免覆盖 LazyVim 默认值）
    opts.settings = vim.tbl_deep_extend("keep", opts.settings or {}, {
      java = {
        eclipse = {
          downloadSources = true,
          classpathVariables = {
            ["M2_REPO"] = vim.fn.expand("~/.m2/repository"),
          },
        },
        maven = { downloadSources = true },
        inlayHints = { parameterNames = { enabled = "all" } },
        implementationsCodeLens = { enabled = true },
        referencesCodeLens = { enabled = true },
        format = { enabled = true },
      },
      signatureHelp = { enabled = true },
    })
  end,
}
