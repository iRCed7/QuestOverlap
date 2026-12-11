local checks = 0
local function check(value, message) assert(value, message); checks = checks + 1 end
local faction, states, missing, unknownXP = 'Horde', {}, {}, {}
local Q = {}
assert(loadfile('QuestOverlap/Core.lua'))('QuestOverlap',Q)
UnitFactionGroup = function() return faction end
Q.PlannerStatus = function(id) return states[id] or 'future', 'prerequisite' end
local known, sources = {}, {}
Q.db = {
    QueryQuestSingle = function(id, field)
        if missing[id] then return nil end
        if field == 'name' then return known[id] end
        if field == 'requiredLevel' then return faction == 'Horde' and 55 or 48 end
        if field == 'questLevel' then return 60 end
        if field == 'startedBy' or field == 'finishedBy' then return {{sources[id] or id}} end
    end,
    QueryNPCSingle = function(id, field)
        if field == 'spawns' then return {[id == 10260 and 46 or 3] = {{-1,-1},{5,47}}} end
        if field == 'name' then return 'NPC ' .. id end
    end,
    QueryObjectSingle = function() error('Unexpected object read') end,
}
Q.zoneDB = {GetUiMapIdByAreaId = function(_,area) return area + 100 end}
Q.tracker = {GetZoneNameByID = function(_,area) return 'Zone ' .. area end}
check(Q.ZoneName(3)=='Zone 3','legacy TrackerUtils colon lookup remains supported')
Q.zoneDB.GetZoneName=function(area) assert(area==3,'AreaTable ID must be the first argument'); return 'Badlands' end
check(Q.ZoneName(3)=='Badlands','current ZoneDB dot lookup takes priority over legacy tracker')
Q.zoneDB.GetZoneName=function() return '' end
check(Q.ZoneName(3)=='Zone 3','empty current provider result falls back')
Q.zoneDB.GetZoneName=function() error('provider unavailable') end
check(Q.ZoneName(3)=='Zone 3','failed current provider result falls back safely')
local oldTracker=Q.tracker
Q.tracker={}
C_Map={GetAreaInfo=function(area) assert(area==3,'client receives AreaTable ID'); return 'Native Badlands' end}
check(Q.ZoneName(3)=='Native Badlands','client area name works without tracker naming API')
C_Map.GetAreaInfo=function() return 23 end
check(Q.ZoneName(3)==nil,'non-string provider results do not become zone names')
C_Map=nil; Q.tracker=nil; Q.zoneDB.GetZoneName=nil
check(Q.ZoneName(3)==nil,'missing naming providers fail gracefully')
check(Q.ZoneName(nil)==nil and Q.ZoneName(-1)==nil and Q.ZoneName('3')==nil,'invalid area identifiers are rejected')
Q.tracker=oldTracker
Q.Rewards = {Read = function(id, refresh) assert(not refresh, 'Guide must not request rewards'); return {xp = not unknownXP[id] and 100 or nil} end}
assert(loadfile('QuestOverlap/Guides.lua'))('QuestOverlap',Q)
local G = Q.Guides
for _, route in pairs(G.routes) do
    for _, step in ipairs(route) do
        for _, id in ipairs(type(step[1]) == 'table' and step[1] or {step[1]}) do known[id] = step[2] end
    end
