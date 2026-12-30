-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Which layer you are on. The game doesn't say, but every creature carries the number of the server it lives on in its id.
local _, L = ...
local QUIET, SURE = 3, 10 -- after a move, creatures of the old layer are still around for a moment; for a while one alone isn't believed
local moved, votes, count, seen = 0, nil, 0, {}

-- a creature's id -> "server-zone", or nil for players, pets and what the game hides
local function layerOf(unit)
	if not L.Try(UnitExists, unit) or L.Try(UnitPlayerControlled, unit) then return nil end
	local guid = L.Try(UnitGUID, unit)
	if type(guid) ~= "string" then return nil end
	local kind, _, server, _, zone = strsplit("-", guid)
	if (kind == "Creature" or kind == "Vehicle") and tonumber(server) and tonumber(zone) then return server .. "-" .. zone, guid end
end

local function look(unit)
	local t = GetTime()
	if t - moved < QUIET or L.Try(IsInInstance) then return end
	local layer, guid = layerOf(unit)
	if not layer then return end
	if L.Same(layer, L.layer) then votes = nil return end
	if not L.Same(layer, votes) then votes, count, seen = layer, 0, {} end
	if seen[guid] then return end
	seen[guid], count = true, count + 1
	-- another layer than we thought takes three creatures, a first one takes one or two
	if count < (L.layer and 3 or t - moved < SURE and 2 or 1) then return end
	local was = L.layer
	L.layer, votes = layer, nil
	L.Log("layer", layer, was and "before " .. was or "")
	L.Remember()
	L.OnLayer(was)
	L.Changed()
end
-- the layers of the last day, the newest first, for the page: { layer, name = the zone's, t = when we were last seen there }
function L.Remember()
	local list, _, name = L.app.charDB.past, L.Zone()
	for i = #list, 1, -1 do if L.Same(list[i].layer, L.layer) and list[i].name == name or time() - list[i].t > 86400 then table.remove(list, i) end end
	table.insert(list, 1, { layer = L.layer, name = name or "", t = time() })
	while #list > 12 do table.remove(list) end
end
-- without the one we are on
function L.Before()
	local o = {}
	for _, p in ipairs(L.app.charDB.past) do if not L.Same(p.layer, L.layer) then o[#o + 1] = p end end
	return o
end
function L.LookAround()
	for i = 1, 40 do look("nameplate" .. i) end
	look("target") look("mouseover")
end
local function forget()
	moved, votes, L.layer = GetTime(), nil, nil
	L.app:After(QUIET + .1, L.LookAround)
	L.Changed()
end

function L.StartSense(app)
	moved, L.layer = GetTime() - SURE, nil
	app:RegisterEvent("NAME_PLATE_UNIT_ADDED", look)
	app:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() look("mouseover") end)
	app:RegisterEvent("PLAYER_TARGET_CHANGED", function() look("target") end)
	app:RegisterEvent("PLAYER_ENTERING_WORLD", function() forget() L.OnTravel() end)
	app:RegisterEvent("ZONE_CHANGED_NEW_AREA", function() forget() L.OnTravel() end)
	app:RegisterEvent("SHARD_TRANSFER", function() forget() L.OnMoved() end) -- the game has put us on another layer
	L.LookAround()
end
