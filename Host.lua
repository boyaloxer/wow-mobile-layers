-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Giving a swap: when hosting is on, a player of this zone who asks for another layer than ours gets an invite.
-- Off until the player turns it on. Six invites in ten minutes, one a second, nobody twice within a minute, a party of five;
-- only alone or with the guests themselves, and never in a fight, a queue, an instance or a swap of our own.
local _, L = ...
local app = L.app
local MOST, SPAN, AGAIN, OPEN, GAP = 6, 600, 60, 60, 1
local REST, AFTER_MOVE, ANSWER = 2, 20, 10
local sent, invited, answered = {}, {}, {} -- when; name -> when; name -> when

local function trim()
	local t = GetTime()
	while sent[1] and t - sent[1] >= SPAN do table.remove(sent, 1) end
end
-- who is in our group, and whether all of them are guests
local function party()
	if not L.Group() then return 0, true end
	if IsInRaid() or not L.Try(UnitIsGroupLeader, "player") then return 5, false end
	local n, guests = 0, true
	for i = 1, 4 do
		if L.Try(UnitExists, "party" .. i) then
			n = n + 1
			local who = L.FullName("party" .. i)
			if not (who and invited[L.Base(who)]) then guests = false end
		end
	end
	return n, guests
end
-- -> nil, or why hosting rests: words for the page
function L.HostRests()
	local why = L.Unfit()
	if why then return ({ combat = "Paused while you fight.", dead = "Paused while you're dead.", flight = "Paused on a flight path.", instance = "Paused in here.", queue = "Paused while you're in a queue." })[why] end
	if L.Fought() < REST then return "Paused while you fight." end
	if L.ask then return "Paused while you look for a layer." end
	if GetTime() - L.lastMove < AFTER_MOVE then return "Starts again in a moment." end
	if not L.Zone() then return "There are no layers here." end
	if not L.layer then return "Waiting until your layer is known." end
	local n, guests = party()
	if not guests then return "Paused while you're in a group." end
	trim()
	if #sent >= MOST then return "Resting after six invites." end
	local open = 0
	for who, at in pairs(invited) do if GetTime() - at < OPEN and not L.InParty(who) then open = open + 1 end end
	if 1 + n + open >= 5 then return "Your group is full." end
end
function L.InParty(name)
	for i = 1, 4 do
		local who = L.Try(UnitExists, "party" .. i) and L.FullName("party" .. i)
		if who and L.Base(who) == name then return true end
	end
	return false
end

function L.OnRequest(sender, q)
	if not app.charDB.host then return end -- then nobody hears from us where we are
	local name, t, zone = L.Base(sender), GetTime(), L.Zone()
	if name == L.FullName("player") then return end
	if not zone or q.zone ~= zone then return end
	local function answer(mark)
		if answered[name] and t - answered[name] < ANSWER then return end
		answered[name] = t
		app:SendRaw(L.PREFIX, L.Answer(name, L.layer, zone, mark), "WHISPER", sender)
	end
	if not q.ok then return answer("s") end
	if L.HostRests() then return answer("p") end
	local mine = L.Server(L.layer)
	if q.avoid[mine] or q.want and L.Server(q.want) ~= mine then
		answer("s")
		if q.avoid[mine] then app:SendRaw(L.PREFIX, "same", "WHISPER", sender) end
		return
	end
	if invited[name] and t - invited[name] < AGAIN or sent[#sent] and t - sent[#sent] < GAP then return answer("s") end
	sent[#sent + 1], invited[name] = t, t
	local invite = C_PartyInfo and C_PartyInfo.InviteUnit or rawget(_G, "InviteUnit")
	L.Log("invited", name, "who asked for a layer")
	invite(sender)
	answer("h")
	L.Changed()
end
function L.SetHost(on)
	app.charDB.host = on or nil
	L.Changed()
end
function L.StartHost() sent, invited, answered = {}, {}, {} end
