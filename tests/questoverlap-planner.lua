local T = ...
local Q, db, fixture = T.Q, T.db, T.fixture
local check, same = T.check, T.same
local plannerScripts, chat = {}, {}
CreateFrame=function() return {SetScript=function(_,k,v) plannerScripts[k]=v end} end
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) chat[#chat+1]=text end}
SlashCmdList={}
assert(loadfile('QuestOverlap/Planner.lua'))('QuestOverlap',Q)
local P=Q.Planner
same(P.records,nil,'planner performs no startup scan')
same(plannerScripts.OnUpdate,nil,'planner has no idle OnUpdate')
SlashCmdList.QUESTOVERLAP('zone')
check(chat[#chat]:find('Choose a zone',1,true),'empty destination prompts usage')
Q.ready=false
Q.plannerReady=false
SlashCmdList.QUESTOVERLAP('next')
check(chat[#chat]:find('finish loading',1,true),'planner waits for Questie')
Q.ready=true

local zoneNames={[10]='Lowlands',[20]='Highlands',[30]='Otherland',[40]='Dungeon', [50]='Coast', [60]='Another Coast'}
local zones={zoneIDs={LOWLANDS=10,HIGHLANDS=20,OTHERLAND=30,DUNGEON=40,COAST=50,OTHER_COAST=60},
    GetParentZoneId=function(_,area) if area==21 then return 20 end end,
    GetUiMapIdByAreaId=function() end, GetAreaIdByUiMapId=function() end,
    IsDungeonZone=function(area) return area==40 end}
Q.zoneDB=zones
local savedTracker=Q.tracker
Q.tracker={GetZoneNameByID=function(_,area) return zoneNames[area] or ('Area '..area) end}
T.setLevel(30); T.setRace(1); T.setCombat(false)
Q.compat=nil; Q.reputation=nil
local ids={}
local function quest(id,fields)
    T.quest(id,fields); ids[id]=true
end
local function npc(id,name,zone,faction,spawns)
    fixture.entities.Npc[id]={[1]=name,[9]=zone,[13]=faction or 'A',[7]=spawns}
end
npc(500001,'Lowland Giver',10)
npc(500002,'Highland Giver',21)
npc(500003,'Other Giver',30)
npc(500004,'Enemy Giver',30,'H')
quest(1100000,{name='Travel Orders',questLevel=28,zoneOrSort=10,startedBy={{500001}},nextQuestInChain=1100001})
quest(1100001,{name='A Stop Along the Way',questLevel=30,zoneOrSort=30,preQuestSingle={1100000},startedBy={{500003}}})
quest(1100002,{name='Destination Work',questLevel=31,zoneOrSort=21,preQuestSingle={1100001},startedBy={{500002}}})
quest(1100003,{name='Local Work',questLevel=30,zoneOrSort=20,startedBy={{500002}}})
quest(1100004,{name='Too Easy',questLevel=26,zoneOrSort=20})
quest(1100005,{name='Too Hard',questLevel=34,zoneOrSort=20})
quest(1100006,{name='In Progress',questLevel=33,zoneOrSort=20})
T.on[1100006]=true
quest(1100007,{name='Completed',questLevel=30,zoneOrSort=20})
T.completed[1100007]=true
quest(1100008,{name='Enemy Only',questLevel=30,requiredRaces=2,zoneOrSort=20})
quest(1100009,{name='Dungeon Quest',questLevel=30,zoneOrSort=40})
quest(1100010,{name='Delivery',questLevel=30,zoneOrSort=10,startedBy={{500001}},finishedBy={{500002}}})
quest(1100011,{name='Locked Start',questLevel=30,requiredLevel=40,zoneOrSort=20,startedBy={{500001}}})
quest(1100012,{name='Optional Breadcrumb',questLevel=30,zoneOrSort=10,startedBy={{500001}},breadcrumbForQuestId=1100003})
quest(1100013,{name='Wrong-faction Handoff',questLevel=30,zoneOrSort=10,startedBy={{500004}},nextQuestInChain=1100003})
quest(1100014,{name='Exclusive Sibling',questLevel=30,zoneOrSort=10,startedBy={{500001}},exclusiveTo={1100003}})
quest(1100015,{name='Group Sibling',questLevel=30,zoneOrSort=10,startedBy={{500001}},inGroupWith={1100003}})
quest(1100016,{name='Cycle A',questLevel=30,zoneOrSort=10,startedBy={{500001}},nextQuestInChain=1100017})
quest(1100017,{name='Cycle B',questLevel=30,zoneOrSort=30,startedBy={{500003}},nextQuestInChain=1100016,childQuests={1100003}})
quest(1100018,{name='Unknown Pickup',questLevel=30,zoneOrSort=20,startedBy={{599999}}})
quest(1100019,{name='Two Givers',questLevel=30,zoneOrSort=20,startedBy={{500001,500002,500004}}})
quest(1100020,{name='Repeatable',questLevel=30,zoneOrSort=20,specialFlags=1})
quest(1100021,{name='Outdoor Dungeon Category',questLevel=30,zoneOrSort=20})
db.IsRepeatable=function(id) return db.QueryQuestSingle(id,'specialFlags')==1 end
db.IsDungeonQuest=function(id) return id==1100021 end
db.IsRaidQuest=function() return false end
db.QuestPointers=ids
local zoneOnlyGet=db.QueryQuestSingle
local pickerReads=0
db.QueryQuestSingle=function(id,field)
    assert(field=='zoneOrSort','zone picker read unneeded quest metadata: '..field)
    pickerReads=pickerReads+1
    return zoneOnlyGet(id,field)
end
local picker=P.Query('zones','',30)
db.QueryQuestSingle=zoneOnlyGet
check(#picker.rows>=6 and pickerReads>0,'zone picker loads only zone categories')
same(P.records,nil,'zone picker does not build quest records')
same(P.previous,nil,'zone picker does not build chain graph')
local yields=0
P.Build(function() yields=yields+1 end)
check(yields>=22,'metadata build yields per quest')
same(P.Zone(21),20,'subzone canonicalized')
same(P.FindZones('highLANDs')[1],20,'case-insensitive destination')
same(P.FindZones('20')[1],20,'area ID selection')
same(#P.FindZones('Coast'),1,'exact name wins over partial')
same(#P.FindZones('land'),3,'ambiguous partial names preserved')
same(#P.FindZones('Does not exist'),0,'unknown zone')
P.names[900001],P.names[900002],P.names[900003],P.names[900004]='***On Map Dungeon','Unknown Zone','Unkown zones','Area 900004'
same(#P.FindZones('Dungeon'),1,'internal dungeon labels excluded without hiding real dungeons')
same(#P.FindZones('unknown'),0,'unknown zone labels excluded')
same(#P.FindZones('unkown'),0,'misspelled placeholder labels excluded')
same(#P.FindZones('900004'),0,'numeric search cannot expose unnamed areas')
P.names[900001],P.names[900002],P.names[900003],P.names[900004]=nil,nil,nil,nil
local ranked=P.Recommend(30)
same(P.previous,nil,'recommendations do not build chain graph')
local high
for _,row in ipairs(ranked) do if row.zone==20 then high=row end; check(row.zone~=40,'dungeons excluded') end
same(high.available,3,'available level-appropriate quests counted once')
same(high.active,1,'active unfinished quest counted')
same(high.total,4,'locked/completed/other-faction/repeatable/level-outliers excluded')
check(ranked[1].total >= ranked[#ranked].total,'recommendations ranked by quest total')
T.ready[1100006]=true
local after=P.Recommend(30)
for _,row in ipairs(after) do if row.zone==20 then same(row.active,0,'fresh live completion state per request') end end
T.ready[1100006]=nil
local overview, counts=P.ZoneQuests(20)
local overviewByID={}; for _,row in ipairs(overview) do overviewByID[row.id]=row end
same(overviewByID[1100007].status,'completed','zone history includes completed quests')
same(overviewByID[1100006].status,'active','zone overview includes active quests')
same(overviewByID[1100003].status,'available','zone overview includes available quests')
same(overviewByID[1100011].status,'future','zone overview includes higher-level locked quests')
same(overviewByID[1100008],nil,'zone history excludes incompatible faction')
check(overviewByID[1100004] and overviewByID[1100005],'zone overview includes all difficulty levels')
same(counts.completed,1,'completed total kept separate')
T.ready[1100006]=true
overview,counts=P.ZoneQuests(20)
same(counts.ready,1,'ready for turn-in distinguished from completed history')
same(counts.active,0,'ready quest not counted as unfinished active')
T.ready[1100006]=nil
check(P.LevelText(1100011):find('Quest level 30',1,true) and P.LevelText(1100011):find('Requires level 40',1,true),'difficulty and acceptance level are separate')
check(P.Acceptance(1100011,'future','',30):find('requires level 40 (you are 30)',1,true),'level lock explanation')
check(P.Acceptance(1100002,'future','prerequisite',30):find('prerequisite',1,true),'prerequisite lock explanation')
check(P.Acceptance(1100003,'available',nil,30):find('can accept now',1,true),'available acceptance explicit')
T.completed[1100008]=true
same(Q.PlannerStatus(1100008),nil,'completed opposing faction still excluded')
T.completed[1100008]=nil
T.setLevel(40)
overview=P.ZoneQuests(20)
for _,row in ipairs(overview) do
    if row.id==1100011 then same(row.status,'available','zone refresh unlocks quest at minimum acceptance level') end
end
T.setLevel(30)
T.on[1100003]=true
same(Q.PlannerStatus(1100003),'active','fresh zone status reflects acceptance')
T.on[1100003]=nil; T.completed[1100003]=true
same(Q.PlannerStatus(1100003),'completed','fresh zone status reflects turn-in')
T.completed[1100003]=nil
local function inbound()
    local rows=P.Inbound(20)
    local found={}; for _,row in ipairs(rows) do found[row.id]=row end
    return found,rows
end
local found=inbound()
check(found[1100000],'multi-zone chain start included')
same(found[1100000].route.destination,1100002,'chain reaches destination quest')
same(found[1100000].route.hops,2,'chain step count')
local rewardZones={{zone=10},{zone=20}}
P.RewardPlans(rewardZones)
local rewardIDs={}; for _,id in ipairs(rewardZones[1].rewardPlan.ids) do rewardIDs[id]=true end
check(rewardIDs[1100000] and rewardIDs[1100010],'reward plan includes currently available local roots')
check(not rewardIDs[1100001] and not rewardIDs[1100002],'reward plan excludes rewards in other zones')
local highIDs={}; for _,id in ipairs(rewardZones[2].rewardPlan.ids) do highIDs[id]=true end
check(highIDs[1100004] and highIDs[1100005],'reward starts include all available levels, not just recommendation range')
check(highIDs[1100006] and not highIDs[1100007] and not highIDs[1100008],'active rewards included while completed and incompatible quests excluded')
check(not highIDs[1100020] and not highIDs[1100021],'repeatable and dungeon rewards excluded')
check(not rewardIDs[1100012] and not rewardIDs[1100014],'optional breadcrumb and exclusive reward omitted')
same(found[1100000].detour.count,1,'detour counts destination descendants only')
same(found[1100010].detour.count,1,'direct delivery includes pickup itself once')
same(found[1100000].groups[1].zone,10,'pickup group keeps canonical zone without coordinates')
same(found[1100000].groups[1].giver,'Lowland Giver','pickup group keeps structured giver')
local rewardReads=0
Q.Rewards={Read=function(id,refresh)
    check(not refresh,'detour never requests client reward reads')
    rewardReads=rewardReads+1
    return {items={{name='Known sword'}},choices={{name='Known shield'}},reputation={},xp=500}
end}
P.records[1100001].minimum=35
local summary=P.Detour(1100000,20)
same(summary.minimum,35,'detour level includes intermediate quests outside destination')
same(rewardReads,1,'reward highlights only read relevant destination steps')
check(summary.rewards[1]:find('Destination Work - Item: Known sword',1,true),'reward example identifies owning quest')
check(summary.rewards[2]:find('Choice: Known shield',1,true),'reward examples distinguish choices')
Q.Rewards.values={[1100002]={items={{name='Newly cached reward'}},choices={},reputation={}}}
Q.Rewards.Read=function() error('cached summary must not load rewards') end
P.DetourRewards(summary,nil,true)
check(summary.rewards[1]:find('Newly cached reward',1,true),'returning from chain can show newly cached item without requests')
P.records[1100001].minimum=1
Q.Rewards=nil
same(P.Detour(1100016,20).count,1,'cyclic detour counts unique destination quests')
check(found[1100010],'direct outside delivery included')
same(found[1100010].route.reason,'turn-in','turn-in evidence')
check(found[1100012],'optional breadcrumb included')
check(found[1100016] and found[1100017],'cyclic graph terminates and retains inbound entry points')
same(found[1100001],nil,'locked later pickup not falsely available')
same(found[1100003],nil,'local-only pickup omitted')
same(found[1100008],nil,'wrong faction omitted')
same(found[1100011],nil,'level-locked pickup omitted')
same(found[1100013],nil,'opposing giver omitted')
same(found[1100014],nil,'exclusive relations are not chain edges')
same(found[1100015],nil,'group siblings are not chain edges')
same(found[1100018],nil,'unknown pickup location not invented')
same(#found[1100019].pickups,1,'outside friendly giver selected despite local alternative')
local chain=P.Chain(1100000)
same(#chain,3,'outside starter exposes its full known three-step chain')
same(chain[2].from,1100000,'chain shows predecessor')
same(chain[3].id,1100002,'chain reaches destination quest')
same(chain[3].prerequisites[1].id,1100001,'chain exposes prerequisite instead of implying automatic unlock')
check(chain[3].status=='future','chain retains locked future steps')
same(#P.Chain(1100014),1,'exclusive alternatives are not fabricated follow-up edges')
local cycleChain=P.Chain(1100016)
check(#cycleChain<=3 and #cycleChain>0,'chain traversal terminates on cycles')
local crumbChain=P.Chain(1100012)
check(crumbChain[1].optional,'breadcrumb explicitly labeled optional')
same(P.Query('chain','1100000',30).kind,'chain','chain preview is an on-demand cached query kind')
T.completed[1100000]=true
same(#P.Chain(1100000),2,'completed starter omitted while remaining follow-ups stay visible')
found=inbound()
same(found[1100000],nil,'completed chain root omitted')
check(found[1100001],'currently available later chain step offered')
T.completed[1100000]=nil
T.on[1100000]=true
found=inbound()
same(found[1100000],nil,'already accepted not offered for pickup')
T.on[1100000]=nil

-- Physical objectives are evidence only when the objective has no known outside
-- alternative; ubiquitous drops must not manufacture cross-zone travel quests.
npc(500005,'Target Mob',20,'', {[21]={{1,2}}})
npc(500006,'Roaming Mob',20,'', {[20]={{1,2}},[30]={{2,3}}})
quest(1100022,{name='Only Target Mob',questLevel=30,zoneOrSort=10,startedBy={{500001}},objectives={{{500005}}}})
quest(1100023,{name='Roaming Mob Quest',questLevel=30,zoneOrSort=10,startedBy={{500001}},objectives={{{500006}}}})
fixture.entities.Item[500007]={[1]='Target Drop',[2]={500005}}
fixture.entities.Item[500008]={[1]='Common Drop',[2]={500005,500006}}
quest(1100024,{name='Target Drop Quest',questLevel=30,zoneOrSort=10,startedBy={{500001}},objectives={nil,nil,{{500007}}}})
quest(1100025,{name='Common Drop Quest',questLevel=30,zoneOrSort=10,startedBy={{500001}},objectives={nil,nil,{{500008}}}})
P.records=nil; P.Build()
same(P.Destination(1100022,20),'objective','required kill location detected')
same(P.Destination(1100023,20),nil,'multi-zone mob is not a required trip')
same(P.Destination(1100024,20),'item objective','required drop location detected')
same(P.Destination(1100025,20),nil,'generic drops do not create inbound quests')
quest(1100026,{name='Two Requirements',questLevel=40,zoneOrSort=20,preQuestGroup={-1100000,1100003}})
quest(1100027,{name='Enemy Chain Branch',questLevel=40,requiredRaces=2,zoneOrSort=20,preQuestSingle={1100000}})
P.records=nil; P.Build()
chain=P.Chain(1100000)
local groupNode,enemyNode
for _,row in ipairs(chain) do if row.id==1100026 then groupNode=row end; if row.id==1100027 then enemyNode=row end end
check(groupNode and not groupNode.requiresAny and #groupNode.prerequisites==2,'group gate lists both prerequisite requirements')
check(groupNode.prerequisites[1].exact,'Forever negative group entry means exact completion, not active quest')
same(enemyNode,nil,'opposing faction follow-up excluded')

local function drain()
    local frames=0
    while plannerScripts.OnUpdate do
        plannerScripts.OnUpdate(); frames=frames+1
        assert(frames<10000,'planner never stops')
    end
    return frames
end
chat={}
SlashCmdList.QUESTOVERLAP('next')
check(plannerScripts.OnUpdate,'command schedules bounded work')
check(drain()>=1,'planner request completes through bounded worker')
same(plannerScripts.OnUpdate,nil,'command stops idle frame work')
local clock=debugprofilestop
local elapsed=0
debugprofilestop=function() elapsed=elapsed+0.8; return elapsed end
P.Request('next','',function() end,'budget')
check(drain()>1,'time budget still splits work across frames without the 25-operation cap')
debugprofilestop=clock
local joined=table.concat(chat,'\n')
check(joined:find('Recommended:',1,true),'recommendation printed')
check(joined:find('27-33',1,true),'level range explained')
chat={}; SlashCmdList.QUESTOVERLAP('zone Highlands'); drain()
joined=table.concat(chat,'\n')
check(joined:find('Travel Orders',1,true),'cross-zone pickup printed')
check(joined:find('Lowland Giver - Lowlands',1,true),'pickup NPC and zone printed')
check(joined:find('/qo more',1,true),'long results paginated')
SlashCmdList.QUESTOVERLAP('more')
check(table.concat(chat,'\n'):find('Results 6-',1,true),'next page shows remaining results')
chat={}; SlashCmdList.QUESTOVERLAP('zone land'); drain()
check(table.concat(chat,'\n'):find('Several zones match',1,true),'ambiguous destination not silently chosen')
chat={}; SlashCmdList.QUESTOVERLAP('zone missing'); drain()
check(table.concat(chat,'\n'):find('No known zone',1,true),'unknown destination explained')
T.setCombat(true); SlashCmdList.QUESTOVERLAP('next')
same(plannerScripts.OnUpdate,nil,'combat command does no scan')
T.setCombat(false); SlashCmdList.QUESTOVERLAP('next'); T.setCombat(true); drain()
check(chat[#chat]:find('stopped for combat',1,true),'running command stops for combat')
T.setCombat(false)
P.records=nil
SlashCmdList.QUESTOVERLAP('next'); plannerScripts.OnUpdate()
SlashCmdList.QUESTOVERLAP('zone Highlands'); drain()
check(P.records and P.records[1100025],'replacement request completes metadata build')

-- UI and chat share a bounded worker, but callbacks do not emit chat results.
local uiOwner, otherOwner={},{}
local uiResult, uiError
local chatCount=#chat
P.Request('next','',function(data,err) uiResult,uiError=data,err end,uiOwner)
drain()
check(uiResult and uiResult.kind=='next' and #uiResult.rows>0,'UI receives structured recommendations')
same(uiError,nil,'successful UI request has no error')
same(#chat,chatCount,'UI request produces no chat spam')
P.Request('zones','',function(data) uiResult=data end,uiOwner); drain()
check(uiResult.kind=='zones' and #uiResult.rows>=6,'UI can request all zone choices')
P.Request('zone','20',function(data) uiResult=data end,uiOwner); drain()
check(uiResult.kind=='zone' and uiResult.zone==20 and #uiResult.rows>0,'UI receives selected-zone pickups')
check(#uiResult.quests>0 and uiResult.counts.completed==1 and uiResult.level==30,'UI receives status overview and player level')
local callbacks=0
P.Request('next','',function() callbacks=callbacks+1 end,uiOwner)
P.Cancel(otherOwner)
check(plannerScripts.OnUpdate~=nil,'one owner cannot cancel another request')
P.Cancel(uiOwner)
same(plannerScripts.OnUpdate,nil,'closing UI removes planner OnUpdate')
same(callbacks,0,'cancelled request cannot publish stale results')
P.Request('next','',function(_,err) uiError=err end,uiOwner)
P.Request('zones','',function(data) uiResult=data end,otherOwner)
check(uiError:find('Replaced',1,true),'replaced UI notified to clear busy state')
drain()
check(uiResult.kind=='zones','replacement request wins')
local nested
P.Request('zones','',function()
    P.Request('next','',function(data) nested=data end,uiOwner)
end,uiOwner)
drain()
check(nested and nested.kind=='next','callback can start a query without losing its worker')

local cachedResult, refreshedResult
P.Request('zone','20',function(data) cachedResult=data end,uiOwner,true); drain()
T.completed[1100003]=true
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true)
same(refreshedResult,cachedResult,'session cache retains suggestions after quest changes')
same(plannerScripts.OnUpdate,nil,'cached page starts no worker')
T.setCombat(true)
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true)
same(refreshedResult,cachedResult,'cached pages remain usable during combat')
T.setCombat(false)
P.InvalidateCache()
same(P.Cached('zone','20'),nil,'manual refresh invalidates snapshots')
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true); drain()
check(refreshedResult~=cachedResult and refreshedResult.counts.completed==2,'manual refresh reads changed quest state')
P.InvalidateCache(31)
same(P.Cached('zone','20'),nil,'level event invalidates snapshots before native level updates')
P.Request('next','',function(data) refreshedResult=data end,uiOwner,true); drain()
same(refreshedResult.level,31,'early level event uses new level')
T.setLevel(32)
same(P.Cached('next',''),nil,'native level increase also invalidates cache')
T.completed[1100003]=nil; T.setLevel(30); P.InvalidateCache(30)

-- Quest events refresh only requested snapshots; static indexes and the zone
-- picker survive. Recommendation ordering stays fixed for the current level.
local beforeIndex=P.byDestination
P.Request('zone','20',function(data) cachedResult=data end,uiOwner,true); drain()
local cachedPicker
P.Request('zones','',function(data) cachedPicker=data end,uiOwner,true); drain()
local cachedRanking
P.Request('next','',function(data) cachedRanking=data end,uiOwner,true); drain()
T.completed[1100003]=true
P.MarkStatesDirty()
same(plannerScripts.OnUpdate,nil,'quest event alone performs no background scans')
same(P.Cached('zone','20'),nil,'quest changes invalidate live zone status')
same(P.Cached('zones',''),cachedPicker,'quest changes preserve zone picker cache')
T.setCombat(true)
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true)
same(refreshedResult,cachedResult,'dirty snapshots remain readable in combat without scanning')
same(plannerScripts.OnUpdate,nil,'combat access starts no dirty-state worker')
T.setCombat(false)
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true); drain()
same(refreshedResult.counts.completed,2,'event refresh updates completed total')
same(P.byDestination,beforeIndex,'event refresh reuses static destination index')
P.Request('next','',function(data) refreshedResult=data end,uiOwner,true); drain()
for i,row in ipairs(cachedRanking.rows) do same(refreshedResult.rows[i].zone,row.zone,'quest changes preserve recommendation order') end
for _,row in ipairs(refreshedResult.rows) do
    if row.zone==20 then same(row.available,2,'recommendation counts update without reranking') end
end
T.completed[1100000]=true
P.MarkStatesDirty()
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true)
P.MarkStatesDirty() -- State changes while a finite query is pending.
drain()
same(P.Cached('zone','20'),refreshedResult,'pending worker publishes only current state revision')
local liveIDs={}; for _,row in ipairs(refreshedResult.rows) do liveIDs[row.id]=true end
check(not liveIDs[1100000] and liveIDs[1100001],'turn-in removes starter and reveals eligible later pickup')
T.completed[1100000],T.completed[1100003]=nil,nil
local savedRecommend=P.Recommend
P.Recommend=function() return {} end
P.MarkStatesDirty()
P.Request('next','',function(data) refreshedResult=data end,uiOwner,true); drain()
local retained
for _,row in ipairs(refreshedResult.rows) do if row.zone==20 then retained=row end end
check(retained and retained.total==0,'session keeps a zone after its ranking-range quests run out')
local retainedIDs={}; for _,id in ipairs(retained.rewardPlan.ids) do retainedIDs[id]=true end
check(retainedIDs[1100004] and retainedIDs[1100005],'retained zone still estimates available starts outside ranking range')
P.Recommend=savedRecommend
P.MarkStatesDirty()
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true); drain()
check(refreshedResult.counts.completed==1,'subsequent event refresh does not retain stale completion counts')
local unchangedResult=refreshedResult
P.MarkStatesDirty()
P.Request('zone','20',function(data) refreshedResult=data end,uiOwner,true); drain()
same(refreshedResult,unchangedResult,'unchanged query reuses snapshot identity to suppress redraws')
same(P.Cached('zone','20'),unchangedResult,'unchanged snapshot acknowledges the new revision')

-- The pin uses raw spawn coordinates with their own map, never parent-zone
-- coordinates; unknown positions and opposing-faction givers are not invented.
zones.GetUiMapIdByAreaId=function(_,area) return area+1000 end
fixture.entities.Npc[500001][7]={[10]={{-1,-1},{44,55}}}
local _,pickupLocations=P.Pickups(1100019,20)
same(#pickupLocations,1,'only known friendly outside pickup mapped')
same(pickupLocations[1].map,1010,'pickup uses source AreaTable to UiMap mapping')
same(pickupLocations[1].x,44,'invalid spawn skipped in favor of valid coordinate')
local originalStarts=fixture.entities.Quest[1100019][T.keys.Quest.startedBy]
fixture.entities.Quest[1100019][T.keys.Quest.startedBy]={{500001,500002,500003,500004}}
local otherName,otherSpawns=fixture.entities.Npc[500003][1],fixture.entities.Npc[500003][7]
fixture.entities.Npc[500003][1]='A first alphabetically'
fixture.entities.Npc[500003][7]={[30]={{33,44}}}
local multiSources,multiLocations,multiGroups=P.Pickups(1100019,20)
same(#multiSources,2,'multiple friendly outside sources retained on one quest')
same(multiGroups[1].zone,10,'pickup grouping sorts by zone before giver name')
same(multiLocations[1].area,10,'first map click matches the primary pickup group')
fixture.entities.Quest[1100019][T.keys.Quest.startedBy]=originalStarts
fixture.entities.Npc[500003][1],fixture.entities.Npc[500003][7]=otherName,otherSpawns
local _,unknownLocations=P.Pickups(1100018,20)
same(#unknownLocations,0,'unknown pickup coordinates remain unmapped')
local draws,removals,opened={}, {}, nil
local fakeMap={DrawManualIcon=function(_,data,area,x,y,scope)
    draws[#draws+1]={data=data,area=area,x=x,y=y,scope=scope}; return {} end,
    UnloadManualFrames=function(_,id,scope) removals[#removals+1]={id=id,scope=scope} end}
local oldLoader,oldCompat=QuestieLoader,Q.compat
QuestieLoader={ImportModule=function(_,name) if name=='QuestieMap' then return fakeMap end end}
Q.compat={OpenWorldMap=function(map) opened=map; return true end}
check(P.ShowPickup(1100019,pickupLocations[1]),'pickup map opens and pin draws')
same(opened,1010,'safe Forever map adapter receives source map')
same(draws[1].area,10,'pin coordinates stay in original source area')
same(draws[1].scope,'QuestOverlap','pin is isolated from Questie manual search markers')
check(draws[1].data.ManualTooltipData.disableShiftToRemove,'scoped pin uses explicit clear button')
check(P.ShowPickup(1100019,pickupLocations[1]),'repeated pin replaces previous pin')
same(#removals,1,'old owned pin removed before drawing replacement')
same(removals[1].scope,'QuestOverlap','cleanup never removes unrelated pins')
T.setCombat(true)
same(P.ShowPickup(1100019,pickupLocations[1]),false,'map action blocked in combat')
same(#draws,2,'combat draws no pin')
T.setCombat(false)
check(P.ClearMapPin(),'owned pin can be cleared')
same(P.ShowPickup(1100019,nil),false,'missing location cannot open arbitrary map')
QuestieLoader,Q.compat=oldLoader,oldCompat

-- Load the installed Forever zone mappings, including its override tables.
local realZones={private={}}
local provider={Enum={}}
assert(load(fixture.zoneSources.enums))('QuestieDB',provider)
realZones.zoneIDs=provider.Enum.zoneIDs
local zoneEnv=setmetatable({QuestieLoader={ImportModule=function(_,name)
    if name=='ZoneDB' then return realZones end
    return {Current=1,Wotlk=3,Cata=4}
end}}, {__index=_G})
for name,source in pairs(fixture.zoneSources) do
    if name~='enums' then assert(load(source,name,'t',zoneEnv))() end
end
local maps={}
for _,key in ipairs({'areaIdToUiMapId','uiMapIdToAreaId','subZoneToParentZone'}) do
    maps[key]=assert(load(realZones.private[key]))()
    for k,v in pairs(assert(load(realZones.private[key..'Override']))()) do maps[key][k]=v end
end
realZones.GetParentZoneId=function(_,area) return maps.subZoneToParentZone[area] end
realZones.GetUiMapIdByAreaId=function(_,area) return maps.areaIdToUiMapId[area] end
realZones.GetAreaIdByUiMapId=function(_,map) return maps.uiMapIdToAreaId[map] end
realZones.IsDungeonZone=function(area) return realZones.private.dungeons[area]~=nil end
realZones.GetDungeons=function() return realZones.private.dungeons end
local localization={}
local localizationEnv={QuestieLoader={ImportModule=function(_,name)
    if name=='l10n' then return localization end
    return {Current=1,Cata=4}
end}}
assert(load(fixture.localizationSource,'installed localization','t',localizationEnv))()
local previousLoader=QuestieLoader
QuestieLoader=localizationEnv.QuestieLoader
Q.zoneDB=realZones
Q.tracker={GetZoneNameByID=function(_,area)
    return ({[16591]='Riverglades',[405]='Desolace',[33]='Stranglethorn Vale'})[area]
        or savedTracker:GetZoneNameByID(area)
end}
local areaNameReads=0
if fixture.zoneNameSource then
    -- Exercise the installed naming API with the removed tracker API absent.
    -- No client name is supplied, so Questie's real localized lookup is used.
    setmetatable(localization,{__call=function(_,value) return value end})
    realZones.GetLocalizedDungeonName=function(_,area)
        local dungeon=realZones.private.dungeons[area]; return dungeon and dungeon[1]
    end
    local nameEnv=setmetatable({ZoneDB=realZones,l10n=localization,
        C_Map={GetAreaInfo=function() areaNameReads=areaNameReads+1 end}}, {__index=_G})
    assert(load(fixture.zoneNameSource,'installed zone names','t',nameEnv))()
    Q.tracker={}
end
db.QuestPointers={}
for id in pairs(fixture.entities.Quest) do if id<1000000 then db.QuestPointers[id]=true end end
P.records=nil; P.Build()
QuestieLoader=previousLoader
same(P.zoneGroups[16591],1,'Forever Riverglades grouped under Eastern Kingdoms')
same(P.zoneGroups[405],2,'Desolace grouped under Kalimdor')
same(P.zoneGroups[16842],1,'Forever dungeon inherits its entrance continent')
same(P.groupNames[8],'Zephras Isle','Forever-exclusive continent retained from provider')
same(P.Zone(17847),16591,'Forever Twilight Hollow folds into Riverglades')
same(P.Zone(16723),16591,'Forever Sunnyglade canonical map fallback')
check(P.names[16591],'Riverglades available for selection')
if fixture.zoneNameSource then
    for area,name in pairs({[616]='Mount Hyjal',[139]='Eastern Plaguelands',[618]='Winterspring',[4]='Blasted Lands',[28]='Western Plaguelands'}) do
        same(P.names[area],name,'screenshot zone has its real name: '..area)
    end
    same(P.FindZones('Winterspring')[1],618,'zone picker search works with current naming API')
    local beforeNames=areaNameReads
    P.BuildZones()
    same(areaNameReads,beforeNames,'revisiting zones reuses the existing name cache')
    check(Q.Giver(4182):find('Burning Steppes',1,true),'quest giver label uses current zone provider')
end
same(P.FindZones('16591')[1],16591,'Riverglades AreaTable ID, not UiMap ID')
same(P.FindZones('Riverglades')[1],16591,'Riverglades name selection')
same(P.FindZones('stv')[1],33,'STV shorthand uses provider zone IDs')
T.setLevel(40)
local realRows=P.Inbound(16591)
print('Riverglades available outside pickups at simulated Alliance level 40: '..#realRows)
for i=1,math.min(6,#realRows) do
    local row=realRows[i]
    print('  '..row.id..' '..P.records[row.id].name..' -> '..row.route.destination..' ('..row.route.reason..') | '..row.pickups[1])
end
check(#realRows>0,'installed Forever data yields real Riverglades inbound pickups')
local byID={}; for _,row in ipairs(realRows) do byID[row.id]=row end
check(byID[93443] and byID[93443].pickups[1]:find('Stranglethorn Vale',1,true),'actual Riverglades pickup in STV')
check(byID[94841] and byID[94841].pickups[1]:find('Desolace',1,true),'actual Riverglades pickup in Desolace')
check(#byID[93443].locations>0 and #byID[94841].locations>0,'actual STV and Desolace item starters have mappable locations')
local realRecommendations=P.Recommend(40)
check(#realRecommendations>0,'installed data yields real zone recommendations')
local realOverview,realCounts=P.ZoneQuests(16591)
check(#realOverview>0 and realCounts.available>0,'installed Riverglades data yields status overview')
local realLocked=false
for _,row in ipairs(realOverview) do
    if row.status=='future' then realLocked=true end
end
check(realLocked,'installed Riverglades overview includes locked future quests')
-- Reward-only traversal: two starters share a local follow-up after an outside
-- step. A cycle and alternative branch must not inflate or hang the estimate.
do
    local saved={records=P.records,byZone=P.byZone,previous=P.previous,following=P.following,
        status=Q.PlannerStatus,db=Q.db,zones=Q.zoneDB,rewards=Q.Rewards}
    local statuses={[1]='available',[2]='available',[3]='future',[4]='future',
        [5]='active',[6]='completed',[7]='future',[8]='future',[9]='future',[10]='future',
        [11]='future',[12]='future',[13]='active'}
    P.records={}
    for id in pairs(statuses) do P.records[id]={zone=id==3 and 20 or id==13 and 30 or 10,minimum=id==3 and 45 or 10} end
    P.byZone={[10]={1,2,4,5,6,7,8,9,10,11,12},[30]={13}}
    P.previous={}
    P.following={[1]={3,5,7,9,11},[2]={3},[3]={4},[4]={1},[5]={6},[6]={10},[7]={8},[11]={12}}
    for parent,children in pairs(P.following) do
        for _,child in ipairs(children) do P.previous[child]=P.previous[child] or {}; table.insert(P.previous[child],parent) end
    end
    Q.PlannerStatus=function(id) return statuses[id], 'prerequisite' end
    Q.db={QueryQuestSingle=function(id,field) if id==7 and field=='exclusiveTo' then return {99} end
        if id==9 and field=='breadcrumbForQuestId' then return 4 end end,
        IsRepeatable=function(id) return id==11 end}
    Q.zoneDB={IsDungeonZone=function() return false end}
    local reads,ticks={},0
    Q.Rewards={Read=function(id) reads[#reads+1]=id end}
    local rewardRows={{zone=10},{zone=30}}
    P.records[1].level=44; P.records[2].level=-1; P.records[4].level=50
    P.records[3].level=60; P.records[7].level=70 -- Outside and excluded quests must not widen the range.
    P.RewardPlans(rewardRows,function() ticks=ticks+1; assert(ticks<200,'reward traversal must terminate') end,45)
    local plan=rewardRows[1].rewardPlan
    same(table.concat(plan.ids,','),'1,2,4,5,10','local totals deduplicate chains and include remaining active rewards')
    same(plan.starts,2,'both available starters count once')
    check(plan.levelLow==44 and plan.levelHigh==50,'quest-level range uses only included local quests')
    same(plan.future,2,'only local unaccepted descendants add future rewards')
    same(plan.minimum,45,'outside intermediate level gate is visible')
    same(plan.omitted,3,'optional and mutually exclusive branch descendants are omitted')
    same(#reads,6,'static reward reads only touch included unique local quests')
    same(#rewardRows[2].rewardPlan.ids,1,'active-only zone includes its outstanding reward')
    same(rewardRows[2].rewardPlan.levelLow,nil,'missing quest levels stay unknown')
    same(plan.stages[4],2,'later sequential quest is placed after its outside prerequisite')
    same(plan.active,1,'in-log total is part of currently obtainable plan')
    P.RewardPlans(rewardRows,nil,40)
    check(rewardRows[1].rewardPlan.levelLow==40 and rewardRows[1].rewardPlan.levelHigh==44,'scaling quests use current level and blocked follow-ups leave the range')
    local low={}; for _,id in ipairs(rewardRows[1].rewardPlan.ids) do low[id]=true end
    check(not low[4] and low[1] and low[5],'high-level intermediate blocks all descendant rewards at current level')
    local originalGet=Q.db.QueryQuestSingle
    statuses[14],statuses[15],statuses[16],statuses[17]='future','future','future','future'
    for _,id in ipairs({14,15,16,17}) do P.records[id]={zone=10,minimum=10}; P.previous[id]={1}; table.insert(P.following[1],id) end
    Q.db.QueryQuestSingle=function(id,field)
        if id==14 and field=='preQuestGroup' then return {1,999} end
        if id==15 and field=='preQuestGroup' then return {1,2} end
        if id==16 and field=='parentQuest' then return 5 end
        if id==17 and field=='parentQuest' then return 6 end
        return originalGet(id,field)
    end
    P.RewardPlans(rewardRows,nil,45)
    local grouped={}; for _,id in ipairs(rewardRows[1].rewardPlan.ids) do grouped[id]=true end
    check(not grouped[14] and grouped[15],'all grouped prerequisites must be completed or attainable in this plan')
    same(rewardRows[1].rewardPlan.stages[15],1,'grouped follow-up waits for its prerequisites to finish')
    check(grouped[16] and not grouped[17],'active-parent child allowed but already completed parent cannot unlock child')
    same(rewardRows[1].rewardPlan.stages[16],0,'child requiring active parent can share concurrent kills')
    Q.PlannerStatus=function(id) return statuses[id], id==15 and 'reputation' or 'prerequisite' end
    P.RewardPlans(rewardRows,nil,45)
    local gated={}; for _,id in ipairs(rewardRows[1].rewardPlan.ids) do gated[id]=true end
    check(not gated[15],'non-quest requirement locks excluded rather than shown as future rewards')
    P.records,P.byZone,P.previous,P.following=saved.records,saved.byZone,saved.previous,saved.following
    Q.PlannerStatus,Q.db,Q.zoneDB,Q.Rewards=saved.status,saved.db,saved.zones,saved.rewards
end
