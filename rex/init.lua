rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+b>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

rex.bind("ctrl+b>ctrl+n", "client.tab.next")
rex.bind("ctrl+b>ctrl+p", "client.tab.previous")

rex.bind("ctrl+b>shift+'", "pane.split", { direction = "down" })
rex.bind("ctrl+b>shift+5", "pane.split", { direction = "right" })

rex.bind("ctrl+b>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+b>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+b>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+b>l", "pane.focus", { direction = "right" })

rex.bind("ctrl+b>ctrl+k", "pane.focus", { direction = "up" })
rex.bind("repeat/ctrl+k", "pane.focus", { direction = "up" })
rex.bind("ctrl+b>ctrl+j", "pane.focus", { direction = "down" })
rex.bind("repeat/ctrl+j", "pane.focus", { direction = "down" })
rex.bind("ctrl+b>ctrl+h", "pane.focus", { direction = "left" })
rex.bind("repeat/ctrl+h", "pane.focus", { direction = "left" })
rex.bind("ctrl+b>ctrl+l", "pane.focus", { direction = "right" })
rex.bind("repeat/ctrl+l", "pane.focus", { direction = "right" })

rex.bind("ctrl+b>shift+k", "pane.resize", { amount = 15, direction = "up" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 15, direction = "up" })
rex.bind("ctrl+b>shift+j", "pane.resize", { amount = 15, direction = "down" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 15, direction = "down" })
rex.bind("ctrl+b>shift+h", "pane.resize", { amount = 15, direction = "left" })
rex.bind("repeat/shift+h", "pane.resize", { amount = 15, direction = "left" })
rex.bind("ctrl+b>shift+l", "pane.resize", { amount = 15, direction = "right" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 15, direction = "right" })

rex.bind("ctrl+b>x", "pane.close")
rex.bind("repeat/x", "pane.close")

rex.bind("ctrl+b>r", "client.config.reload")
rex.bind("repeat/r", "client.config.reload")

rex.bind("ctrl+b>shift+;", "pane.resize", { amount = 28, direction = "down" })
rex.bind("repeat/shift+;", "pane.resize", { amount = 28, direction = "down" })
