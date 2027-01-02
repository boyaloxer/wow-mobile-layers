-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Assist defense: while it is on, a call from where you are asks for an invite by itself. You press Accept, the game moves you to their layer, and
-- the fight is marked on your map.
local _, L = ...
local D, app = L.D, L.app
local ASK_WAIT, INVITE_WAIT, AGAIN = 2, 75, 600 -- a moment, so the nearest call wins; for the invite; nobody twice within
local MOST, HOUR, FRESH = 6, 3600, 90 -- defenses an hour, so it's no way to hop layers; how long a call counts
local heard, asked, joins = {}, {}, {}

-- -> why not now, or nil
function D.Busy()
	if D.calling then return "You're calling yourself." end
	if L.ask then return "You're looking for a layer." end
	if IsInGroup() then return "You're in a group." end
	if InCombatLockdown() or D.Try(UnitAffectingCombat, "player") then return "You're fighting." end
	if D.Try(UnitIsDeadOrGhost, "player") then return "You're dead." end
	if D.Try(UnitOnTaxi, "player") then return "You're flying." end
	if D.Try(IsInInstance) then return "Not in here." end
	while joins[1] and GetTime() - joins[1] > HOUR do table.remove(joins, 1) end
	if #joins >= MOST then return "Six defenses within an hour: that's enough for now." end
end
function D.StartHelp()
	app.charDB.assist = true
	L.Changed()
end
function D.StopHelp()
	app.charDB.assist, D.ask = nil, nil
	heard = {}
	L.Changed()
end
function D.OnCall(from, map, x, y, foes, people)
	if not app.charDB.assist then return end
	heard[D.Base(from)] = { from = from, map = map, x = x, y = y, foes = foes, people = people, at = GetTime(), first = heard[D.Base(from)] and heard[D.Base(from)].first or GetTime() }
	local f = D.fight
	if f and f.who == D.Base(from) then f.map, f.x, f.y = map, x, y end
end
function D.OnOver(from)
	local who = D.Base(from)
	heard[who] = nil
	if D.ask and D.ask.who == who then D.ask = nil end
	if D.fight and D.fight.who == who then D.EndFight() D.Say("The fight is over", "They stopped calling. Your group stays together.") end
	L.Changed()
end
function D.OnNo(from, why)
	if not D.ask or D.ask.who ~= D.Base(from) then return end
	D.ask = nil
	heard[D.Base(from)] = nil
	D.Say("No invite", why == "full" and "Their raid is full." or "The call is over.")
	L.Changed()
end
local function pickOne()
	local map = D.ZoneOf(D.Here())
	local best, near
	for who, c in pairs(heard) do
		if GetTime() - c.at > FRESH then heard[who] = nil
		elseif (app.charDB.anywhere or D.ZoneOf(c.map) == map) and not (asked[who] and GetTime() - asked[who] < AGAIN) and GetTime() - c.first >= ASK_WAIT then
			local far = D.Way(c.map, c.x, c.y) or 1e6
			if not near or far < near then best, near = c, far end
		end
	end
	return best
end
function D.TickHelp()
	local t, a = GetTime(), D.ask
	if a and t - a.at > INVITE_WAIT then D.ask = nil L.Changed() end
	if not app.charDB.assist or D.ask or D.Busy() then return end
	local c = pickOne()
	if not c then return end
	local who = D.Base(c.from)
	D.ask = { who = who, from = c.from, at = t, call = c }
	asked[who] = t
	D.Send("J", "WHISPER", c.from)
	D.Say(D.ZoneName(c.map) .. " needs defense", ("%d %s seen, %d defending. Press Accept when the invite comes."):format(c.foes, c.foes == 1 and "enemy" or "enemies", c.people), true)
	L.Changed()
end

-- the game's own invite comes up; whether it is on another layer, the game says itself
function D.OnInvite(name, _, _, _, _, other)
	name, other = D.Read(name), D.Read(other)
	local a = D.ask
	if not a or D.Base(name) ~= a.who then return end
	a.other = other
	L.Changed()
