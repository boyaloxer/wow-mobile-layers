-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Since November 2026 the game scrambles the numbers that told layers apart, so nobody can say which one you are on. It does say when it moves
-- you, and how long until it will: that is all we show.
local _, L = ...

-- the moves of the last day, the newest first: { t, name = the zone's, group = whether it was a group's doing }
function L.Remember(group)
	local list, _, name = L.app.charDB.past, L.Zone()
	for i = #list, 1, -1 do if time() - list[i].t > 86400 then table.remove(list, i) end end
	table.insert(list, 1, { name = name or "", t = time(), group = group or nil })
	while #list > 12 do table.remove(list) end
end
-- seconds until the game moves you by itself, or nil
function L.Refresh()
	local s = L.Try(rawget(_G, "GetEvictionTimeRemaining"))
	return type(s) == "number" and s > 0 and s or nil
end
function L.StartSense(app)
	local c = app.charDB
	if c.past[1] and c.past[1].layer then c.past = {} end -- the numbers of older versions mean nothing
	app:RegisterEvent("PLAYER_ENTERING_WORLD", function() L.OnTravel() L.Changed() end)
	app:RegisterEvent("ZONE_CHANGED_NEW_AREA", function() L.OnTravel() L.Changed() end)
	app:RegisterEvent("SHARD_TRANSFER", function() L.Remember(L.Group()) L.OnMoved() L.D.OnMoved() L.Changed() end)
	app:RegisterEvent("SHARD_TRANSFER_IMMINENT", L.Changed)
	app:RegisterEvent("SHARD_TRANSFER_CANCELLED", L.Changed)
end
