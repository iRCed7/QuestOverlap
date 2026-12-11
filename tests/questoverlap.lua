-- Run after questoverlap-fixtures.cjs. Executes the installed Questie's own
-- GetQuest and eligibility functions, with synthetic live client state.
local fixture = dofile('.tool-cache/questoverlap/installed.lua')
local Q, count = {}, 0
local function check(value, label)
    assert(value, label)
    count = count + 1
end
local function same(actual, expected, label)
    check(actual == expected, label .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual))
end
local function copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}; for k,v in pairs(t) do out[k] = copy(v) end; return out
end
local level, race, class, combat, instance = 10, 1, 1, false, false
local on, ready, native, completed = {}, {}, {}, {}
local secret = {}
local secretTable = setmetatable({}, {__index=function() error('secret table accessed') end})
issecretvalue = function(v) return rawequal(v, secret) end
issecrettable = function(v) return rawequal(v, secretTable) end
UnitLevel = function() return level end
UnitFactionGroup = function() return race == 2 and 'Horde' or 'Alliance' end
InCombatLockdown = function() return combat end
IsInInstance = function() return instance end
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
    IsOnQuest = function(id) return on[id] == true end,
    ReadyForTurnIn = function(id) return ready[id] == true end,
    GetQuestObjectives = function(id) return native[id] end,
}
Questie = {IsForever=true, Debug=function() end, db={char={complete=completed,hidden={}}, global={unavailableQuestsDeterminedByTalking={test={}}}}}
local db = {activeChildQuests={}, autoBlacklist={}, raceKeys={ALL_ALLIANCE=1,ALL_HORDE=2}}
local keys = {}
for entity,source in pairs(fixture.metaSources) do keys[entity] = assert(load(source))().keys end
local function get(entity, id, field)
    local row = fixture.entities[entity][id]
    if not row then return nil end
    local value = row[keys[entity][field]]
    if entity == 'Quest' and (field=='startedBy' or field=='finishedBy' or field=='objectives') then return copy(value or {}) end
    return copy(value)
end
db.QueryQuestSingle = function(id,field) return get('Quest',id,field) end
db.QueryNPCSingle = function(id,field) return get('Npc',id,field) end
db.QueryItemSingle = function(id,field) return get('Item',id,field) end
db.QueryObjectSingle = function(id,field) return get('Object',id,field) end
db.questKeys = keys.Quest
db.QueryQuest = function(id)
    if not fixture.entities.Quest[id] then return nil end
    local row = {}; for k,i in pairs(keys.Quest) do row[i] = get('Quest',id,k) end; return row
