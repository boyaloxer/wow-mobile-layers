-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Asking for a swap: who is in this zone, a hidden request to each of them, an invite you accept, the move, and out of the group.
--
-- The rules a request promises to keep ("r3", see Wire.lua). Each has a test in tools/test.py:
--   none in a fight or 6 s after it, dead, on a flight path, in an instance, in a queue or in a group; an invite that comes then is declined
--   ten moves an hour in one zone, as the game allows; no request after that, and an invite is declined
--   10 s between two requests, nobody twice within 15 minutes, 49 players at most, your own guild last
--   (LayerSwap's own rules. Within them, who has hosted lately is asked first: most players of a zone have no such addon)
--   no more requests once an invite is there, or after three hosts on your own layer
--   out of the host's group soon after the move
local _, L = ...
local app = L.app
local WHO_WAIT, INVITE_WAIT, POPUP, LATE = 5, 8, 60, 30
local BURST, MOST, AGAIN, PAUSE = 8, 49, 900, 10
local HOUR, CAP = 3600, 10
local REST, SAME_MAX = 6, 3
local MOVE_WAIT, LEAVE_AFTER = 15, 3.5
local FULL, WIDE = 50, 900 -- the game names 50 players at most. In a zone with more, the next searches go by level, for so long
local LEVELS = { "60", "50-59", "40-49", "30-39", "1-29" }
local HOSTS = 7 * 86400 -- who hosts is remembered this long
local fought, last, hushed, over = -100, -100, {}, nil -- over: the last request, for invites that come after it
L.lastMove = -100

---------------------------------------------------------------------------
-- What is allowed
---------------------------------------------------------------------------
local function movesHere()
	local zone = L.Zone()
	local list, now = app.charDB.moves[zone or 0] or {}, time()
	while list[1] and now - list[1] >= HOUR do table.remove(list, 1) end
	return list, zone
end
function L.SwapsLeft() return math.max(0, CAP - #movesHere()) end
function L.MinutesToNext()
	local list = movesHere()
	return list[1] and math.ceil((list[1] + HOUR - time()) / 60) or 0
end
local function countMove()
	local list, zone = movesHere()
	if not zone then return end
	list[#list + 1] = time()
	app.charDB.moves[zone] = list
end

L.USE_THAT = "Your other layer addon, LayerSwap, is on. With both working, players would be asked twice, so this app does nothing until LayerSwap is off."
function L.TurnOff()
	if InCombatLockdown() then return app:Alert({ title = "You're in a fight", text = "Press it again when it's over." }) end
	local off = C_AddOns and C_AddOns.DisableAddOn or rawget(_G, "DisableAddOn")
	if off then off("LayerSwap") end
	if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
end
local WHY = {
	combat = "Not while you're fighting.", dead = "Not while you're dead.", flight = "Not on a flight path.",
	instance = "There are no layers in here.", queue = "Not while you're in a queue or listed in the group finder.", group = "Leave your group first.",
}
-- -> nil, or why there is no swap now, in words for the player
function L.WhyNot()
	if L.standDown then return L.USE_THAT end
	local why = L.Unfit() or L.Group() and "group"
	if why then return WHY[why] end
	if GetTime() - fought < REST then return "In a moment. You just fought." end
	if not L.Zone() then return "There are no layers here." end
	if L.SwapsLeft() == 0 then return ("You've layered ten times here. The next one is in %d min."):format(L.MinutesToNext()) end
	if GetTime() - last < PAUSE then return "In a moment. You just asked." end
end

---------------------------------------------------------------------------
-- The request. L.ask: { stage = "who", "asking", "waiting", "invited" or "joined", zone, queue, sent, told = { [name] = true } }
---------------------------------------------------------------------------
local function say(text, good) L.note, L.noteGood, L.noteAt = text, good, GetTime() end
local function live()
	local a = L.ask
	if not a then return app:ClearLive() end
	app:SetLive({ left = "Layers", right = ({ who = "Looking", asking = "Asking", waiting = "Waiting", invited = "Invited", joined = "Moving" })[a.stage], screen = "main" })
end
local function stage(s)
	L.ask.stage, L.ask.since = s, GetTime()
	L.Log("now", s)
	live() L.Changed()
end
-- The game's own player lists open by themselves when a search comes back. While ours runs they don't hear of it; one that is open stays as it is.
local LISTS = { "LFGWhoListFrame", "FriendsFrame" }
local function hush()
	for _, name in ipairs(LISTS) do
		local f = rawget(_G, name)
		if f and not hushed[f] and f:IsEventRegistered("WHO_LIST_UPDATE") and not f:IsVisible() then
			hushed[f] = true
			f:UnregisterEvent("WHO_LIST_UPDATE")
		end
	end
end
local function unhush()
	if not next(hushed) then return end
	for f in pairs(hushed) do f:RegisterEvent("WHO_LIST_UPDATE") end
	hushed = {}
	for _, name in ipairs(LISTS) do
		local f = rawget(_G, name)
		if f and f:IsVisible() then return end -- the player is looking at it: it still needs its results
	end
	L.Try(C_FriendList.SetWhoToUi, false) -- a /who of the player's goes to the chat again
end
-- how the requests went: "0: 12, 9: 3" is twelve sent and three the game refused with number 9
local function results(a)
	local o = {}
	for r, n in pairs(a.results) do o[#o + 1] = r .. ": " .. n end
	table.sort(o)
	return #o > 0 and table.concat(o, ", ") or "none"
end
function L.EndAsk(text, good, open) -- open: an invite that still comes is welcome
	if L.ask then L.Log("over:", text, "| asked", L.ask.sent, "| game's results", results(L.ask), "| can help", L.ask.hosts, "| same layer", L.ask.same) end
	over, L.ask = { ask = L.ask, at = GetTime(), open = open }, nil
	say(text, good)
	live() L.Changed()
end
function L.StopSwap() unhush() L.ask = nil end

-- "", or " 50-59": in a crowded zone each press looks at other levels, so it finds players the one before didn't
local crowd = {} -- zone -> { at = when it was full, next }
local function levels(a)
	local c = crowd[a.zone]
	if not c or GetTime() - c.at > WIDE then crowd[a.zone] = nil return "" end
	c.next = c.next % #LEVELS + 1
	a.levels = LEVELS[c.next]
	return " " .. a.levels
end

-- Call it from a click: the game only searches players for one
function L.Ask()
	if L.ask then return end
	local why = L.WhyNot()
	if why then
		L.Log("pressed, but:", why)
		return app:Alert({ title = "Not now", text = why }) -- the page says it already: without this the button seems dead
	end
	local zone, name = L.Zone()
	last = GetTime()
	L.ask = { zone = zone, name = name, queue = {}, told = {}, sent = 0, hosts = 0, same = 0, tokens = BURST, results = {} }
	L.Log("pressed in", name, zone)
	say(nil)
	hush()
	L.Try(C_FriendList.SetWhoToUi, true)
	local origin = Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social or 1
	local ok = pcall(C_FriendList.SendWho, (rawget(_G, "WHO_TAG_ZONE") or "z-") .. '"' .. name .. '"' .. levels(L.ask), origin)
	if not ok then L.Log("the game refused the search") unhush() return L.EndAsk("The game didn't let us look for players. Try again in a moment.") end
	if L.unhush then L.unhush:Cancel() end
	L.unhush = app:After(30, unhush) -- a late answer would open that window too
	stage("who")
end
function L.CancelAsk()
	if L.ask and L.ask.stage ~= "joined" then L.EndAsk("Cancelled.") end
end

local function onWho()
	local a = L.ask
	app:After(0, unhush)
	if not a or a.stage ~= "who" then return end
	local asked, now, me, guild = app.charDB.asked, time(), L.FullName("player"), L.Try(GetGuildInfo, "player")
	for n, at in pairs(asked) do if now - at >= AGAIN then asked[n] = nil end end
	local hosts, first, parts, own, all = app.db.hosts, {}, {}, {}, 0
	for n, at in pairs(hosts) do if now - at >= HOSTS then hosts[n] = nil end end
	local rows, unread = L.Try(C_FriendList.GetNumWhoResults) or 0, 0
	if rows >= FULL and not a.levels then crowd[a.zone] = { at = GetTime(), next = 0 } end
	for i = 1, rows do
		local p = C_FriendList.GetWhoInfo(i)
		local n = p and L.Read(p.fullName)
		if not n then unread = unread + 1 end
		-- everyone here is in the zone: that is what was searched for. Most are named with a part of it, as "Woodpaw Hills" in Feralas
		if n and L.Base(n) ~= me then
			all = all + 1
			if not asked[L.Base(n)] then
				local to = guild and L.Read(p.fullGuildName) == guild and own or L.Read(p.area) == a.name and first or parts
				table.insert(to, math.random(#to + 1), n)
			end
		end
	end
	local open = #first
	for _, n in ipairs(parts) do first[#first + 1] = n end
	local at = 1
	for i = 1, #first do
		if hosts[L.Base(first[i])] then table.insert(first, at, table.remove(first, i)) at = at + 1 end
	end
	for _, n in ipairs(own) do first[#first + 1] = n end
	while #first > MOST do first[#first] = nil end
	L.Log("the search found", rows, "| unreadable", unread, "| others", all, "| not asked lately", #first, "| in the open", open, "| known hosts", at - 1, a.levels and "| level " .. a.levels or "")
	if #first == 0 then
		local where, text = a.levels and " of level " .. a.levels or "", nil
		if all == 0 then text = a.levels and "Nobody else" .. where .. " is here. Press again for other levels." or "Nobody else was found in this zone."
		elseif crowd[a.zone] then text = "You've asked these players" .. where .. " already. Press again for others."
		else text = "You've asked everyone here. Try again in a few minutes, or in a busier zone." end
		return L.EndAsk(text)
	end
	a.queue, a.all = first, #first
	stage("asking")
end

local function sendSome(a)
	a.tokens = math.min(BURST, a.tokens + 1)
	while a.tokens >= 1 and a.queue[1] do
		if not app:SendRaw(L.PREFIX, L.Request(a.zone), "WHISPER", a.queue[1], function(r) r = tostring(r) a.results[r] = (a.results[r] or 0) + 1 end) then break end
		local n = L.Base(table.remove(a.queue, 1))
		a.told[n], app.charDB.asked[n] = GetTime(), time()
		a.sent, a.tokens = a.sent + 1, a.tokens - 1
	end
	if not a.queue[1] then stage("waiting") else L.Changed() end
end

local function decline()
	local no = rawget(_G, "DeclineGroup")
	if no then no() end
	local hide = rawget(_G, "StaticPopup_Hide")
	if hide then hide("PARTY_INVITE") end
end

-- once a second, and when something happened
local function tick()
	if InCombatLockdown() then fought = GetTime() end
	local a = L.ask
	if not a then return end
	local t = GetTime() - a.since
	if a.stage ~= "joined" and L.Unfit() then
		if a.stage == "invited" then decline() end
		return L.EndAsk(WHY[L.Unfit()])
	end
	if a.stage == "who" and t > WHO_WAIT then L.EndAsk("The game didn't answer. Try again in a moment.")
	elseif a.stage == "asking" then sendSome(a)
	elseif a.stage == "waiting" and t > INVITE_WAIT then
		L.EndAsk(a.hosts > 0 and "Somebody could have helped, but no invite came. Try again." or "Nobody who can help was found. Try again, or in a busier zone.", nil, true)
	elseif a.stage == "invited" and t > POPUP then L.EndAsk("The invite ran out.")
	elseif a.stage == "joined" and t > MOVE_WAIT then
		L.EndAsk("You're in the group, but the game didn't move you.")
		if app.charDB.leave then L.LeaveGroup() end
	end
end

function L.OnAnswer(sender, mark, layer, zone)
	local a = L.ask
	if not a or not a.told[L.Base(sender)] or a.stage == "joined" then return end
	L.Log("answer from", L.Base(sender), mark, layer or "", zone or "")
	if mark == "h" or mark == "p" or mark == "s" then app.db.hosts[L.Base(sender)] = time() end
	if mark == "same" then
		a.same = a.same + 1
	elseif mark == "h" and (not zone or zone == a.zone) then a.hosts = a.hosts + 1 end
	L.Changed()
end

-- An invite. We only touch those of players we asked; the player answers all others, and accepts ours.
local function onInvite(name, _, _, _, _, otherLayer)
	name, otherLayer = L.Read(name), L.Read(otherLayer)
	L.Log("an invite from", name or "a hidden name", "| other layer", otherLayer)
	if name and not L.ask and over and over.ask and GetTime() - over.at < LATE and over.ask.told[L.Base(name)] and not L.Group() then
		if not over.open then return decline() end -- moved already, or cancelled
		L.ask = over.ask
	end
	local a = L.ask
	if not a or not name or not a.told[L.Base(name)] or a.stage == "joined" then return end
	if L.Unfit() or GetTime() - fought < REST or L.SwapsLeft() == 0 then
		decline()
		return L.EndAsk(L.SwapsLeft() == 0 and "You've used up your layers here for now." or "An invite came at a bad moment. Ask again.")
	end
	if otherLayer == false then -- the game says the host is where we are
		decline()
		a.same = a.same + 1
		if a.same >= SAME_MAX then return L.EndAsk("Everyone here seems to be on your layer. Try another zone.") end
		return L.Changed()
	end
	a.queue, a.host = {}, L.Base(name)
	app.db.hosts[a.host] = time()
	stage("invited")
end
local function onInviteGone()
	local a = L.ask
	if a and a.stage == "invited" and not L.Group() then app:After(.5, function()
		if L.ask == a and a.stage == "invited" and not L.Group() then L.EndAsk("The invite is gone.") end
	end) end
end

local function onGroup()
	local a = L.ask
	if not a then return end
	if not L.Group() then
		if a.stage == "joined" then L.EndAsk("The group is gone, and you weren't moved.") end
		return
	end
	if a.stage == "joined" then return end
	-- a friend's group and not a host's: that one is the player's own
	if a.stage ~= "invited" then return L.EndAsk("You joined a group, so the search stopped.") end
	stage("joined")
end

-- The game moved us. Also called when it does so by itself.
function L.OnMoved()
	local a = L.ask
	L.lastMove = GetTime()
	L.Log("the game moved us", L.Group() and "in a group" or "alone")
	if L.Group() then countMove() end -- the game counts these, whoever asked
	if not a then return end
	if a.stage ~= "joined" then return L.EndAsk("The game moved you to another layer by itself.") end
	L.EndAsk("You're on another layer.", true)
	app:Notify({ title = "You're on another layer", text = app.charDB.leave and "You leave the group in a moment." or "Leave the group when you're ready." })
	if app.charDB.leave then app:After(LEAVE_AFTER, function() if L.Group() then L.LeaveGroup() end end) end
end
function L.OnTravel()
	if L.ask and L.ask.stage ~= "joined" then L.EndAsk("You went somewhere else, so the search stopped.") end
end

function L.StartSwap(app)
	last, fought, over, L.ask, L.note = -100, -100, nil, nil, nil
	app.db.hosts = app.db.hosts or {} -- name -> when they last hosted
	app:RegisterEvent("WHO_LIST_UPDATE", onWho)
	app:RegisterEvent("PARTY_INVITE_REQUEST", function(...) onInvite(...) L.D.OnInvite(...) end)
	app:RegisterEvent("PARTY_INVITE_CANCEL", onInviteGone)
	app:RegisterEvent("GROUP_ROSTER_UPDATE", function() onGroup() L.D.OnGroup() L.Changed() end)
	app:RegisterEvent("PLAYER_REGEN_DISABLED", function() fought = GetTime() tick() end)
	app:RegisterEvent("PLAYER_REGEN_ENABLED", function() fought = GetTime() end)
	app:Every(1, function() tick() L.Changed() end)
end
function L.Fought() return GetTime() - fought end

-- Somebody left the game between the search and the whisper: the game complains in chat about a whisper the player never wrote
local add = rawget(_G, "ChatFrame_AddMessageEventFilter")
if add then add("CHAT_MSG_SYSTEM", function(_, _, text)
	text = L.Read(text)
	local form, a = rawget(_G, "ERR_CHAT_PLAYER_NOT_FOUND_S"), L.ask
	if not (a and form and type(text) == "string") then return false end
	for n, at in pairs(a.told) do if GetTime() - at < 10 and text == form:format(n) then return true end end
	return false
end) end
