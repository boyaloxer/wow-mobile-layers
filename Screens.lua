-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: your layer, the button, what is going on, and the switches.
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

-- Each layer has a color of its own, always the same one: numbers are hard to tell apart, colors aren't
function L.Color(layer)
	local n = tonumber(L.Server(layer) or "")
	if not n then return "faint" end
	local light = UI.Color("bg") > .5
	local h, top, low = n * .381966 % 1 * 6, light and .55 or 1, light and .1 or .42
	local up = low + (top - low) * (h % 2 < 1 and h % 1 or 1 - h % 1)
	local k = math.floor(h)
	return ({ [0] = { top, up, low }, { up, top, low }, { low, top, up }, { low, up, top }, { up, low, top }, { top, low, up } })[k]
end
local function ago(t)
	local m = math.floor((time() - t) / 60)
	return m < 1 and "now" or m < 60 and m .. " min ago" or m < 1440 and math.floor(m / 60) .. " h ago" or date("%b %d", t):gsub(" 0", " ")
end
local STEP = { who = 1, asking = 1, waiting = 2, invited = 3, joined = 4 }
local RECENT = 4

app:AddScreen("main", {
	title = "Layers",
	build = function(body)
		local scroll = UI.Scroll(body)
		local wide = body:GetWidth() - 32
		local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		card:SetSize(wide, 172)
		UI.Box(card, 20, "surface")
		local tile = UI.Tile(card, 60, "layers")
		tile:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -18)
		local top = UI.Text(card, "Your layer", { size = 13, weight = "medium", color = "sub" })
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

		-- with LayerSwap on there is nothing to press here: this stands in the button's place
		local notice = scroll:Add(CreateFrame("Frame", nil, scroll.body), 16)
		notice:SetSize(wide, 146)
		UI.Box(notice, 20, "surface")
		local title = UI.Text(notice, "Use LayerSwap", { size = 20, weight = "bold", width = wide - 32 })
		title:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -16)
		local why = UI.Text(notice, L.USE_THAT, { size = 14, width = wide - 32, lines = 5 })
		why:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -46)
		notice:SetHeight(46 + why:GetStringHeight() + 18)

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
		local leave = group:Row({ glyph = "person", title = "Leave the group afterwards", toggle = { get = function() return app.charDB.leave end, set = function(on) app.charDB.leave = on end } })
		local host = group:Row({ glyph = "share", title = "Help others layer", sub = " ", toggle = { get = function() return app.charDB.host end, set = function(on) L.SetHost(on) end } })
		group:Row({ glyph = "list", title = "Log", chevron = true, onClick = function() app:Open("log") end })
		local head = scroll:Heading("Recent layers")
		local past, rows = scroll:Add(UI.Group(scroll.body), 8), {}
		for i = 1, RECENT do rows[i] = past:Row({ glyph = "layers", title = " ", sub = " ", value = " " }) end
		scroll:Note("Works with players who use LayerSwap.\nNot made by its author.")

		function L.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local zone, name = L.Zone()
			big:SetText(L.layer and L.Server(L.layer) or "Not known yet")
			UI.Paint(tile.glyph, "SetVertexColor", L.Color(L.layer))
			where:SetText(L.layer and (name or "") or zone and "Look at any creature to find out." or "There are no layers here.")
			stop:SetText(L.ask and L.ask.stage == "joined" and "Moving" or "Cancel")
			local off = L.standDown
			notice:SetShown(off) button:SetShown(not off and not L.ask) stop:SetShown(not off and L.ask ~= nil) status:SetShown(not off and not L.ask) way:SetShown(not off and L.ask ~= nil)
			for _, w in ipairs({ left, count, meter }) do w:SetShown(not off) end
			card:SetHeight(off and 96 or 164)
			leave:SetShown(not off) host:SetShown(not off)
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
			local list = L.Before()
			for i, row in ipairs(rows) do
				local p = list[i]
				row:SetShown(p ~= nil)
				if p then
					row:Set({ title = L.Server(p.layer), sub = p.name, value = ago(p.t) })
					UI.Paint(row.tile.glyph, "SetVertexColor", L.Color(p.layer))
				end
			end
			head:SetShown(#list > 0) past:SetShown(#list > 0)
			past:Layout()
			host:Set({ sub = app.charDB.host and (L.HostRests() or "On. Players here can join you.") or "Off. Invites players who ask." })
			scroll:Layout()
		end
	end,
	onShow = function() L.LookAround() L.Redraw(true) end,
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
