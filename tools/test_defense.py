# The defense half, run from test.py: two players in two games, with their messages carried across.
DEF = """MINE='%s' local un=UnitName UnitName=function(u) if u=='player' then return MINE:match('^(%%S+) ?(.*)$') end return un(u) end
POS={1429,420,650} RAID=false PIN=nil CH=nil FULLCH=0 X.lead=true IsInRaid=function() return RAID end GetNumGroupMembers=function() local n=0 for _ in pairs(X.party) do n=n+1 end return n>0 and n+1 or 0 end UnitIsGroupAssistant=function() return false end
local info=C_Map.GetMapInfo C_Map.GetBestMapForUnit=function() return POS and POS[1] end C_Map.GetPlayerMapPosition=function() return POS and {GetXY=function() return POS[2]/1000,POS[3]/1000 end} end C_Map.GetMapWorldSize=function() return 3000,2000 end
C_Map.CanSetUserWaypointOnMap=function() return true end C_Map.SetUserWaypoint=function(p) PIN=p end C_Map.GetUserWaypoint=function() return PIN end C_Map.ClearUserWaypoint=function() PIN=nil end
UiMapPoint={CreateFromCoordinates=function(m,x,y) return {uiMapID=m,position={x=x,y=y}} end} C_SuperTrack={SetSuperTrackedUserWaypoint=function() end} C_PartyInfo.ConvertToRaid=function() RAID=true end C_FriendList.IsIgnored=function(n) return n==IGNORE end
GetChannelList=function() local o={} for i=1,FULLCH*3 do o[i]=1 end return unpack(o) end GetChannelName=function(n) return n==CH and 5 or 0 end JoinTemporaryChannel=function(n) CH=n end LeaveChannelByName=function() CH=nil end
FOE={} local ue=UnitExists UnitExists=function(u) return u:find('^foe') and true or ue(u) end UnitIsPlayer=function(u) return FOE[u]~=nil end UnitIsEnemy=function(_,u) return FOE[u]=='foe' end local ug=UnitGUID UnitGUID=function(u) return FOE[u] and 'Player-'..u or ug(u) end
function foes(n) for i=1,n do FOE['foe'..i]='foe' SIM.fire('NAME_PLATE_UNIT_ADDED','foe'..i) end end function HAS(t) for _,n in ipairs(P.notes) do if n.title==t then return n end end end """
class World:
    def __init__(w, *names, more=""):
        w.p = {n: new(DEF % n + more, open_=False) for n in names}
        for s in w.p.values(): s.do("SIM.sent={} P.Phone.OpenApp('layers','defense') SIM.go(.6)")
    def go(w, sec):
        for _ in range(int(sec * 2)):
            for s in w.p.values(): s.do("SIM.go(.5)")
            for n, s in w.p.items():
                for m in list(s.lua.eval("SIM.sent").values()):
                    m = list(m.values())
                    if m[0] != "LayerDef1": continue
                    for o, t in w.p.items():
                        if o != n and (m[2] == "CHANNEL" and t.lua.eval("CH~=nil") or m[2] == "WHISPER" and m[3].split("-")[0] == o or m[2] in ("PARTY", "RAID") and n in t.lua.eval("X.party").values()): t.do(f"SIM.fire('CHAT_MSG_ADDON','LayerDef1',{m[1]!r},'{m[2]}','{n}-Realm7')")
                s.do("SIM.sent={}")
    def invites(w, n): r = list(w.p[n].lua.eval("X.invites").values()); w.p[n].do("X.invites={}"); return r
def dcheck(w, what, who, code): check(w.p[who], "defense: " + what, code); [check_quiet(s, what) for s in w.p.values()]
def check_quiet(s, what): assert not s.errors(), what + "\n" + "\n".join(s.errors())
A_, B_ = "Ana Bell", "Bo Crow"
w = World(A_, B_); a, b = w.p[A_], w.p[B_]; w.go(2); dcheck(w, "nothing joined or said until it is switched on", B_, "CH==nil"); shot(a, "d1-quiet")
a.do("SIM.press('Request defense') SIM.go(.3)"); dcheck(w, "no enemy seen, no call", A_, "SIM.find(\"Your game hasn't seen an enemy player in the last few minutes.\") and not L.D.calling"); a.do("SIM.press('OK') SIM.go(.5)")
b.do("L.D.StartHelp()"); w.go(2); dcheck(w, "a helper listens", B_, "CH=='LayerDefenseNet' and SIM.find('Listening')"); shot(b, "d2-listening")
a.do("foes(7) SIM.press('Request defense')"); w.go(6); dcheck(w, "a call, with what the game has seen", A_, "SIM.find('7 enemies seen') and SIM.find('1 defending in Elwynn Forest')"); shot(a, "d3-calling"); dcheck(w, "the helper asks by himself, and hears of it", B_, "HAS('Elwynn Forest needs defense') and SIM.find('Accept the invite')"); shot(b, "d4-asked")
assert w.invites(A_) == ["Bo Crow-Realm7"]; b.do("invite('Ana Bell-Realm7',true) X.lead=false join('Ana Bell') SIM.go(.3)"); a.do("join('Bo Crow')"); w.go(1); dcheck(w, "in: change layer, and the fight is on the map", B_, "PIN.uiMapID==1429 and math.abs(PIN.position.x-.42)<.001 and SIM.find('Change layer') and X.left==0"); shot(b, "d5-layer")
b.do("POS={1429,320,650} SIM.fire('SHARD_TRANSFER')"); w.go(6); dcheck(w, "moved: how far and which way, and it stays in the group", B_, "SIM.find('300 yards east') and X.left==0"); shot(b, "d6-way"); a.do("POS={1429,420,750}"); w.go(10); dcheck(w, "the mark follows", B_, "math.abs(PIN.position.y-.75)<.001 and SIM.find('361 yards southeast')")
a.do("SIM.press('Stop calling')"); w.go(2); dcheck(w, "over: the mark goes, the group stays", B_, "PIN==nil and X.left==0 and HAS('The fight is over')"); dcheck(w, "and the channel is left", A_, "CH==nil")
b.do("X.lead=true X.party={} SIM.group=false SIM.fire('GROUP_ROSTER_UPDATE')"); a.do("X.party={} SIM.group=false SIM.fire('GROUP_ROSTER_UPDATE') SIM.press('Request defense')"); w.go(8); dcheck(w, "the same caller not twice in ten minutes", B_, "SIM.find('Listening')~=nil")
for what, code in (("in a group", "join('Zed Fox')"), ("in a fight", "SIM.combat=true"), ("dead", "X.dead=true"), ("for another zone", "POS={1436,1,1}"), ("for somebody ignored", "IGNORE='Ana Bell-Realm7'")):
    w = World(A_, B_); a, b = w.p[A_], w.p[B_]; b.do("L.D.StartHelp()"); w.go(2); b.do(code); a.do("foes(2) L.D.Call()"); w.go(8); dcheck(w, "no help " + what, B_, "not HAS('Elwynn Forest needs defense') and L.D.ask==nil")