end
function D.OnGroup()
	local a = D.ask
	if a and IsInGroup() and D.InGroup(a.who) then
		joins[#joins + 1] = GetTime()
		D.fight = { who = a.who, map = a.call.map, x = a.call.x, y = a.call.y, move = a.other }
		D.ask = nil
		D.Mark()
		if a.other then D.Say("You're in", "Press the arrow by your chat window to change to their layer.", true) end
		L.Changed()
	elseif D.fight and not IsInGroup() then D.EndFight() end
end
function D.OnMoved() if D.fight and D.fight.move then D.fight.move = nil D.Say("You're on their layer", "The fight is marked on your map.") L.Changed() end end
function D.OnPlace(from, map, x, y)
	local f = D.fight
	if not f or f.who ~= D.Base(from) then return end
	local far = f.map ~= map or math.abs(f.x - x) + math.abs(f.y - y) > 8
	f.map, f.x, f.y = map, x, y
	if far then D.Mark() end
end

---------------------------------------------------------------- the mark on the map: the game's own pin, unless you have put one there yourself
local ours
local function pin() return D.Try(C_Map and C_Map.GetUserWaypoint) end
local function isOurs()
	local p = pin()
	return not p or ours and p.uiMapID == ours[1] and p.position and math.abs(p.position.x - ours[2]) < .002 and math.abs(p.position.y - ours[3]) < .002
end
function D.Mark()
	local f = D.fight
	if not f or not UiMapPoint or not C_Map.SetUserWaypoint or not D.Try(C_Map.CanSetUserWaypointOnMap, f.map) or not isOurs() then return end
	ours = { f.map, f.x / 1000, f.y / 1000 }
	D.Try(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(ours[1], ours[2], ours[3]))
	if C_SuperTrack then D.Try(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
end
function D.EndFight()
	D.fight = nil
	if ours and pin() and isOurs() then D.Try(C_Map.ClearUserWaypoint) end
	ours = nil
	L.Changed()
end

---------------------------------------------------------------- how it looks, for somebody who is alone
function D.Demo()
	local map, x, y = D.Here()
	if not x or D.fight or D.calling then return app:Alert({ title = "Not now", text = "Try it outdoors, while nothing else is going on." }) end
	D.fight = { who = "", map = map, x = x < 900 and x + 60 or x - 60, y = y }
	D.Mark()
	D.Say("Somebody needs defense", "This is how it looks: the fight is on your map for 20 seconds.")
	L.Changed()
	app:After(20, function() if D.fight and D.fight.who == "" then D.EndFight() end end)
end

local pill
local function live()
	local f, text = D.fight
	if D.calling then text = D.Foes() .. (D.Foes() == 1 and " enemy" or " enemies")
	elseif f then
		local far = not f.move and D.Way(f.map, f.x, f.y)
		text = f.move and "Change layer" or far and ("%.0f yd"):format(far) or "On your map"
	elseif D.ask then text = "Accept the invite" end
	if text == pill then return end
	pill = text
	if text then app:SetLive({ left = "Defense", right = text, color = "danger", screen = "defense" }) elseif not L.ask then app:ClearLive() end
end
function D.Start()
	D.calling, D.ask, D.fight, pill = nil, nil, nil, nil
	app:UsePrefix(D.PREFIX, D.Hear)
	app:RegisterEvent("NAME_PLATE_UNIT_ADDED", D.Look)
	app:RegisterEvent("PLAYER_TARGET_CHANGED", function() D.Look("target") end)
	app:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() D.Look("mouseover") end)
	app:Every(1, function()
		D.TickChannel(D.calling or app.charDB.assist)
		D.TickCall()
		D.TickHelp()
		live()
	end)
end
function D.Stop()
	if D.calling then D.EndCall() end
	D.ask = nil
	if D.fight then D.EndFight() end
	D.TickChannel(false)
end
