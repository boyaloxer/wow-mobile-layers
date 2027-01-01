-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: when you were last moved, the button, what is going on, and the switches. And the page for defense.
local _, L = ...
local app, UI = L.app, WoWMobile.UI

local function doing()
	local a = L.ask
	if L.note and GetTime() - L.noteAt > 60 then L.note = nil end -- old news
	if not a then return L.note or L.WhyNot() or "Players in this zone are asked for an invite. Accept it, and you move to their layer.", false end
	if a.stage == "who" then return "Looking for players in " .. a.name .. "." end
	if a.stage == "asking" then return ("Asked %d of %d players."):format(a.sent, a.all) end
	if a.stage == "waiting" then return ("Asked %d players. Waiting for an invite."):format(a.sent) end
	if a.stage == "invited" then return a.host .. " invites you. Press Accept in the game's window." end
	return "You're in the group. The game moves you in a moment."
end

local function ago(t)
	local m = math.floor((time() - t) / 60)
	return m < 1 and "now" or m < 60 and m .. " min ago" or m < 1440 and math.floor(m / 60) .. " h ago" or date("%b %d", t):gsub(" 0", " ")
end
local STEP = { who = 1, asking = 1, waiting = 2, invited = 3, joined = 4 }
local RECENT = 4

app:AddScreen("main", {
	corner = { glyph = "list", open = "log" },
	title = "Layers",
	build = function(body)
		local scroll = UI.Scroll(body)
		local wide = body:GetWidth() - 32
		-- with LayerSwap on there is nothing to press here: that comes before anything else
		local notice = scroll:Add(UI.Warning(scroll.body, wide, { title = "Layers is paused", text = L.USE_THAT .. " Defense still works.", button = "Turn LayerSwap off and reload", onClick = L.TurnOff }), 10)
		local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 14)
		card:SetSize(wide, 172)
		UI.Box(card, 20, "surface")
		UI.Tile(card, 60, app):SetPoint("TOPLEFT", card, "TOPLEFT", 16, -18)
		local top = UI.Text(card, "Last layer change", { size = 13, weight = "medium", color = "sub" })
		top:SetPoint("LEFT", card, "TOPLEFT", 92, -25)
		local big = UI.Text(card, "", { size = 28, weight = "bold", width = wide - 108 })
		big:SetPoint("LEFT", card, "TOPLEFT", 92, -48)
		local where = UI.Text(card, "", { size = 13, color = "sub", width = wide - 108 })
		where:SetPoint("LEFT", card, "TOPLEFT", 92, -73)
		local left = UI.Text(card, "Moves left this hour", { size = 13, color = "sub" })
		left:SetPoint("LEFT", card, "TOPLEFT", 16, -120)
		local count = UI.Text(card, "", { size = 15, weight = "bold", justify = "RIGHT" })
		count:SetPoint("RIGHT", card, "TOPRIGHT", -16, -120)
		local meter = UI.Meter(card, wide - 32, 10)
		meter:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -138)

		-- how far the request is, instead of the plain words
		local way = scroll:Add(CreateFrame("Frame", nil, scroll.body), 12)
		way:SetSize(wide, 106)
		UI.Box(way, 20, "surface")
		local steps = UI.Steps(way, wide - 16, { "Asking", "Waiting", "Invited", "Moving" })
		steps:SetPoint("TOP", way, "TOP", 0, -18)
		local words = UI.Text(way, "", { size = 14, width = wide - 32, lines = 3 })
		words:SetPoint("TOPLEFT", way, "TOPLEFT", 16, -68)

		local button = scroll:Add(UI.Button(scroll.body, { text = "Layer", onClick = function()
			if not L.ask then L.Ask() end
		end }), 16)
		local stop = scroll:Add(UI.Button(scroll.body, { text = "Cancel", style = "soft", onClick = function() if L.ask then L.CancelAsk() end end }), 12)
		local status = scroll:Paragraph(" ")

		local group = scroll:Add(UI.Group(scroll.body), 20)
		local leave = group:Row({ glyph = "person", title = "Leave the group after", toggle = { get = function() return app.charDB.leave end, set = function(on) app.charDB.leave = on end } })
		local host = group:Row({ glyph = "share", title = "Help others layer", sub = " ", toggle = { get = function() return app.charDB.host end, set = function(on) L.SetHost(on) end } })
		local head = scroll:Heading("Recent changes")
		local past, rows = scroll:Add(UI.Group(scroll.body), 8), {}
		for i = 1, RECENT do rows[i] = past:Row({ glyph = app, title = " ", sub = " ", value = " " }) end

		function L.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local zone, name = L.Zone()
			local list, soon = app.charDB.past, L.Refresh()
			if soon then
				top:SetText("The game moves you")
				big:SetText(soon < 60 and "in a moment" or ("in %d min"):format(math.ceil(soon / 60)))
				where:SetText("Or press the arrow by your chat.")
			else
				top:SetText("Last layer change")
				big:SetText(list[1] and (ago(list[1].t):gsub("^now$", "Just now")) or "None yet")
				where:SetText(not zone and "There are no layers here." or list[1] and list[1].name or name or "")
			end
			stop:SetText(L.ask and L.ask.stage == "joined" and "Moving" or "Cancel")
			local off = L.standDown
			notice:SetShown(off) button:SetShown(not off and not L.ask) stop:SetShown(not off and L.ask ~= nil) status:SetShown(not off and not L.ask) way:SetShown(not off and L.ask ~= nil)
			for _, w in ipairs({ left, count, meter }) do w:SetShown(not off) end
			card:SetHeight(off and 96 or 164)
			leave:SetShown(not off) host:SetShown(not off)
			group:SetShown(not off)
			group:Layout()
			local text = doing()
			status:SetText(text)
			if L.ask then
				steps:Set(STEP[L.ask.stage])
				words:SetText(text)
				way:SetHeight(68 + words:GetStringHeight() + 17)
			end
			UI.Paint(status, "SetTextColor", not L.ask and L.noteGood and L.note and "good" or "sub")
			count:SetText(L.SwapsLeft() == 0 and ("next in %d min"):format(L.MinutesToNext()) or tostring(L.SwapsLeft()))
			meter:Set(L.SwapsLeft())
			for i, row in ipairs(rows) do
				local p = list[i]
				row:SetShown(p ~= nil)
				if p then
					row:Set({ title = p.name, sub = p.group and "With a group" or "The game did it", value = ago(p.t) })
				end
			end
			head:SetShown(#list > 0) past:SetShown(#list > 0)
			past:Layout()
			host:Set({ sub = app.charDB.host and (L.HostRests() or "On. Players here can join you.") or "Off. Invites players who ask." })
			scroll:Layout()
		end
	end,
	onShow = function() L.Redraw(true) end,
})

