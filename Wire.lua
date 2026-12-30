-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Every message that players' LayerSwap understands, and nothing else in this app knows how they look.
-- LayerSwap is by Adam5288. This file was written from how the messages behave; none of its code is in here.
--
-- All are hidden whispers with the prefix "LayerSwap":
--   inv layer <LS 1429 not 5123-77 r3>   a request: zone 1429, any layer but 5123-77. r3: the sender keeps the third set of rules,
--                                        which Swap.lua does (its limits are listed there). Hosts skip requests without it.
--   heard Name|5123-77|1429|h            the answer to Name: my layer, my zone, and h: I host, p: I host but not right now,
--                                        s: I host but skip this one, o: I don't host (we say nothing then). "-" for what isn't known.
--   same                                 we are on the same layer already
-- LayerSwap also adds where you stand (x,y). It isn't needed, so we don't tell strangers.
local _, L = ...
L.PREFIX, L.RULES = "LayerSwap", 3

function L.Request(zone, not_)
	return ("inv layer <LS %d%s r%d>"):format(zone, not_ and " not " .. not_ or "", L.RULES)
end
-- -> { zone, want, avoid = { [server] = true } } or nil when it isn't a request that may be answered
function L.ReadRequest(text)
	local body = text:match("^inv layer%s*<LS([^<>]*)>")
	if not body then return nil end
	body = body .. " "
	local rules = tonumber(body:match("%sr(%d+)%s"))
	local q = { zone = tonumber(body:match("^%s*(%d+)%s")), want = body:match("%swant%s+(%d+%-%d+)"), avoid = {}, ok = rules ~= nil and rules >= L.RULES }
	for id in body:gmatch("%snot%s+(%d+%-%d+)") do q.avoid[L.Server(id)] = true end
	return q
end
function L.Answer(name, layer, zone, mark) return ("heard %s|%s|%s|%s"):format(name, layer or "-", zone or "-", mark) end

-- Two creatures with the same server number in their id stand on the same layer
function L.Server(layer) return layer and layer:match("^(%d+)%-") end
function L.Same(a, b) return a ~= nil and b ~= nil and L.Server(a) == L.Server(b) end

function L.Heard(text, sender, channel)
	if channel ~= "WHISPER" then return end
	if text == "same" then return L.OnAnswer(sender, "same") end
	local layer, zone, mark = text:match("^heard .-|([^|]*)|([^|]*)|([^|]*)$")
	if mark then return L.OnAnswer(sender, mark, layer ~= "-" and layer or nil, tonumber(zone)) end
	local q = L.ReadRequest(text)
	if q then L.OnRequest(sender, q) end
end
