rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+b>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")

rex.bind("ctrl+b>ctrl+n", "client.tab.next")
rex.bind("ctrl+b>ctrl+p", "client.tab.previous")
rex.bind("ctrl+b>n", "client.tab.next")
rex.bind("ctrl+b>p", "client.tab.previous")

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

rex.action({
	name = "close_pane_or_tab",
	title = "Close Pane (Tab if Last)",
	run = function(ctx)
		local view = rex.session.view({})
		local count = 0
		for _, w in ipairs(view.windows or {}) do
			local found, n = false, 0
			for _, l in ipairs(w.layers or {}) do
				for _, b in ipairs(l.blocks or {}) do
					n = n + 1
					if b.block_id == ctx.block_id then
						found = true
					end
				end
			end
			if found then
				count = n
				break
			end
		end
		if count <= 1 then
			rex.client.queue("client.tab.close", {})
		else
			rex.client.queue("pane.close", {})
		end
	end,
})

rex.bind("ctrl+b>x", "close_pane_or_tab")
rex.bind("ctrl+b>c", "client.tab.new")
rex.bind("ctrl+b>s", "session.switch")
rex.bind("repeat/x", "close_pane_or_tab")

rex.bind("ctrl+b>r", "client.config.reload")
rex.bind("repeat/r", "client.config.reload")

rex.bind("ctrl+b>shift+;", "pane.resize", { amount = 28, direction = "down" })
rex.bind("repeat/shift+;", "pane.resize", { amount = 28, direction = "down" })