end
local installedCount = 0
db.QuestPointers = {}; for id in pairs(fixture.entities.Quest) do db.QuestPointers[id] = true; installedCount = installedCount + 1 end
db.itemObjectiveFirst = {[92682]=true,[97277]=true,[97485]=true}
db.killCreditObjectiveFirst = {[94489]=true,[98386]=true}
db.objectObjectiveFirst = {[95885]=true}
db.spellObjectiveFirst, db.eventObjectiveFirst = {}, {}
local player = {
    HasRequiredRace=function(mask) return not mask or mask == 0 or mask % (race * 2) >= race end,
    HasRequiredClass=function(mask) return not mask or mask == 0 or mask % (class * 2) >= class end,
}
local corrections, blacklist = {hiddenQuests={}}, {HIDE_ON_MAP=99,AQWarEffortQuests={},InvasionQuests={},WotlkInvasionQuests={}}
local tracker = {GetZoneNameByID=function(_,id) return 'Area ' .. id end}
local activeQuests = {GetAll=function() return on end, Get=function(id) return on[id] end}
local env = setmetatable({QuestieDB=db, QuestiePlayer=player, QuestieCorrections=corrections,
    QuestieQuestBlacklist=blacklist, QuestieCorrectionshiddenQuests=corrections.hiddenQuests,
    ActiveQuests=activeQuests, tinsert=table.insert, serverName='test',
    checkRace=setmetatable({}, {__index=function(_,mask) return player.HasRequiredRace(mask) end}),
    checkClass=setmetatable({}, {__index=function(_,mask) return player.HasRequiredClass(mask) end}),
    l10n=function(s) return s end, Expansions={Current=1,Era=1,Tbc=2}, ContentPhases={IsInvasionActive={[1]=false},IsInvasionActiveForCurrentFlavor=function() return false end},
    QuestieEvent={IsEventQuest=function() return false end},
    QuestieProfessions={HasProfessionAndSkillLevel=function() return false,false end, HasProfessionAndRankLevel=function() return false,false,false end, HasSpecialization=function() return false end},
    QuestieReputation={HasFactionAndReputationLevel=function() return true,true,true,true end},
    QuestieCompat={IsSpellKnown=function() return false end}, DailyQuests={ShouldBeHidden=function() return false end},
    _QuestieDB={questCache={},CheckAchievementRequirements=function() return true end},
    QuestieLib={GetEffectiveQuestLevel=function(id) return get('Quest',id,'questLevel'),get('Quest',id,'requiredLevel') end},
    bitband=function(a,b) return a & b end,
    _GetIconScale=function() return 1 end,
    _QuestieQuest={objectiveSpawnListCallTable=setmetatable({}, {__index=function() return function() return {} end end})},
}, {__index=_G})
assert(load(fixture.states,'states','t',env))()
for name,source in pairs(fixture.functions) do assert(load(source,name,'t',env))() end
assert(loadfile('QuestOverlap/Core.lua'))('QuestOverlap',Q)
Q.Bind(db,player,corrections,blacklist,tracker)
-- A small acceptance/readiness probe ignores progress, ordering, and collapsed
-- headers. It must never read the quest database or restricted values.
local logged={[801]={},[802]={}}
Q.activeQuests={GetAll=function() return logged end}
on[801],on[802]=true,true
local signature=Q.QuestLogSignature()
same(signature,'801:active;802:active','log signature includes known accepted quest IDs')
logged={[802]={},[801]={}}
same(Q.QuestLogSignature(),signature,'acceptance registry ordering does not trigger refresh')
native[801]={{numFulfilled=3,numRequired=10}}
same(Q.QuestLogSignature(),signature,'objective count progress does not alter planner status signature')
ready[801]=true
same(Q.QuestLogSignature(),'801:ready;802:active','ready-to-turn-in transition detected')
on[801]=false
same(Q.QuestLogSignature(),'802:active','removed quest ignored before Questie registry catches up')
local savedReady=C_QuestLog.ReadyForTurnIn
C_QuestLog.ReadyForTurnIn=function() return secret end
same(Q.QuestLogSignature(),nil,'restricted readiness does not fabricate a change')
C_QuestLog.ReadyForTurnIn=savedReady
logged=secretTable
same(Q.QuestLogSignature(),nil,'restricted acceptance table is not accessed')
logged={}; for id=1,129 do logged[id]={} end
same(Q.QuestLogSignature(),nil,'unexpectedly oversized registry is bounded')
Q.activeQuests=nil
on[801],on[802],ready[801],native[801]=nil,nil,nil,nil
local function quest(id,fields)
    local row = {[1]='Test quest '..id,[4]=1,[5]=10,[2]={},[3]={},[10]={}}
    for field,value in pairs(fields or {}) do row[keys.Quest[field]]=value end
    fixture.entities.Quest[id]=row
    env._QuestieDB.questCache[id]=nil
    return row
