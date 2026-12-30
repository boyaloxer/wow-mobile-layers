-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What you see: your layer, the button, what is going on, and the switches.
local _, L = ...
local app, UI = L.app, WoWMobile.UI

local function doing()
	local a = L.ask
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

		local button = scroll:Add(UI.Button(scroll.body, { text = "Swap layer", onClick = function()
			if L.ask then L.CancelAsk() else L.Ask() end
		end }), 16)
		local status = scroll:Paragraph(" ")

		local group = scroll:Add(UI.Group(scroll.body), 20)
		local left = group:Row({ title = "Swaps left this hour", value = "10" })
		group:Row({ title = "Leave the group after a swap", toggle = { get = function() return app.charDB.leave end, set = function(on) app.charDB.leave = on end } })
		local host = group:Row({ title = "Help others swap", sub = " ", toggle = { get = function() return app.charDB.host end, set = function(on) L.SetHost(on) end } })
		scroll:Paragraph("Works with players who use LayerSwap. Not made by its author.")

		function L.Redraw(opening) -- opening: the page isn't on the screen yet
			if not opening and not body:IsVisible() then return end
			local zone, name = L.Zone()
			big:SetText(L.layer and L.Server(L.layer) or "Not known yet")
			where:SetText(L.layer and (name or "") or zone and "Look at any creature to find out." or "There are no layers here.")
			button:SetText(L.ask and (L.ask.stage == "joined" and "Moving" or "Cancel") or "Swap layer")
			status:SetText((doing()))
			UI.Paint(status, "SetTextColor", not L.ask and L.noteGood and L.note and "good" or "sub")
			left:Set({ value = tostring(L.SwapsLeft()) })
			host:Set({ sub = L.standDown and "LayerSwap does this now." or app.charDB.host and (L.HostRests() or "On. Players here can join you.") or "Off. Invites players who ask." })
			scroll:Layout()
		end
	end,
	onShow = function() L.LookAround() L.Redraw(true) end,
})