---------------------------------------------------------------- defense
local D = L.D
app:SetTabs({ { screen = "main", label = "Layers", glyph = "layers" }, { screen = "defense", label = "Defense", glyph = "shield" } })
local function news()
	local c, f, n = D.calling, D.fight, D.Foes()
	if c then
		local wait = D.Waiting()
		return ("%d %s seen"):format(n, n == 1 and "enemy" or "enemies"), ("%d defending%s in %s"):format(math.max(1, L.Try(GetNumGroupMembers) or 1), wait > 0 and (", %d more coming"):format(wait) or "", D.ZoneName(c.map)), "target"
	end
	if f then
		if f.move then return "Change layer", "Press the arrow by your chat window. Not while you fight.", "layers" end
		local far, way = D.Way(f.map, f.x, f.y)
		return far and (far < 40 and "You're there" or ("%.0f yards %s"):format(far, way)) or D.ZoneName(f.map), "The fight is marked on your map.", "flag"
	end
	if D.ask then return "Accept the invite", "Somebody in " .. D.ZoneName(D.ask.call.map) .. " needs defense.", "person" end
	if app.charDB.assist then return D.Busy() and "On hold" or "Listening", D.Busy() or app.charDB.anywhere and "For calls from everywhere." or "For calls from your zone.", "bell" end
	return "All quiet", n > 0 and ("Your game has seen %d %s."):format(n, n == 1 and "enemy" or "enemies") or "No enemies seen.", "shield"