end
quest(1000000,{objectives={{{100}},nil,{{200}}},startedBy={{300}}})
fixture.entities.Item[200]={[1]='Quest fang',[2]={100}}
fixture.entities.Npc[300]={[1]='Friendly giver',[9]=123,[13]='A'}
Q.IndexQuest(1000000)
same(Q.Status(1000000),'available','available quest')
same(#Q.Rows(100),1,'kill/drop deduplicated')
same(Q.Giver(1000000),'From Friendly giver - Area 123','giver and area')
on[1000000]=true
native[1000000]={{type='monster',finished=false,numFulfilled=2,numRequired=10,text='Wolf slain: 2/10'},
    {type='item',finished=false,numFulfilled=1,numRequired=5,text='Quest fang: 1/5'}}
same(Q.Status(1000000),'active','active status')
same(Q.Rows(100)[1].detail,'Wolf slain: 2/10; Quest fang: 1/5','both current objectives')
native[1000000][1].finished=true
same(Q.Rows(100)[1].detail,'Quest fang: 1/5','finished kill hidden, item remains')
native[1000000][2].numFulfilled=5
same(#Q.Rows(100),0,'completed relevant objectives hidden')
native[1000000][2].numFulfilled=1
ready[1000000]=true
same(#Q.Rows(100),0,'turn-in-ready hidden')
ready[1000000]=nil
native[1000000][2].numFulfilled=secret
same(#Q.Rows(100),0,'secret progress skipped')
native[1000000][2].numFulfilled=1
native[1000000][2].text='Quest fang'
same(Q.Rows(100)[1].detail,'Quest fang: 1/5','progress present when native wording omits count')
native[1000000][2].text='Quest fang: 1/5'
local savedNative = native[1000000]
native[1000000]=secretTable
same(#Q.Rows(100),0,'secret objective table skipped')
native[1000000]=savedNative
completed[1000000]=true
same(#Q.Rows(100),0,'turned-in hidden even if active cache stale')
on[1000000],completed[1000000]=nil,nil
quest(1000001,{requiredLevel=20})
same(Q.Status(1000001),'future','future level')
level=20
same(Q.Status(1000001),'available','level update without cache invalidation')
level=10
quest(1000002,{requiredRaces=2,requiredLevel=20})
same(Q.Status(1000002),nil,'wrong faction hidden even if low level')
quest(1000003,{requiredClasses=4})
same(Q.Status(1000003),nil,'wrong class hidden')
quest(1000004,{preQuestSingle={1000001}})
same(Q.Status(1000004),'future','incomplete single prerequisite')
completed[1000001]=true
same(Q.Status(1000004),'available','single prerequisite completed')
completed[1000001]=nil
quest(1000005,{preQuestSingle={1000002}})
same(Q.Status(1000005),nil,'unreachable faction prerequisite')
quest(1000006,{preQuestGroup={1000001,1000004}})
completed[1000001]=true
same(Q.Status(1000006),'future','group requires all')
completed[1000004]=true
same(Q.Status(1000006),'available','group fulfilled')
quest(1000007,{exclusiveTo={1000001},requiredLevel=30})
same(Q.Status(1000007),nil,'exclusive completed hidden')
quest(1000008,{nextQuestInChain=1000001,requiredLevel=30})
same(Q.Status(1000008),nil,'later quest beats first low-level failure')
quest(1000009,{requiredMaxLevel=5})
same(Q.Status(1000009),nil,'max level hidden')
quest(1000010,{requiredSkill={164,1}})
same(Q.Status(1000010),nil,'unrelated profession hidden')
quest(1000011,{preQuestSingle={1000012}})
quest(1000012,{preQuestSingle={1000011}})
same(Q.Status(1000011),nil,'cyclic prerequisites bounded')
fixture.entities.Item[201]={[1]='Nested fang',[4]={202}}
fixture.entities.Item[202]={[1]='Drop bag',[2]={101},[4]={201}}
quest(1000013,{objectives={nil,nil,{{201}}}})
Q.IndexQuest(1000013)
check(Q.index[101][1000013],'nested item source with cycle')
same(#Q.Rows(999999),0,'unrelated mob')
local saved = C_QuestLog.IsOnQuest
C_QuestLog.IsOnQuest=function() return secret end
same(Q.Status(1000000),nil,'unknown active state never available')
C_QuestLog.IsOnQuest=saved

-- Full installed Forever objective/drop index, not fabricated Classic data.
local total = 0
for id in pairs(db.QuestPointers) do Q.IndexQuest(id); total=total+1 end
same(total,installedCount,'every installed Forever quest indexed')
check(Q.index[103] and Q.index[103][6],'Garrick item objective from installed data')
for _,example in ipairs({{90702,249228},{90813,6146},{90865,249237}}) do
    local id,npc=example[1],example[2]
    check(Q.index[npc] and Q.index[npc][id],'Forever-exclusive drop indexed '..id)
    local q=db.GetQuest(id)
    local index
    for i,objective in pairs(q.ObjectiveData) do
        if objective.Type=='item' and Q.ItemSources(objective.Id)[npc] then index=i; break end
    end
    check(index,'Forever drop mapped '..id)
    native[id]={[index]={type='item',finished=false,numFulfilled=1,numRequired=4,text='Forever item: 1/4'}}
    same(Q.Progress(q,npc),'Forever item: 1/4','Forever drop progress '..id)
end
for _,id in ipairs({92682,97277,97485}) do
    local q=db.GetQuest(id)
    same(q.ObjectiveData[1].Type,'item','Forever corrected item-first '..id)
    if q.ObjectiveData[2].Type == 'monster' then
        local npc=q.ObjectiveData[2].Id
        check(Q.index[npc][id],'Forever mob indexed '..id)
        native[id]={{type='item',finished=false,numFulfilled=2,numRequired=4,text='Ground item: 2/4'},
            {type='monster',finished=false,numFulfilled=1,numRequired=3,text='Custom kill: 1/3'}}
        same(Q.Progress(q,npc),'Custom kill: 1/3','Forever item-first preserves kill progress '..id)
    else
        same(next(Q.ItemSources(q.ObjectiveData[1].Id)),nil,'non-drop item excluded '..id)
    end
end
for _,id in ipairs({94489,98386}) do
    local q=db.GetQuest(id)
    same(q.ObjectiveData[1].Type,'killcredit','Forever corrected kill-credit '..id)
    local npc=q.ObjectiveData[1].IdList[1]
    check(Q.index[npc][id],'kill-credit member indexed '..id)
    native[id]={{type='monster',finished=false,numFulfilled=3,numRequired=8,text='Custom kill: 3/8'}}
    same(Q.Progress(q,npc),'Custom kill: 3/8','kill-credit progress '..id)
end
-- Race masks above 32 bits must stay arithmetic/provider-owned.
race=4294967296
quest(1000014,{requiredRaces=4294967296})
same(Q.Status(1000014),'available','Forever Skyborne mask')
race=1
Q.compat={IsSpellKnown=function() return true end}
quest(1000015,{requiredLevel=30,requiredSpell=-123})
same(Q.Status(1000015),nil,'forbidden known spell beats low level')
Q.reputation={HasFactionAndReputationLevel=function() return true,true,false,true end}
quest(1000016,{requiredLevel=30,requiredMaxRep={72,3000}})
same(Q.Status(1000016),nil,'exceeded reputation cap beats low level')

-- Exercise startup, finite work, combat pause and native tooltip hook.
local scripts, events, hooks, output, warnings, post = {}, {}, {}, {}, {}, nil
local shift, shown, currentData, rebuilds = false, true, nil, 0
IsShiftKeyDown=function() return shift end
CreateFrame=function() return {SetScript=function(_,k,v) scripts[k]=v end,RegisterEvent=function(_,e) events[e]=true end} end
debugprofilestop=function() return 0 end
GameTooltip={GetPrimaryTooltipData=function() return currentData end, HookScript=function(_,k,v) hooks[k]=v end,
    IsShown=function() return shown end,
    RebuildFromTooltipInfo=function(self)
        rebuilds=rebuilds+1
        hooks.OnTooltipCleared(self); output={}
        post(self,currentData)
    end,
    IsForbidden=function() return false end, AddLine=function(_,...) output[#output+1]={...} end}
Enum={TooltipDataType={Unit=1}}
TooltipDataProcessor={AddTooltipPostCall=function(_,fn) post=fn end}
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) warnings[#warnings+1]=s end}
QuestieLoader={ImportModule=function(_,name) return ({QuestieDB=db,QuestiePlayer=player,QuestieCorrections=corrections,QuestieQuestBlacklist=blacklist,TrackerUtils=tracker})[name] end}
local onReady
Questie.API={RegisterOnReady=function(fn) onReady=fn end}
assert(loadfile('QuestOverlap/Tooltip.lua'))('QuestOverlap',Q)
scripts.OnEvent(nil,'PLAYER_LOGIN')
same(post,nil,'wait for Questie ready')
Questie.API.isReady=true
db.QuestPointers={[1000000]=true,[1000001]=true}
onReady()
combat=true; scripts.OnUpdate()
same(scripts.OnUpdate,nil,'index pauses in combat')
combat=false; scripts.OnEvent(nil,'PLAYER_REGEN_ENABLED')
scripts.OnUpdate()
same(scripts.OnUpdate,nil,'no idle OnUpdate after build')
local data={guid='Creature-0-1-2-3-100-0000001'}
currentData=data
local giver, giverReads = Q.Giver, 0
Q.Giver=function(id) giverReads=giverReads+1; return giver(id) end
post(GameTooltip,data)
same(#output,1,'one compact count line')
same(output[1][1],'QuestOverlap: 1 one-time objective (Shift)','count and Shift hint')
same(output[1][2],1,'available yellow')
same(giverReads,0,'collapsed tooltip defers giver lookup')
post(GameTooltip,data)
same(#output,1,'duplicate callback suppressed')
shift=true; scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
same(rebuilds,1,'Shift rebuilds without rehover')
same(#output,5,'expanded summary, category, name, loot and giver')
check(output[3][1]:find('[Lv 10] Test quest 1000000 (requires Lv 1)',1,true),'expanded quest levels')
check(output[5][1]:find('Friendly giver - Area 123',1,true),'expanded giver and zone')
same(giverReads,1,'giver fetched only for details')
scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LCTRL')
scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','RSHIFT')
same(rebuilds,1,'unrelated modifier and still-held Shift do not rebuild')
shift=false; scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
same(rebuilds,2,'release collapses immediately')
same(#output,1,'collapsed again without duplicate lines')
currentData={guid='Player-1-2'}; shift=true
scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
same(rebuilds,2,'changed primary tooltip not rebuilt')
currentData=data; shown=false; hooks.OnHide(GameTooltip)
scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
same(rebuilds,2,'hidden tooltip not rebuilt')
shown=true; shift=false
hooks.OnTooltipCleared(GameTooltip); output={}
instance=true; post(GameTooltip,data)
same(#output,0,'restricted instance skipped')
instance=false; post(GameTooltip,{guid=secret})
same(#output,0,'secret GUID skipped')
post(GameTooltip,secret)
same(#output,0,'secret tooltip table skipped')
post(GameTooltip,secretTable)
same(#output,0,'secret table contents never read')
post(GameTooltip,{guid='Player-1-2'})
same(#output,0,'player tooltip ignored')
on[1000000]=true
post(GameTooltip,data)
same(#output,0,'active quests omitted')
shift=true; post(GameTooltip,data)
same(#output,0,'active quests omitted with Shift')
hooks.OnTooltipCleared(GameTooltip); output={}
on[1000000]=nil
fixture.entities.Quest[1000000][4]=30
post(GameTooltip,data)
same(#output,0,'higher-level quests omitted even with Shift')
fixture.entities.Quest[1000000][4]=1
completed[1000000]=true; post(GameTooltip,data)
same(#output,0,'completed quests omitted')
completed[1000000]=nil
quest(1000100,{name='Another pickup',objectives={{{100}}}})
Q.IndexQuest(1000100)
shift=false; post(GameTooltip,data)
same(output[1][1],'QuestOverlap: 2 one-time objectives (Shift)','plural count deduplicates kill and drop sources')
on[1000000],on[1000100]=true,true
shift=true; scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
same(#output,0,'accepting all matching quests removes section on rebuild')
on[1000000],on[1000100]=nil,nil
Q.index[100][1000100]=nil
fixture.entities.Quest[1000100]=nil
Q.Giver=giver
same(scripts.OnUpdate,nil,'Shift adds no polling work')
same(#warnings,0,'no runtime warnings')
assert(loadfile('tests/questoverlap-planner.lua'))({Q=Q,fixture=fixture,db=db,env=env,quest=quest,
    check=check,same=same,keys=keys,completed=completed,on=on,ready=ready,
    setLevel=function(value) level=value end, setRace=function(value) race=value end,
    setCombat=function(value) combat=value end})
assert(loadfile('tests/questoverlap-guides-installed.lua'))({Q=Q,check=check,same=same,on=on,ready=ready,completed=completed,
    setLevel=function(value) level=value end,setRace=function(value) race=value end})
assert(loadfile('tests/questoverlap-tooltip-installed.lua'))({Q=Q,check=check,same=same,on=on,completed=completed,
    setLevel=function(value) level=value end,setRace=function(value) race=value end})
print('QuestOverlap: '..count..' checks passed; '..total..' installed Forever quests indexed.')
