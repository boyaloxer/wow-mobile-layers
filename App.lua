-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Layers: the app itself, and what its other files share.
--   Wire.lua: every message that is spoken with other players' LayerSwap. Sense.lua: when the game moves you. Log.lua: what happened.
--   Swap.lua: asking for a swap. Host.lua: giving one. Screens.lua: what you see.
--   Defense*.lua: calling for help when your town is attacked, and helping others. It works with LayerSwap on, too.
local _, L = ...
local AT = "Interface\\AddOns\\WoWMobile_Layers\\"

L.app = WoWMobile:RegisterApp({
	id = "layers", name = "Layers", icon = AT .. "icon", mark = AT .. "mark", marks = true, color = { .4, .455, .184 },
	version = "0.13", author = "boyaloxer", tablet = true,
	onInit = function(app)
		local c = app.charDB
		c.past = c.past or {}
		c.asked, c.moves = c.asked or {}, c.moves or {} -- who was asked and when; when a swap moved us, by zone
		if c.leave == nil then c.leave = true end
		L.standDown = L.Loaded("LayerSwap") -- it does all this itself: two answers to one request would be two invites
		L.StartLog(app)
		L.StartSense(app)
		L.StartSwap(app)
		L.StartHost(app)
		L.D.Start()
		if not L.standDown then app:UsePrefix(L.PREFIX, L.Heard) end
	end,
	onStop = function() L.StopSwap() L.D.Stop() end,
})

function L.Loaded(name)
	local f = C_AddOns and C_AddOns.IsAddOnLoaded or rawget(_G, "IsAddOnLoaded")
	return f ~= nil and f(name) and true or false
end
-- The game hides some values from addons at times. Those are nothing to us.
function L.Read(v)
	local hidden = rawget(_G, "issecretvalue")
	if hidden and hidden(v) then return nil end
	return v
end
-- A function of the game that may not be there, or may refuse: its first result, readable, or nil
function L.Try(f, ...)
	if not f then return nil end
	local ok, v = pcall(f, ...)
	if ok then return L.Read(v) end
end
-- Players have two names, and the game writes them as "Ana Bell", "Ana-Bell" and "Ana Bell-TheirRealm7". -> "Ana Bell"
function L.Base(name)
	local both = name:match("^(%S+ %S+)%-.+$")
	if both or name:find(" ", 1, true) then return both or name end
	local base, tail = name:match("^(.+)%-([^%-]+)$")
	if not base then return name end
	if tail:find("%d") then return L.Base(base) end -- a realm
	return base .. " " .. tail
end
function L.FullName(unit)
	local first, last = UnitName(unit)
	first, last = L.Read(first), L.Read(last)
	if not first or first == "" then return nil end
	return last and last ~= "" and first .. " " .. last or first
end
function L.Group() return IsInGroup() and true or false end
function L.LeaveGroup()
	local leave = C_PartyInfo and C_PartyInfo.LeaveParty or rawget(_G, "LeaveParty")
	if leave then leave() end
end

-- The zone: its number, which all players share whatever their language, and its name
function L.Zone()
	if not C_Map then return nil end
	local id = L.Try(C_Map.GetBestMapForUnit, "player")
	for _ = 1, 8 do
		local m = id and L.Try(C_Map.GetMapInfo, id)
		if not m then return nil end
		if m.mapType == 3 then return id, m.name end -- a zone; smaller is a cave or a floor in it
		if not m.mapType or m.mapType < 3 then return nil end
		id = m.parentMapID
	end
end

-- Why nobody can be moved right now, or nil. Both halves use it.
function L.Unfit()
	if InCombatLockdown() or L.Try(UnitAffectingCombat, "player") then return "combat" end
	if L.Try(UnitIsDeadOrGhost, "player") then return "dead" end
	if L.Try(UnitOnTaxi, "player") then return "flight" end
	if L.Try(IsInInstance) then return "instance" end
	if L.Try(C_LFGList and C_LFGList.HasActiveEntryInfo) then return "queue" end
	for i = 1, 3 do
		local s = L.Try(rawget(_G, "GetBattlefieldStatus"), i)
		if s and s ~= "none" then return "queue" end
	end
end

function L.Changed()
	if L.Redraw then L.Redraw() end
	if L.RedrawDefense then L.RedrawDefense() end
end
