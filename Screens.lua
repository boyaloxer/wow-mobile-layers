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

app:AddScreen("main", {
	title = "Layers",
	build = function(body)
		local scroll = UI.Scroll(body)
		local wide = body:GetWidth() - 32
		local card = scroll:Add(CreateFrame("Frame", nil, scroll.body), 10)
		card:SetSize(wide, 128)
		UI.Box(card, 20, "surface")
		local top = UI.Text(card, "Your layer", { size = 13, weight = "medium", color = "sub" })
		top:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
		local big = UI.Text(card, "", { size = 34, weight = "bold", width = wide - 32 })
		big:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -38)
		local where = UI.Text(card, "", { size = 13, color = "sub", width = wide - 32 })
		where:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -92)

		-- with LayerSwap on there is nothing to press here: this stands in the button's place
		local notice = scroll:Add(CreateFrame("Frame", nil, scroll.body), 16)
		notice:SetSize(wide, 146)
		UI.Box(notice, 20, "surface")
		local title = UI.Text(notice, "Use LayerSwap", { size = 20, weight = "bold", width = wide - 32 })
		title:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -16)
		local why = UI.Text(notice, L.USE_THAT, { size = 14, width = wide - 32, lines = 5 })
		why:SetPoint("TOPLEFT", notice, "TOPLEFT", 16, -46)
		notice:SetHeight(46 + why:GetStringHeight() + 18)

		local button = scroll:Add(UI.Button(scroll.body, { text = "Layer", onClick = function()
			if L.ask then L.CancelAsk() else L.Ask() end
		end }), 16)
		local status = scroll:Paragraph(" ")

		local group = scroll:Add(UI.Group(scroll.body), 20)
		local left = group:Row({ title = "Layers left this hour", value = "10" })
		local leave = group:Row({ title = "Leave the group afterwards", toggle = { get = function() return app.charDB.leave end, set = function(on) app.charDB.leave = on end } })
		local host = group:Row({ title = "Help others layer", sub = " ", toggle = { get = function() return app.charDB.host end, set = function(on) L.SetHost(on) end } })
		group:Row({ title = "Log", chevron = true, onClick = function() app:Open("log") end })
		scroll:Paragraph("Works with players who use LayerSwap. Not made by its author.")

		function L.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local zone, name = L.Zone()
			big:SetText(L.layer and L.Server(L.layer) or "Not known yet")
			where:SetText(L.layer and (name or "") or zone and "Look at any creature to find out." or "There are no layers here.")
			button:SetText(L.ask and (L.ask.stage == "joined" and "Moving" or "Cancel") or "Layer")
			local off = L.standDown
			notice:SetShown(off) button:SetShown(not off) status:SetShown(not off)
			left:SetShown(not off) leave:SetShown(not off) host:SetShown(not off)
			group:Layout()
			status:SetText((doing()))
			UI.Paint(status, "SetTextColor", not L.ask and L.noteGood and L.note and "good" or "sub")
			left:Set({ value = tostring(L.SwapsLeft()) })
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
		local text = scroll:Add(UI.Text(scroll.body, " ", { size = 12, width = body:GetWidth() - 40, lines = 400 }), 12, 20)
		function L.RedrawLog(opening)
			if not opening and not body:IsVisible() then return end
			local log, o = app.db.log, {}
			for i = #log, math.max(1, #log - 59), -1 do o[#o + 1] = log[i] end
			text:SetText(table.concat(o, "\n"))
			scroll:Layout()
		end
	end,
	onShow = function() L.RedrawLog(true) end,
})