b.do("IGNORE=nil POS={1436,1,1} A.charDB.anywhere=true"); w.go(50); dcheck(w, "from every zone, if that's wanted", B_, "HAS('Elwynn Forest needs defense')~=nil")
w = World(A_, B_); a, b = w.p[A_], w.p[B_]; b.do("L.D.StartHelp()"); w.go(2); b.do("POS={40,1,1}"); a.do("foes(2) L.D.Call()"); w.go(8); dcheck(w, "who stands in a mine of the zone helps too", B_, "HAS('Elwynn Forest needs defense')~=nil and L.D.ask~=nil")
w = World(A_, B_, more="X.loaded.LayerSwap=true "); a, b = w.p[A_], w.p[B_]; b.do("L.D.StartHelp() PIN={uiMapID=1,position={x=.5,y=.5}}"); w.go(2); a.do("foes(1) L.D.Call()"); w.go(8); dcheck(w, "it works with LayerSwap on", A_, "#X.invites==1"); b.do("join('Ana Bell')"); a.do("join('Bo Crow')"); w.go(9); dcheck(w, "your own pin is left alone", B_, "PIN.uiMapID==1 and SIM.find(\"You're there\")")
w = World(A_); a = w.p[A_]; a.do("foes(3) L.D.Call() L.SetHost(true)"); w.go(2); a.do(ASK % "Cy Dune"); dcheck(w, "no layer guests in a defense party", A_, "#X.invites==0"); a.do("L.SetHost(false)")
for i in range(7): a.do(f"SIM.fire('CHAT_MSG_ADDON','LayerDef1','J','WHISPER','Hero N{i}-Realm7')")
w.go(9); inv = w.invites(A_); assert len(inv) == 4, inv; a.do("X.party={'Hero N0','Hero N1','Hero N2','Hero N3'} SIM.group=true SIM.fire('GROUP_ROSTER_UPDATE')"); w.go(2); dcheck(w, "a full party is asked to become a raid", A_, "SIM.find('Make it a raid') and SIM.find('5 defending, 3 more coming in Elwynn Forest')"); shot(a, "d7-raid"); a.do("SIM.press('Make it a raid')"); w.go(6); inv = w.invites(A_); assert len(inv) == 3, inv
for bad in ("C", "C;1429", "C;x;1;1;1;1", "C;1429;5000;1;1;1", "C;1429;1;1;1;99", "C;1429;1.5;1;1;1", "|Hx|h", "P;1;1", "Z;1", "", "N", "C;" + "9" * 240): a.do(f"SIM.fire('CHAT_MSG_ADDON','LayerDef1',{bad!r},'CHANNEL','Zed Fox') SIM.fire('CHAT_MSG_ADDON','LayerDef1',{bad!r},'WHISPER','Zed Fox')")
dcheck(w, "rubbish does nothing", A_, "true"); w.go(600); dcheck(w, "a call ends after ten minutes", A_, "HAS('Your call ended') and not L.D.calling")
w = World(A_); a = w.p[A_]; a.do("L.D.Demo()"); w.go(1); dcheck(w, "the demo", A_, "PIN and SIM.find('180 yards east')"); w.go(21); dcheck(w, "and it cleans up", A_, "PIN==nil"); a.do("P.Set('model','folio') SIM.go(.5) P.Phone.OpenApp('layers','defense') SIM.go(1)"); shot(a, "d8-tablet"); a.do("foes(1) L.D.Call() SIM.go(1) P.SetEnabled(A,false) SIM.go(1)"); dcheck(w, "switched off, it lets go of everything", A_, "L.D.calling==nil and CH==nil")
