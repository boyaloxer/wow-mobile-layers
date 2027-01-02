# Copyright (C) 2026 boyaloxer
# SPDX-License-Identifier: GPL-2.0-only
"""Checks of Layers, in the phone's simulated WoW. python3 tools/test.py [folder]: with a folder, screenshots go there.
It needs the phone's repository (wow-mobile) beside this one, or its place in WOWMOBILE."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
PHONE = os.environ.get("WOWMOBILE") or os.path.join(ROOT, "..", "wow-mobile")
sys.path.insert(0, os.path.join(PHONE, "tools", "sim"))
import sim
from sim import Sim
sim.PLACES["WoWMobile_Layers"] = ROOT
OUT = sys.argv[1] if len(sys.argv) > 1 else None; done = 0
def check(s, what, code="true"):
    global done
    assert s.lua.eval(code), f"FAILED: {what}   ({code})\nnote: {s.lua.eval('L.note')}  stage: {s.lua.eval('L.ask and L.ask.stage')}\n" + "\n".join(s.errors())
    assert not s.errors(), f"FAILED: {what}: Lua errors\n" + "\n".join(s.errors())
    done += 1; print("ok  ", what)
# The parts of the game this app talks to. X is the world: what is around, who is online, who is in the group.
WORLD = """WoWMobileDB={phone={welcomed=true,logins=9}}
X={units={},who={},party={},map=1429,wall=1000000,left=0,declined=0,invites={},loaded={},asks=0,restricted=true}
time=function(t) if t then return os.time(t) end return X.wall+math.floor(SIM.t) end
function strsplit(d,s) local o={} for p in (s..d):gmatch('(.-)'..(d=='-' and '%-' or d)) do o[#o+1]=p end return unpack(o) end
C_AddOns={IsAddOnLoaded=function(n) return X.loaded[n] or false end}
C_Map={GetBestMapForUnit=function() return X.map end,GetMapInfo=function(id) return ({[1429]={mapType=3,name='Elwynn Forest',parentMapID=13},[40]={mapType=4,name='Mine',parentMapID=1429},[1436]={mapType=3,name='Westfall',parentMapID=13},[13]={mapType=2,name='Land'}})[id] end}
function UnitExists(u) return X.units[u]~=nil or X.party[tonumber(u:match('^party(%d)$') or 0)]~=nil end
function UnitPlayerControlled(u) return X.units[u]:sub(1,6)=='Player' or X.units[u]:sub(1,3)=='Pet' end
function UnitGUID(u) return X.units[u] end
local own=UnitName function UnitName(u) local n=u and X.party[tonumber(u:match('^party(%d)$') or 0)] if n then return n:match('^(%S+) ?(.*)$') end return own(u) end
function UnitAffectingCombat() return SIM.combat or false end
function UnitIsDeadOrGhost() return X.dead or false end function UnitOnTaxi() return X.taxi or false end function IsInInstance() return X.inst or false,'none' end
function UnitIsGroupLeader() return X.lead or false end function GetGuildInfo() return 'Oak' end
C_LFGList={HasActiveEntryInfo=function() return X.listed or false end}
C_PartyInfo={LeaveParty=function() X.left=X.left+1 X.party={} SIM.group=false SIM.fire('GROUP_ROSTER_UPDATE') end,InviteUnit=function(n) X.invites[#X.invites+1]=n end}
function DeclineGroup() X.declined=X.declined+1 end function StaticPopup_Hide(w) X.hid=w end
Enum.SocialWhoOrigin={Social=1}
FriendsFrame=CreateFrame('Frame','FriendsFrame',UIParent) FriendsFrame:Hide() FriendsFrame:RegisterEvent('WHO_LIST_UPDATE') FriendsFrame:SetScript('OnEvent',function() X.popped=true end)
LFGWhoListFrame=CreateFrame('Frame','LFGWhoListFrame',UIParent) LFGWhoListFrame:Hide() LFGWhoListFrame:RegisterEvent('WHO_LIST_UPDATE') LFGWhoListFrame:SetScript('OnEvent',function(self) X.popped=true self:Show() end) LFGWhoListFrame.IsEventRegistered=function(_,e) return SIM.events[e] and SIM.events[e][LFGWhoListFrame] and true or false end
function FriendsFrame:IsEventRegistered(e) return SIM.events[e] and SIM.events[e][self] and true or false end
C_FriendList={SetWhoToUi=function(on) X.toui=on end,SendWho=function(q) X.asks=X.asks+1 X.query=q if not X.deaf then C_Timer.After(.5,function() SIM.fire('WHO_LIST_UPDATE') end) end end,GetNumWhoResults=function() return #X.who end,GetWhoInfo=function(i) return X.who[i] end}
function ChatFrame_AddMessageEventFilter(e,f) if e=='CHAT_MSG_SYSTEM' then X.filter=f end end ERR_CHAT_PLAYER_NOT_FOUND_S="No player named '%s' is currently playing."
function folk(n,zone,guild,from) for i=1,n do X.who[#X.who+1]={fullName=(from or 'Ana')..' Bell'..i,area=zone or 'Elwynn Forest',fullGuildName=guild or ''} end end
function see(server,n) for i=1,n or 1 do X.units['nameplate'..i]='Creature-0-'..server..'-0-77-448-00'..server..i SIM.fire('NAME_PLATE_UNIT_ADDED','nameplate'..i) end end
function whispers() local o={} for _,m in ipairs(SIM.sent) do if m[1]=='LayerSwap' then o[#o+1]=m end end return o end
function hear(text,from,ch) SIM.fire('CHAT_MSG_ADDON','LayerSwap',text,ch or 'WHISPER',from) end
function invite(from,other) SIM.fire('PARTY_INVITE_REQUEST',from,false,false,false,false,other) end
function join(name) X.party={name} SIM.group=true SIM.fire('GROUP_ROSTER_UPDATE') end
"""
AD = ("WoWMobile", "WoWMobile_Layers")
class S(Sim):
    def load(self, addon): # the app's own table is what the checks look into
        if addon != "WoWMobile_Layers": return super().load(addon)
        run = self.lua.eval("function(src, name, addon, ns) assert(loadstring(src, name))(addon, ns) end"); L = self.lua.globals().L = self.lua.table()
        for f in [l.strip() for l in open(f"{ROOT}/{addon}.toc")]:
            if f.endswith(".lua"): run(open(f"{ROOT}/{f}", encoding="utf8").read(), f"@{addon}/{f}", addon, L)
        self.lua.execute(f"SIM.fire('ADDON_LOADED', '{addon}')")
def new(more="", open_=True):
    s = S(saved=WORLD + more, addons=AD); s.do("SIM.go(7) A=P.apps.layers"); s.do("P.Phone.OpenApp('layers') SIM.go(1)") if open_ else None; return s
def shot(s, n):
    cut = list(s.lua.eval("(function() local o={} for _,f in ipairs(SIM.all) do if f:IsVisible() then for _,r in ipairs(f.regions) do if r.kind=='FontString' and r.shown then r.cut=nil r:Lines() if r.cut then o[#o+1]=r.text end end end end end return o end)()").values())
    assert not cut, f"FAILED: cut off on {n}: {cut}"
    if OUT: s.shot(n, OUT)

s = new(); check(s, "before any move there is none to show", "SIM.find('None yet') and SIM.find('Layer')"); shot(s, "1-unknown")
s.do("SIM.fire('SHARD_TRANSFER') SIM.go(.2)"); check(s, "the game moves you: it says when and where", "SIM.find('Just now') and A.charDB.past[1].name=='Elwynn Forest' and not A.charDB.past[1].group and SIM.find('The game did it')")
s.do("X.wall=X.wall+720 SIM.go(1)"); check(s, "and later how long ago", "SIM.find('12 min ago')~=nil"); s.do("GetEvictionTimeRemaining=function() return 250 end SIM.fire('SHARD_TRANSFER_IMMINENT') SIM.go(.2)"); check(s, "it counts down to the next one", "SIM.find('in 5 min') and SIM.find('The game moves you')"); shot(s, "1b-soon"); s.do("GetEvictionTimeRemaining=function() return 0 end X.map=40 SIM.go(1)"); check(s, "a mine belongs to its zone", "L.Zone()==1429"); s.do("X.map=1429")
check(s, "a name with a hyphen, and a realm behind it", "L.Base('Jean-Luc Picard-Realm7')=='Jean-Luc Picard' and L.Base('Ana-Bell')=='Ana Bell' and L.Base('Ana Bell-Realm7')=='Ana Bell'")
s = new(open_=False); s.do("P.Phone.OpenApp('layers')"); check(s, "the page is filled in the moment it opens", "SIM.find('None yet')")

# a whole swap
s = new(); s.do("see(5123,1) folk(3) folk(2,nil,'Oak','Own') folk(1,'Goldshire',nil,'Far') X.who[#X.who+1]={fullName='Jaina',area='Elwynn Forest'} SIM.go(1) SIM.press('Layer') SIM.go(.2)")
check(s, "the button looks for players in this zone", "X.asks==1 and X.query=='z-\"Elwynn Forest\"' and L.ask.stage=='who' and SIM.find('Cancel')"); s.do("SIM.go(2.5)")
check(s, "the game's own window stays shut, and works again after", "not X.popped and not LFGWhoListFrame:IsVisible() and FriendsFrame:IsEventRegistered('WHO_LIST_UPDATE') and LFGWhoListFrame:IsEventRegistered('WHO_LIST_UPDATE') and X.toui==false")
z = new(); z.do("LFGWhoListFrame:Show() see(5123,1) folk(3) SIM.go(1) L.Ask() SIM.go(2)"); check(z, "a list the player has open stays open and up to date", "X.popped and LFGWhoListFrame:IsVisible() and X.toui==true and L.ask.stage=='waiting'")
check(s, "everybody of the zone gets one request, in the words LayerSwap knows", "#whispers()==6 and whispers()[1][2]=='inv layer <LS 1429 r3>' and whispers()[1][3]=='WHISPER'")
check(s, "your guild comes last, and you aren't asked yourself", "whispers()[4][4]:find('^Far') and whispers()[5][4]:find('^Own') and whispers()[6][4]:find('^Own') and L.ask.stage=='waiting'"); shot(s, "2-waiting")
check(s, "the game's complaint about somebody who left isn't shown", "X.filter(nil,nil,\"No player named 'Ana Bell1' is currently playing.\")==true and X.filter(nil,nil,\"No player named 'Zed' is currently playing.\")==false")
s.do("hear('heard Jaina|6000-77|1429|h','Ana Bell2-Realm') invite('Stranger')"); check(s, "somebody else's invite is left alone", "X.declined==0 and L.ask.stage=='waiting' and L.ask.hosts==1")
s.do("invite('Ana Bell2',true) SIM.go(.3)"); check(s, "a host's invite is the player's to accept", "X.declined==0 and L.ask.stage=='invited' and SIM.find('Ana Bell2 invites you. Press Accept in the game\\'s window.')"); shot(s, "3-invited")
s.do("join('Ana Bell2') SIM.go(1)"); check(s, "in the group it waits for the move", "L.ask.stage=='joined' and X.left==0"); s.do("SIM.fire('SHARD_TRANSFER') SIM.go(1)")
check(s, "moved: it says so, and it counts", "L.ask==nil and L.noteGood and L.SwapsLeft()==9 and X.left==0"); shot(s, "4-swapped"); s.do("SIM.go(3)"); check(s, "then it leaves the group", "X.left==1")
s.do("invite('Ana Bell3',true)"); check(s, "a late invite is declined after the move", "X.declined==1 and X.hid=='PARTY_INVITE'")
s.do("SIM.go(15) L.Ask() SIM.go(2)"); check(s, "nobody is asked twice within 15 minutes", "#whispers()==6 and L.note:find('asked everyone')"); s.do("X.wall=X.wall+901 SIM.go(11) L.Ask() SIM.go(2.5)"); check(s, "after that they are", "#whispers()==12")

# the promises
def refused(what, set_, unset=""):
    s = new(); s.do(f"see(5123,1) folk(3) SIM.go(1) {set_} L.Ask() SIM.go(3)"); check(s, "no request " + what, "X.asks==0 and #whispers()==0 and SIM.find('Not now') and A.db.log[#A.db.log]:find('pressed, but:')")
refused("in a fight", "SIM.combat=true"); refused("within 6 s after one", "SIM.fire('PLAYER_REGEN_ENABLED') SIM.go(3)"); refused("while dead", "X.dead=true"); refused("on a flight path", "X.taxi=true"); refused("in an instance", "X.inst=true")
refused("in a queue", "X.listed=true"); refused("in a group", "SIM.group=true"); refused("where there are no layers", "X.map=13"); refused("after ten moves in an hour", "A.charDB.moves[1429]={} for i=1,10 do A.charDB.moves[1429][i]=time() end")
s = new("X.loaded.LayerSwap=true "); s.do("see(5123,1) folk(3) A.charDB.host=true SIM.go(1) L.Ask() hear('inv layer <LS 1429 not 9-9 r3>','Bo Crow') SIM.go(3)"); check(s, "with LayerSwap on it stays off the network", "X.asks==0 and #whispers()==0 and #X.invites==0"); shot(s, "5-layerswap"); check(s, "and says so before anything else", "SIM.find('ATTENTION') and SIM.find('Layers is paused')"); s.do("OFF=nil C_AddOns.DisableAddOn=function(n) OFF=n end SIM.press('Turn LayerSwap off and reload') SIM.go(.2)"); check(s, "one press puts it right", "OFF=='LayerSwap' and SIM.reloaded")
s = new(); s.do("see(5123,1) A.charDB.moves[1429]={} for i=1,10 do A.charDB.moves[1429][i]=time()-3000 end"); check(s, "ten moves use up the hour", "L.SwapsLeft()==0 and L.MinutesToNext()==10"); s.do("X.map=1436"); check(s, "another zone has its own", "L.SwapsLeft()==10"); s.do("X.map=1429 X.wall=X.wall+700"); check(s, "and an hour later they are back", "L.SwapsLeft()==10")
s = new(); s.do("see(5123,1) folk(80) SIM.go(1) L.Ask() SIM.go(2)"); n = s.lua.eval("#whispers()"); assert 8 <= n <= 10, n; s.do("SIM.go(60)"); check(s, "49 players at most, eight at once and then one a second", "#whispers()==49")
s = new(); s.do("see(5123,1) folk(40) SIM.go(1) L.Ask() SIM.go(3) n=#whispers() who=whispers()[1][4] invite(who,true) SIM.go(5)"); check(s, "an invite ends the asking", "#whispers()==n and n<40 and L.ask.stage=='invited'")
s.do("SIM.combat=true SIM.fire('PLAYER_REGEN_DISABLED')"); check(s, "a fight that starts then declines it", "X.declined==1 and L.ask==nil")
s = new(); s.do("see(5123,1) folk(30) folk(2,nil,nil,'Host') A.db.hosts={['Host Bell1']=time()-100,['Host Bell2']=time()-9e5,['Ana Bell7']=time()-50} SIM.go(1) L.Ask() SIM.go(3)"); check(s, "who hosted in the last week is asked first", "(function() local a,b=L.Base(whispers()[1][4]),L.Base(whispers()[2][4]) return (a=='Host Bell1' and b=='Ana Bell7' or a=='Ana Bell7' and b=='Host Bell1') and not A.db.hosts['Host Bell2'] end)()"); s.do("hear('heard Me|-|1429|p',whispers()[3][4])"); check(s, "and who answers as one is remembered", "A.db.hosts[L.Base(whispers()[3][4])]==time()")
s = new(); s.do("see(5123,1) folk(5) SIM.go(1) L.Ask() SIM.go(3) for i=1,2 do invite(whispers()[i][4],false) end"); check(s, "hosts on your own layer are declined", "X.declined==2 and L.ask.same==2"); s.do("invite(whispers()[3][4],false)"); check(s, "and after three of them it stops", "X.declined==3 and L.ask==nil and L.note:find('your layer')")
s = new(); s.do("see(5123,1) folk(2) SIM.go(1) L.Ask() SIM.go(14)"); check(s, "nobody answers: it says so", "L.ask==nil and L.note:find('^Nobody who can help')"); s.do("invite('Ana Bell1',true)"); check(s, "an invite that still comes is welcome", "X.declined==0 and L.ask.stage=='invited'"); s.do("join('Ana Bell1') SIM.go(16)"); check(s, "no move: out of the group again", "L.ask==nil and X.left==1 and L.SwapsLeft()==10")
s = new(); s.do("see(5123,1) folk(2) SIM.go(1) L.Ask() SIM.go(3) SIM.press('Cancel') invite('Ana Bell1',true)"); check(s, "cancelled: an invite is declined", "L.ask==nil and X.declined==1"); s.do("L.Ask()"); check(s, "ten seconds between two requests", "X.asks==1 and L.ask==nil")
s = new(); s.do("see(5123,1) folk(2) SIM.go(1) L.Ask() SIM.go(3) join('Friend')  SIM.go(20) SIM.fire('SHARD_TRANSFER') SIM.go(5)"); check(s, "a friend's group is never left", "L.ask==nil and X.left==0")
s = new(); s.do("A.charDB.leave=false see(5123,1) folk(2) SIM.go(1) L.Ask() SIM.go(3) invite('Ana Bell1',true) join('Ana Bell1') SIM.fire('SHARD_TRANSFER') SIM.go(6)"); check(s, "staying in the group is a choice", "L.ask==nil and L.noteGood and L.SwapsLeft()==9 and X.left==0")
s = new(); s.do("SIM.go(1) folk(4) folk(46,'Goldshire',nil,'Far') L.Ask() SIM.go(55)"); check(s, "most of a zone stands in a part of it: they are asked too", "#whispers()==49 and X.query=='z-\"Elwynn Forest\"'")
s.do("SIM.go(12) X.who={} folk(3,'Goldshire',nil,'New') L.Ask() SIM.go(1)"); check(s, "the game names 50 at most, so the next press looks at one level", "X.query=='z-\"Elwynn Forest\" 60' and L.ask"); s.do("SIM.go(3)"); check(s, "and asks those", "#whispers()==52"); s.do("SIM.go(15) X.who={} L.Ask() SIM.go(2)"); check(s, "then at others", "X.query=='z-\"Elwynn Forest\" 50-59' and L.note:find('Press again for other levels')")
s.do("SIM.go(900) X.who={} folk(2,'Goldshire',nil,'Late') L.Ask() SIM.go(2)"); check(s, "later at everybody again", "X.query=='z-\"Elwynn Forest\"'")
s = new(); s.do("X.deaf=true see(5123,1) SIM.go(1) L.Ask() SIM.go(7)"); check(s, "the game doesn't answer", "L.ask==nil and L.note:find('answer')"); s.do("SIM.go(30)"); check(s, "its window works again", "FriendsFrame:IsEventRegistered('WHO_LIST_UPDATE')")

# the log
s = new(); s.do("see(5123,1) folk(3) folk(1,'Goldshire',nil,'Far') X.who[#X.who+1]={} SIM.go(1) local f=C_ChatInfo.SendAddonMessage C_ChatInfo.SendAddonMessage=function(...) f(...) return select(4,...)=='Ana Bell2' and 9 or 0 end L.Ask() SIM.go(3) hear('heard Jaina|6000-77|1429|h','Ana Bell1') SIM.go(12) all=table.concat(A.db.log,'\\n')")
check(s, "the log tells the whole story", "all:find('started: Layers 0.13',1,true) and all:find('pressed in Elwynn Forest 1429',1,true) and all:find('the search found 5 | unreadable 1 | others 4 | not asked lately 4 | in the open 3 | known hosts 0',1,true) and all:find('answer from Ana Bell1 h 6000-77 1429',1,true) and all:find(\"asked 4 | game's results 0: 3, 9: 1 | can help 1\",1,true)")
s.do("SIM.click(A.screens.main.corner) SIM.go(1)"); check(s, "and has a page", "SIM.find(\"What Layers did, newest first. It's kept on this computer, and saved when you type /reload or log out.\")"); shot(s, "7-log")
s.do("for i=1,5 do L.Log('again') end for i=1,400 do L.Log('line',i) end"); check(s, "it doesn't grow without end", "#A.db.log==300"); s.do("for i=1,5 do L.Log('again') end"); check(s, "and counts what repeats", "A.db.log[300]:find('again %(x5%)$')")
s.do("SIM.fire('ADDON_ACTION_BLOCKED','WoWMobile_Layers','SendWho()')"); check(s, "what the game blocks is in it", "A.db.log[300]:find('blocked WoWMobile_Layers SendWho',1,true)")
s = new("X.loaded.LayerSwap=true "); check(s, "with LayerSwap on the page says to use that one, and has no button", "SIM.find('Layers is paused') and SIM.find(L.USE_THAT..' Defense still works.') and not SIM.find('Layer') and not SIM.find('Help others layer') and A.screens.main.corner:IsVisible()"); shot(s, "8-uselayerswap")
s = new(); check(s, "without it that notice isn't there", "not SIM.find('Layers is paused') and SIM.find('Layer')")
s = new(); check(s, "nothing on the page says swap", "(function() for _,f in ipairs(SIM.all) do if f:IsVisible() then for _,r in ipairs(f.regions) do if r.kind=='FontString' and r.text and r.text:gsub('LayerSwap',''):lower():find('swap') then return false end end end end return true end)()")

# hosting
ASK = "hear('inv layer <LS 1429 not 6000-77 r3 45.2,61.0>','%s') "
s = new(); s.do("see(5123,1) SIM.go(1)" + ASK % "Bo Crow"); check(s, "hosting is off until it is turned on, and then nobody hears from us", "#X.invites==0 and #whispers()==0")
s.do("L.SetHost(true)" + ASK % "Bo Crow-Realm"); check(s, "on: an invite, and an answer LayerSwap knows", "X.invites[1]=='Bo Crow-Realm' and whispers()[1][2]=='heard Bo Crow|-|1429|h'"); shot(s, "6-hosting")
s.do("SIM.go(20)" + ASK % "Bo Crow"); check(s, "the same player not again within a minute", "#X.invites==1")
s.do("X.lead=true join('Bo Crow') SIM.go(2)" + ASK % "Cy Dune"); check(s, "with only guests in the group it goes on", "#X.invites==2"); s.do("X.party={'Friend'} SIM.go(2)" + ASK % "Di Elm"); check(s, "with a friend in it, it rests", "#X.invites==2 and whispers()[#whispers()][2]:find('|p$')")
s = new(); s.do("see(5123,1) L.SetHost(true) SIM.go(1) hear('inv layer <LS 1436 not 6000-77 r3>','A B') hear('inv layer <LS 1429 not 6000-77>','C D') hear('inv layer please <LS 1429 r3>','E F') hear('inv layer <LS 1429 want 6000-77 r3>','G H') hear('inv layer <LS 1429 r3>','K L','GUILD') hear('rubbish','M N') SIM.go(5)")
check(s, "no invite: another zone, no rules, another kind, a certain layer wanted", "#X.invites==0");
s = new(); s.do("see(5123,1) L.SetHost(true) SIM.go(1) X.lead=true for i=1,9 do hear('inv layer <LS 1429 r3>','P Q'..i) SIM.go(61) end"); check(s, "one after the other, everybody who asks is invited", "#X.invites==9")
s = new(); s.do("see(5123,1) L.SetHost(true) SIM.go(1) for i=1,6 do hear('inv layer <LS 1429 r3>','P Q'..i) SIM.go(1.5) end"); check(s, "no more open invites than places", "#X.invites==4")
for what, set_ in (("fighting", "SIM.combat=true"), ("dead", "X.dead=true"), ("in an instance", "X.inst=true"), ("in a queue", "X.listed=true"), ("asking ourselves", "folk(3) L.Ask()"), ("just moved", "SIM.fire('SHARD_TRANSFER') SIM.go(4) see(5123,2)")):
    s = new(); s.do(f"see(5123,1) L.SetHost(true) SIM.go(1) {set_} hear('inv layer <LS 1429 not 6000-77 r3>','Bo Crow') SIM.go(1)"); check(s, "no invites while " + what, "#X.invites==0")
s = new(); s.do("see(5123,1) L.SetHost(true) SIM.go(1) P.SetEnabled(A,false) hear('inv layer <LS 1429 r3>','Bo Crow') SIM.go(1)"); check(s, "switched off, nothing at all happens", "#X.invites==0 and #whispers()==0")
exec(open(HERE + '/test_defense.py').read())
print(done, "checks")
