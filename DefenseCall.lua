-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Request defense: says where you are and how many enemies your game has seen, and invites who wants to come. They land on your layer, as it is
-- the one who joins that the game moves.
local _, L = ...
local D, app = L.D, L.app
local AGAIN, LASTS, SEEN = 45, 600, 180 -- the call is repeated; it ends by itself; how long an enemy counts
local MOST, HOUR, GAP = 4, 3600, 1 -- calls in an hour; seconds between two invites
local foes, calls, waiting, invited = {}, {}, {}, {}

---------------------------------------------------------------- enemies, as the game shows them: nobody can just claim some
local function look(unit)
	if D.Try(UnitIsPlayer, unit) and D.Try(UnitIsEnemy, "player", unit) then
		local id = D.Try(UnitGUID, unit) or D.Try(UnitName, unit)
		if id then foes[id] = GetTime() end
	end
end
D.Look = look
function D.Foes()
	local n, t = 0, GetTime()
	for id, at in pairs(foes) do if t - at > SEEN then foes[id] = nil else n = n + 1 end end
	return math.min(99, n)
end

---------------------------------------------------------------- calling
local function people() return math.max(1, D.Try(GetNumGroupMembers) or 1) end
local function mayInvite() return not IsInGroup() or D.Try(UnitIsGroupLeader, "player") or IsInRaid() and D.Try(UnitIsGroupAssistant, "player") end
local function room() -- how many more fit
	return (IsInRaid() and 40 or 5) - people()
end
function D.Call(test)
	if D.calling then return end
	local function no(text) app:Alert({ title = "Not now", text = text }) end
	local map, x = D.Here()
	if D.Try(IsInInstance) or not x then return no("You can only call for defense in the open world.") end
	if D.Foes() == 0 and not test then return no("Your game hasn't seen an enemy player in the last few minutes.") end
	if not mayInvite() then return no("Only your group's leader can call for defense.") end
	local t = GetTime()
	while calls[1] and t - calls[1] > HOUR do table.remove(calls, 1) end
	if #calls >= MOST then return no(("That was %d calls within an hour. Give it a rest."):format(MOST)) end
	calls[#calls + 1] = t
	D.StopHelp()
	if L.ask then L.CancelAsk() end
	D.calling, waiting, invited = { at = t, map = map }, {}, {}
	L.Log("calling for defense in", D.ZoneName(map))
	L.Changed()
end
function D.EndCall(why)
	if not D.calling then return end
	D.calling, waiting = nil, {}
	D.Send("E", "CHANNEL")
	if IsInGroup() then D.Send("E", IsInRaid() and "RAID" or "PARTY") end
	if why then D.Say("Your call ended", why) end
	L.Changed()
end
function D.Waiting() return #waiting end
function D.NeedsRaid() return D.calling and #waiting > 0 and IsInGroup() and not IsInRaid() and room() <= 0 and D.Try(UnitIsGroupLeader, "player") end

function D.OnJoin(from)
	local c, who, t = D.calling, D.Base(from), GetTime()
	if not c then return D.Send("N;over", "WHISPER", from) end
	if invited[who] and t - invited[who] < 60 then return end
	for _, w in ipairs(waiting) do if D.Base(w) == who then return end end
	if #waiting >= 40 or IsInRaid() and room() <= 0 then return D.Send("N;full", "WHISPER", from) end
	waiting[#waiting + 1] = from
	L.Changed()
end
local function open() -- invites still on the way
	local n, t = 0, GetTime()
	for who, at in pairs(invited) do if t - at < 60 and not D.InGroup(who) then n = n + 1 end end
	return n
end
function D.InGroup(who)
	local raid = IsInRaid()
	for i = 1, raid and 40 or 4 do
		local u = (raid and "raid" or "party") .. i
		local name = D.Try(UnitExists, u) and L.FullName(u)
		if name and L.Base(name) == who then return true end
	end
	return false
end

function D.TickCall()
	local c, t = D.calling, GetTime()
	if not c then return end
	if t - c.at > LASTS then return D.EndCall("It was ten minutes. Call again if they're still there.") end
	if D.Try(IsInInstance) then return D.EndCall("You left the open world.") end
	if not mayInvite() then return D.EndCall("You no longer lead the group.") end
	local map, x, y = D.Here()
	if x then c.map, c.x, c.y = map, x, y end
	if c.x and (not c.said or t - c.said > AGAIN) and D.Send(("C;%d;%d;%d;%d;%d"):format(c.map, c.x, c.y, D.Foes(), people()), "CHANNEL") then c.said = t end
	if c.x and IsInGroup() and (not c.told or t - c.told > 8) then
		c.told = t
		D.Send(("P;%d;%d;%d"):format(c.map, c.x, c.y), IsInRaid() and "RAID" or "PARTY")
	end
	if waiting[1] and room() - open() > 0 and (not c.invite or t - c.invite >= GAP) then
		local who = table.remove(waiting, 1)
		c.invite, invited[D.Base(who)] = t, t
		D.Try(C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit, who)
		L.Changed()
	end
end
-- from a click only: the game doesn't let an addon do it by itself
function D.MakeRaid() (C_PartyInfo and C_PartyInfo.ConvertToRaid or ConvertToRaid)() end