end
sources[4862],sources[4729]=10260,10260
local ticks=0
local h=G.Query(55,'attunement',function() ticks=ticks+1 end)
check(#h.rows==15 and h.rows[1].id==98325 and h.rows[15].id==6602,'complete Forever Horde chain')
check(ticks>15 and ticks<400,'guide yields in a bounded set of records')
check(h.xp==1500 and h.xpKnown==15,'per-quest known XP counted once')
check(h.rows[10].note:find('Parallel group',1,true) and h.rows[13].note:find('all three',1,true),'parallel skulls and Axtroz gate explained')
check(h.rows[1].locations[1].x==5,'invalid dungeon coordinates skipped')
check(h.rows[1].locations[1].label:find('Zone 3',1,true),'guide pin labels use legacy zone lookup')
Q.zoneDB.GetZoneName=function(area) return area==3 and 'Badlands' or 'Burning Steppes' end
Q.tracker={}
h=G.Query(55,'attunement')
check(h.rows[1].locations[1].label:find('Badlands',1,true),'guide pin labels use current zone lookup without tracker helper')
states[98325]='completed'; states[4903]='active'; states[4941]='available'
h=G.Query(55,'attunement')
check(h.completed==1 and h.nextStep==2 and h.rows[2].status=='active','active quest prioritized over available pickup')
check(h.xp==1400,'completed reward removed from remaining estimate')
states[4903]='ready'; h=G.Query(55,'attunement')
check(h.rows[h.nextStep].status=='ready','turn-in readiness retained')
states[6602]='completed'; h=G.Query(55,'attunement')
check(h.finished and not h.nextStep,'final completion does not require all historical flags')
check(h.completed==2,'earlier missing completions never invented')
states={}; unknownXP[4903]=true; missing[6569]=true
h=G.Query(55,'attunement')
check(#h.rows==15 and h.rows[8].status=='unknown','missing quest still visible with unknown status')
check(h.xpKnown==13 and h.xp==1300,'missing XP stays partial, not fabricated')
missing={}; unknownXP={}
faction='Alliance'; states[6403]='completed'
local a=G.Query(55,'attunement')
check(#a.rows==16 and a.rows[1].id==4182 and a.rows[16].id==6502,'complete Alliance chain')
check(a.rows[14].id==6403 and a.rows[14].status=='completed','legacy completed Masquerade selected once')
states={[99435]='active',[6403]='available'}; a=G.Query(55,'attunement')
check(a.rows[14].id==99435 and a.nextStep==14,'active Forever Masquerade beats available alternative')
states={[6403]='active'}; a=G.Query(55,'attunement')
check(a.rows[14].id==6403,'active legacy version supported')
missing[99435]=true; states={}; a=G.Query(55,'attunement')
check(a.rows[14].id==6403,'legacy fallback used when Forever variant missing')
check(G.Query(55,'lbrs').route=='attunement','Horde-only extras not offered to Alliance')
local w=G.Query(55,'winterfall')
check(#w.rows==2 and w.rows[1].id==8464 and w.rows[2].id==5082,'Winterfall optional quests included')
faction='Neutral'; check(G.Query(55,'attunement').message,'unknown faction safely deferred')
faction='Horde'; missing={}; states={}
for _,id in ipairs({98325,4903,4724,4981,4862,4729}) do states[id]='available' end
local p=G.Query(55,'pickup')
check(#p.rows==6,'pickup route includes eligible initial main and optional pickups')
local byID={}; for _,row in ipairs(p.rows) do byID[row.id]=row end
check(byID[4862].stop==byID[4729].stop,'both Kibler pickups batched at one stop')
check(byID[4903].stop==byID[98325].stop,'Goretooth introduction and command batched')
check(byID[4981].stop<byID[4862].stop,'Kargath pickups precede Flame Crest')
check(not byID[4982] and not byID[6585],'locked Bijou and Axtroz not pickup stops')
states[98325]='ready'; p=G.Query(55,'pickup')
check(p.rows[1].id==98325 and p.rows[1].stop==p.rows[2].stop and p.rows[2].id==4903,'hand-in and pickup at same giver share one ordered stop')
states[98325]='completed'; states[4903]='active'; states[4862]='active'
p=G.Query(55,'pickup'); byID={}; for _,row in ipairs(p.rows) do byID[row.id]=row end
check(not byID[98325],'completed intro removed from pickup route')
check(byID[4903].stopText=='Continue: Quests already in your log','accepted quest moves to ongoing work')
check(byID[4862].stop>byID[4729].stop,'already picked Kibler quest not a repeat pickup')
states[4903]='ready'
p=G.Query(55,'pickup')
check(p.rows[1].id==4903 and p.rows[1].stopText:find('Turn in:',1,true),'ready main quest routes to turn-in first')
check(#p.rows==2,'ready LBRS main stops suggesting new side-quest dungeon pickups')
states={[4974]='active',[4724]='available',[4862]='available',[4729]='available',[6585]='future'}
p=G.Query(55,'pickup')
check(#p.rows==1 and p.rows[1].id==4974,'later UBRS stage avoids sending player back for unaccepted LBRS extras')
states={[6582]='available',[6583]='available',[6584]='available',[6570]='completed'}
p=G.Query(55,'pickup')
check(#p.rows==3 and p.rows[1].stop==p.rows[3].stop,'parallel skull pickups share one Emberstrife stop')
states={[6602]='completed'}; p=G.Query(55,'pickup')
check(#p.rows==0 and p.finished and not p.nextStep,'finished attunement has no spurious next pickup')
print('QuestOverlap guides: '..checks..' checks passed.')
