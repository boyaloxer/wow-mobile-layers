-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- What the others hear and say. Calls go over a hidden channel that is only joined while you call or help; all else is whispered, or said in the
-- group. Everything that comes in is a stranger's word: it is read strictly, and never put on the screen as it is.
--   C;map;x;y;foes;people   I'm under attack there (x, y: 0 to 1000), foes: enemies my game has seen, people: how many we are
--   E                       it's over
--   J                       (whisper) I'd come: invite me
--   N;why                   (whisper) no: full, over or busy
--   P;map;x;y               (group) the fight is here now
local _, L = ...
local D, app = {}, L.app
L.D = D
D.PREFIX, D.CHANNEL = "LayerDef1", "LayerDefenseNet"

function D.Read(v) if issecretvalue and issecretvalue(v) then return nil end return v end
function D.Try(f, ...)
	if not f then return nil end
	local r = { pcall(f, ...) }
	if not r[1] then return nil end
	for i = 2, 9 do r[i] = D.Read(r[i]) end
	return r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]
end
D.Base = L.Base
-- news: on the phone, or at the top of the screen while it is away
function D.Say(title, text, urgent) L.Log("defense:", title, text or "") app:Notify({ title = title, text = text or "", screen = "defense", urgent = urgent }) end

---------------------------------------------------------------- where
-- -> the map's number, x and y (0 to 1000), or nil where the game won't say
function D.Here()
	if not C_Map then return nil end
	local map = D.Try(C_Map.GetBestMapForUnit, "player")
	local p = map and D.Try(C_Map.GetPlayerMapPosition, map, "player")
	if not p or not p.GetXY then return map end
	local x, y = D.Try(p.GetXY, p)
	if type(x) ~= "number" or type(y) ~= "number" then return map end
	return map, math.floor(x * 1000 + .5), math.floor(y * 1000 + .5)
end
function D.ZoneName(map)
	local m = map and D.Try(C_Map.GetMapInfo, map)
	return m and D.Read(m.name) or "an unknown place"
end
-- the zone a map is in: a cave, a mine or a floor has a map of its own, and who stands in it is still where the others are
function D.ZoneOf(map)
	local id = map
	for _ = 1, 8 do
		local m = id and D.Try(C_Map.GetMapInfo, id)
		if not m then return map end
		if m.mapType == 3 then return id end
		if not m.mapType or m.mapType < 3 then return map end
		id = m.parentMapID
	end
	return map
end
-- how far and which way, in yards and as a word; nil on another map
function D.Way(map, x, y)
	local m, mx, my = D.Here()
	if m ~= map or not mx then return nil end
	local w, h = D.Try(C_Map.GetMapWorldSize, map)
	if not w or not h then return nil end
	local dx, dy = (x - mx) / 1000 * w, (y - my) / 1000 * h
	local far = math.sqrt(dx * dx + dy * dy)
	local names = { "east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast" }
	return far, names[math.floor(math.atan2(dy, dx) / (math.pi / 4) + .5) % 8 + 1]
end

---------------------------------------------------------------- the channel
local tried
function D.Index()
	local i = D.Try(GetChannelName, D.CHANNEL)
	return type(i) == "number" and i > 0 and i or nil
end
-- joined while it is of use, left again after that
function D.TickChannel(want)
	local fight = InCombatLockdown()
	if want then
		if D.Index() or fight or tried and GetTime() - tried < 15 then return end
		if select("#", GetChannelList()) / 3 >= 17 then -- the game allows 20, and the player may want some
			if not D.crowded then D.crowded = true D.Say("No room for defense calls", "You're in so many chat channels that the game allows no more. Leave one.") end
			return
		end
		tried = GetTime();
		(JoinTemporaryChannel or JoinChannelByName)(D.CHANNEL)
	elseif D.Index() and not fight then
		LeaveChannelByName(D.CHANNEL)
		tried = nil
	end
end
if ChatFrame_AddMessageEventFilter then -- joining it is no news for the chat window
	ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE", function(_, _, _, _, _, _, _, _, _, _, name)
		name = D.Read(name)
		return type(name) == "string" and name:find(D.CHANNEL, 1, true) ~= nil
	end)
end

---------------------------------------------------------------- saying and hearing
function D.Send(text, kind, to)
	if kind == "CHANNEL" then to = D.Index() if not to then return false end end
	return app:SendRaw(D.PREFIX, text, kind, to)
end
local function number(v, lo, hi) v = tonumber(v) return v and v == math.floor(v) and v >= lo and v <= hi and v or nil end
local hears = {}
D.hears = hears
function hears.C(from, way, map, x, y, foes, people)
	map, x, y, foes, people = number(map, 1, 99999), number(x, 0, 1000), number(y, 0, 1000), number(foes, 0, 99), number(people, 1, 40)
	if way == "CHANNEL" and map and x and y and foes and people then D.OnCall(from, map, x, y, foes, people) end
end
function hears.E(from, way) if way == "CHANNEL" or way == "PARTY" or way == "RAID" then D.OnOver(from) end end
function hears.J(from, way) if way == "WHISPER" then D.OnJoin(from) end end
function hears.N(from, way, why) if way == "WHISPER" then D.OnNo(from, why) end end
function hears.P(from, way, map, x, y)
	map, x, y = number(map, 1, 99999), number(x, 0, 1000), number(y, 0, 1000)
	if (way == "PARTY" or way == "RAID") and map and x and y then D.OnPlace(from, map, x, y) end
end
function D.Hear(text, from, way)
	if L.Base(from) == L.FullName("player") then return end
	if C_FriendList and D.Try(C_FriendList.IsIgnored, from) then return end
	local f = hears[text:match("^(%u)") or ""]
	if f then f(from, way, strsplit(";", (text:match("^%u;(.*)$") or ""))) end
end
