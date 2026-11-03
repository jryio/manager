-- Migrated from tmux, Herdr and Ghostty. Herdr wins keys both bind.

-- tmux
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

rex.bind("repeat/p", "client.tab.previous")
rex.bind("repeat/n", "client.tab.next")
rex.bind("ctrl+a>shift+,", "pane.resize", { amount = 10, direction = "left" })
rex.bind("repeat/shift+,", "pane.resize", { amount = 10, direction = "left" })
rex.bind("ctrl+a>-", "pane.resize", { amount = 10, direction = "down" })
rex.bind("repeat/-", "pane.resize", { amount = 10, direction = "down" })
rex.bind("ctrl+a>shift+=", "pane.resize", { amount = 10, direction = "up" })
rex.bind("repeat/shift+=", "pane.resize", { amount = 10, direction = "up" })
rex.bind("ctrl+a>shift+.", "pane.resize", { amount = 10, direction = "right" })
rex.bind("repeat/shift+.", "pane.resize", { amount = 10, direction = "right" })

-- Herdr
rex.bind("ctrl+a>shift+c", "session.new")
rex.bind("ctrl+a>shift+n", "session.rename")
rex.bind("ctrl+a>shift+x", "session.close")
rex.bind("ctrl+a>shift+k", "session.previous")
rex.bind("ctrl+a>shift+j", "session.next")

rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>,", "client.tab.rename")
rex.bind("ctrl+a>shift+w", "client.tab.close")
rex.bind("ctrl+a>p", "client.tab.previous")
rex.bind("ctrl+a>n", "client.tab.next")
rex.bind("ctrl+a>1", "client.tab.goto", { index = 1 })
rex.bind("ctrl+a>2", "client.tab.goto", { index = 2 })
rex.bind("ctrl+a>3", "client.tab.goto", { index = 3 })
rex.bind("ctrl+a>4", "client.tab.goto", { index = 4 })
rex.bind("ctrl+a>5", "client.tab.goto", { index = 5 })
rex.bind("ctrl+a>6", "client.tab.goto", { index = 6 })
rex.bind("ctrl+a>7", "client.tab.goto", { index = 7 })
rex.bind("ctrl+a>8", "client.tab.goto", { index = 8 })
rex.bind("ctrl+a>9", "client.tab.goto", { index = 9 })

rex.bind("ctrl+a>v", "pane.split", { direction = "right" })
rex.bind("ctrl+a>s", "pane.split", { direction = "down" })
rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>f", "pane.zoom")

rex.mode("resize", { exclusive = true })
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/escape", "client.mode.exit")
rex.bind("ctrl+a>r", "client.mode.enter", { name = "resize" })
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })

rex.bind("ctrl+a>shift+r", "client.config.reload")
rex.bind("ctrl+a>b", "client.sidebar.toggle")
rex.bind("ctrl+a>shift+s", "client.settings")

-- Ghostty
rex.bind("cmd+0", "client.font.reset")
rex.bind("shift+cmd+k", "com.superlogical.terminal.clear")