end
app:AddScreen("defense", {
	title = "Defense",
	build = function(body)
		local scroll = UI.Scroll(body)
		local wide = body:GetWidth() - 32
		local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 14)
		card:SetSize(wide, 92)
		UI.Box(card, 20, "surface")
		local tile = UI.Tile(card, 60, "shield")
		tile:SetPoint("LEFT", card, "LEFT", 16, 0)
		local big = UI.Text(card, " ", { size = 22, weight = "bold", width = wide - 108 })
		big:SetPoint("LEFT", card, "LEFT", 92, 12)
		local small = UI.Text(card, " ", { size = 13, color = "sub", width = wide - 108, lines = 2 })
		small:SetPoint("TOPLEFT", card, "LEFT", 92, -6)
		local raid = scroll:Add(UI.Button(scroll.body, { text = "Make it a raid", onClick = function() D.MakeRaid() end }), 14)
		local call = scroll:Add(UI.Button(scroll.body, { text = "Request defense", onClick = function() if D.calling then D.EndCall() else D.Call() end end }), 14)
		local words = scroll:Paragraph(" ")
		local group = scroll:Add(UI.Group(scroll.body), 18)
		local assist = group:Row({ glyph = "shield", title = "Assist defense", sub = " ", toggle = { get = function() return app.charDB.assist end, set = function(on) if on then D.EndCall() D.StartHelp() else D.StopHelp() end end } })
		local anywhere = group:Row({ glyph = "flag", title = "From every zone", sub = "And not only the one you're in", toggle = { get = function() return app.charDB.anywhere end, set = function(on) app.charDB.anywhere = on or nil L.Changed() end } })
		group:Layout()
		local hint = scroll:Paragraph("When somebody calls, you ask for an invite by yourself. Accept it, and the fight is marked on your map.")
		scroll:Heading("Only in this test")
		local test = scroll:Add(UI.Group(scroll.body), 8)
		test:Row({ glyph = "eye", title = "Show me how it looks", sub = "A fight on your map, for 20 seconds", chevron = true, onClick = function() D.Demo() end })
		test:Row({ glyph = "person", title = "Call without an enemy", sub = "To try it with a friend", chevron = true, onClick = function() D.Call(true) end })
		test:Layout()
		function L.RedrawDefense(opening)
			if not opening and not body:IsVisible() then return end
			local a, b, glyph = news()
			big:SetText(a) small:SetText(b) tile:SetGlyph(glyph)
			raid:SetShown(D.NeedsRaid() and true or false)
			call:SetText(D.calling and "Stop calling" or "Request defense")
			words:SetText(D.calling and "Who comes gets an invite by itself, and lands on your layer." or "Under attack? Helpers in your zone hear where you are, and get an invite to your layer.")
			assist.toggle:Refresh()
			assist:Set({ sub = app.charDB.assist and "On. Not in a group or a fight" or "Off" })
			scroll:Layout()
		end
	end,
	onShow = function() L.RedrawDefense(true) end,
})

app:AddScreen("log", {
	title = "Log",
	build = function(body)
		local scroll = UI.Scroll(body)
		scroll:Paragraph("What Layers did, newest first. It's kept on this computer, and saved when you type /reload or log out.")
		local lines = scroll:Add(UI.Lines(scroll.body, UI.Wide(scroll.body), 60), 12)
		function L.RedrawLog(opening)
			if not opening and not body:IsVisible() then return end
			local log, o = app.db.log, {}
			for i = #log, math.max(1, #log - 59), -1 do o[#o + 1] = { log[i]:match("^%d+%-%d+ (%d+:%d+):%d+ (.*)$") } if not o[#o][2] then o[#o] = { "", log[i] } end end
			lines:Fill(o)
			scroll:Layout()
		end
	end,
	onShow = function() L.RedrawLog(true) end,
})
