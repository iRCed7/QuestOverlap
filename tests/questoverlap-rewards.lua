local Q, checks = {}, 0
local function check(value,label) assert(value,label); checks=checks+1 end
local secret={}
issecretvalue=function(value) return value==secret end
assert(loadfile('QuestOverlap/Core.lua'))('QuestOverlap',Q)
local scripts,events={},{}
CreateFrame=function() return {
    SetScript=function(_,event,fn) scripts[event]=fn end,
    RegisterEvent=function(_,event) events[event]=true end,
    UnregisterEvent=function(_,event) events[event]=nil end,
} end
debugprofilestop=function() return 0 end
local combat=false
InCombatLockdown=function() return combat end
local have={[101]=true,[103]=true}
HaveQuestData=function(id) return have[id] or false end
Q.db={QueryQuestSingle=function(id,field)
    assert(field=='reputationReward')
    if id==101 then return {{72,250},{76,-25}} end
end}
Q.reputation={GetFactionName=function(id) return id==72 and 'Stormwind' or nil end}
local xp={db={[101]={40,2500},[107]={-1,2000}}}
xp.GetQuestLogRewardXP=function(_,id) assert(id==101); return 2500 end
QuestieLoader={ImportModule=function(_,name) assert(name=='QuestXP'); return xp end}
GetQuestLogRewardMoney=function(id) assert(id==101 or id==102 or id==103); return id==103 and secret or 12345 end
GetNumQuestLogRewards=function(id) return id==103 and secret or 1 end
GetNumQuestLogChoices=function(id) return id==103 and 999 or 2 end
local itemReads=0
GetQuestLogRewardInfo=function(index,id)
    assert(id==101 or id==102,'reward lookup must pass explicit quest ID')
    itemReads=itemReads+1
    return 'Fixed sword',nil,2,3,true,5001
end
GetQuestLogChoiceInfo=function(index,id)
    assert(id==101 or id==102,'choice lookup must pass explicit quest ID')
    return index==1 and 'Choice shield' or secret,nil,1,2,true,5001+index
end
GetQuestLogItemLink=function(kind,index,id)
    assert(id==101 or id==102,'item links must pass explicit quest ID')
    if kind=='choice' and index==2 then return '|Hitem:5003|h[Choice staff]|h' end
end
local requests={}
C_QuestLog={RequestLoadQuestByID=function(id) requests[#requests+1]=id end}
assert(loadfile('QuestOverlap/Rewards.lua'))('QuestOverlap',Q)
local R=Q.Rewards
check(not scripts.OnUpdate and not next(events),'reward module idle until a chain opens')
local known=R.Read(101,true)
check(known.xp==2500 and known.money==12345,'known XP and money read')
check(#known.items==1 and known.items[1].count==2,'guaranteed reward quantity preserved')
check(#known.choices==2 and known.choices[2].name=='Choice staff','choice rewards separate with safe link fallback')
check(known.reputation[2].name=='Faction 76' and known.reputation[2].value==-25,'negative reputation and unknown faction name retained')
check(known.itemsKnown and known.choicesKnown,'complete client reward coverage recorded')
local unknown=R.Read(102,true)
check(unknown.xp==nil and unknown.money==nil and not unknown.itemsKnown,'missing data remains unknown, not zero rewards')
check(R.Read(107).xp==nil,'unsupported scaling-level XP entry remains unknown')
local restricted=R.Read(103,true)
check(restricted.money==nil and not restricted.itemsKnown and not restricted.choicesKnown,'secret money/counts and implausible counts safely ignored')
check(itemReads==1,'unknown or restricted counts never trigger item enumeration')
check(#requests==0,'reading cached preview does not explicitly request server data')
local callbacks=0
R.Watch({{id=101},{id=102},{id=103}},function() callbacks=callbacks+1 end)
check(events.QUEST_DATA_LOAD_RESULT and scripts.OnUpdate,'opened chain starts finite reward queue')
local frames=0
while scripts.OnUpdate do scripts.OnUpdate(); frames=frames+1; assert(frames<10) end
check(#requests==1 and requests[1]==102,'only uncached quest in selected chain requested')
check(not scripts.OnUpdate,'queue removes per-frame work when sent')
scripts.OnEvent(nil,'QUEST_DATA_LOAD_RESULT',999,true)
check(callbacks==0,'unrelated quest-data events ignored')
scripts.OnEvent(nil,'QUEST_DATA_LOAD_RESULT',secret,true)
check(callbacks==0,'secret event ID ignored')
have[102]=true
scripts.OnEvent(nil,'QUEST_DATA_LOAD_RESULT',102,true)
check(callbacks==1 and R.Read(102).itemsKnown,'late client data updates watched rewards')
R.Stop()
scripts.OnEvent(nil,'QUEST_DATA_LOAD_RESULT',102,true)
check(callbacks==1 and not events.QUEST_DATA_LOAD_RESULT,'closed chain unregisters and ignores late responses')
R.Watch({{id=104}},function() callbacks=callbacks+1 end)
combat=true; scripts.OnUpdate()
check(not scripts.OnUpdate and #requests==1,'combat stops reward requests')
combat=false; R.Retry(104)
check(requests[2]==104,'explicit click can retry unavailable rewards after combat')
R.Stop(); R.Retry(105)
check(#requests==2,'retry outside watched chain cannot request data')
R.Invalidate()
check(not next(R.values) and not scripts.OnUpdate,'level/manual invalidation clears estimates and finite work')
-- A response arriving while the panel is closed is picked up on reopening.
R.Read(106); R.Watch({{id=106}},function() callbacks=callbacks+1 end)
scripts.OnUpdate(); R.Stop()
have[106]=true
GetQuestLogRewardMoney=function() return 0 end
GetNumQuestLogRewards=function() return 0 end
GetNumQuestLogChoices=function() return 0 end
R.Watch({{id=106}},function() callbacks=callbacks+1 end)
local before=callbacks
scripts.OnUpdate()
check(callbacks>before and R.Read(106).itemsKnown,'reopening discovers data received while closed')
check(R.Read(106).money==0 and #R.Read(106).items==0,'explicit client zero differs from unknown data')
R.Stop()
R.values[501]={xp=100,money=-50}
R.values[502]={xp=0,money=0}
local total=R.Total({501,502,503,501})
check(total.count==3 and total.xp==100 and total.xpKnown==2,'totals deduplicate shared quests and distinguish missing XP from zero')
check(total.money==-50 and total.moneyKnown==2,'net money includes required payments and preserves missing coverage')
local moneyReads=0
have[601]=true
GetQuestLogRewardMoney=function(id) assert(id==601); moneyReads=moneyReads+1; return 250 end
GetNumQuestLogRewards=function() error('gold-only lookup must not enumerate items') end
GetNumQuestLogChoices=GetNumQuestLogRewards
local sent=false
R.Watch({{id=601},{id=601}},function(done) sent=sent or done end,true)
while scripts.OnUpdate do scripts.OnUpdate() end
check(moneyReads==1 and R.Total({601}).money==250,'gold action reads each unique quest once without item APIs')
check(sent and not scripts.OnUpdate,'gold queue signals completion and leaves no per-frame work')
R.Stop()
GetNumQuestLogRewards=function() return 0 end
GetNumQuestLogChoices=function() return 0 end
local itemUpdates=0
R.Watch({{id=601}},function() itemUpdates=itemUpdates+1 end)
while scripts.OnUpdate do scripts.OnUpdate() end
check(itemUpdates==1 and R.Read(601).itemsKnown,'opening a chain after gold loading publishes newly discovered item coverage')
R.Stop()
-- Current XP progress plus the displayed quest subtotal, not kill estimates.
local playerLevel,playerXP,playerMax,playerCap=46,50000,123200,60
UnitLevel=function() return playerLevel end
UnitXP=function() return playerXP end
UnitXPMax=function() return playerMax end
GetMaxPlayerLevel=function() return playerCap end
local progress=R.PlayerProgress()
local projected=R.Project({count=2,xpKnown=2,xp=200000},progress)
check(projected.level==47 and projected.percent==98,'projection includes current bar progress and correct Forever next-level threshold')
projected=R.Project({count=2,xpKnown=1,xp=123200+129100+135100-50000},progress)
check(projected.level==49 and projected.percent==0 and projected.partial,'multiple level-ups and exact boundaries retain partial coverage')
check(R.Project({count=1,xpKnown=0,xp=0},progress)==nil,'fully unknown XP never predicts zero gain')
projected=R.Project({count=0,xpKnown=0,xp=0},progress)
check(projected.level==46 and projected.percent==40,'empty plan retains current level and XP bar')
playerLevel,playerXP,playerMax=59,200000,209800
projected=R.Project({count=1,xpKnown=1,xp=500000},R.PlayerProgress())
check(projected.level==60 and projected.capped,'projection stops at Forever level cap')
playerLevel,playerXP,playerMax=60,0,0
check(R.Project({count=1,xpKnown=0,xp=0},R.PlayerProgress()).capped,'max-level player needs no XP-bar denominator')
playerLevel,playerXP,playerMax=46,50,100
check(R.Project({count=1,xpKnown=1,xp=100},R.PlayerProgress())==nil,'changed server curve is not extrapolated as Classic')
check(R.Project({count=1,xpKnown=1,xp=25},R.PlayerProgress()).percent==75,'live current-level threshold remains usable within the level')
playerXP=secret
check(R.PlayerProgress()==nil,'restricted player XP safely suppresses projection')
playerXP,playerMax=100,100
check(R.PlayerProgress()==nil,'transient level-up XP state safely suppresses projection')
playerXP,playerCap=0,80
check(R.PlayerProgress()==nil,'unsupported cap cannot silently use another expansion curve')
R.values[701]={xp=100,money=10}; R.values[702]={xp=200,money=-5}; R.values[703]={xp=100,money=0}
local ranking={{zone=1,rewardPlan={ids={701}}},{zone=2,rewardPlan={ids={702}}},
    {zone=3,rewardPlan={ids={703}}},{zone=4,rewardPlan={ids={704}}}}
local ranked=R.Rank(ranking,'xp')
check(ranked[1].row.zone==2 and ranked[2].row.zone==1 and ranked[3].row.zone==3 and ranked[4].row.zone==4,'XP sort descends by known subtotal with stable ties and unknown last')
ranked=R.Rank(ranking,'money')
check(ranked[1].row.zone==1 and ranked[2].row.zone==3 and ranked[3].row.zone==2 and ranked[4].row.zone==4,'gold sort distinguishes zero, required payments and unknown')
check(ranking[1].zone==1 and ranking[2].zone==2,'reward sorts do not mutate cached quest ranking')
ranked=R.Rank(ranking,'quests')
check(ranked[2].row.zone==2,'quest sort restores session recommendation order')
R.values[704]={money=20}
check(R.Rank(ranking,'money')[1].row.zone==4,'newly loaded gold participates in sorting')
-- Native objective quantities, not the Questie raw tuple's icon field.
local objectives={
    [801]={{Type='monster',Id=9001}}, [802]={{Type='monster',Id=9001}},
    [803]={{Type='killcredit',IdList={9001,9002}}}, [804]={{Type='item',Id=123}},
    [805]={{Type='monster',Id=9001,Icon=5}}, [806]={{Type='monster',Id=9003}},
    [807]={{Type='monster',Id=9004}},
}
local nativeObjectives={
    [801]={{type='monster',numRequired=12,numFulfilled=4,finished=false}},
    [802]={{type='monster',numRequired=10,numFulfilled=0,finished=false}},
    [803]={{type='monster',numRequired=15,numFulfilled=0,finished=false}},
    [804]={{type='item',numRequired=10,numFulfilled=0,finished=false}},
    [806]={{type='monster',numRequired=10,numFulfilled=0,finished=false}},
    [807]={{type='monster',numRequired=10,numFulfilled=0,finished=false}},
}
local objectiveReads=0
Q.db.GetQuest=function(id) return objectives[id] and {ObjectiveData=objectives[id]} end
Q.db.QueryNPCSingle=function(id,field)
    return ({minLevel=40,maxLevel=40,rank=id==9004 and 1 or 0,spawns={[id==9003 and 20 or 10]={{50,50}}}})[field]
end
Q.Planner={Zone=function(area) return area end}
Q.ItemSources=function() return {[9001]=true} end
C_QuestLog.GetQuestObjectives=function(id) objectiveReads=objectiveReads+1; return nativeObjectives[id] end
C_QuestLog.IsOnQuest=function() return false end
local killRows,missing=R.CaptureKills(801,false)
check(#killRows==0 and missing==1 and objectiveReads==0,'unaccepted static preview never requests native objective data or guesses quantity')
killRows,missing=R.CaptureKills(801,true)
check(killRows[1].count==8 and missing==0,'live objective progress subtracts already credited kills')
for id in pairs(objectives) do
    local kills,unknownKills=R.CaptureKills(id,true)
    R.values[id]={xp=100,kills=kills,killUnknown=unknownKills}
end
local killPlan={ids={801,802},zone=10,stages={[801]=0,[802]=0}}
local killXP,unknownKills,kills=R.KillTotal(killPlan,40)
check(kills==10 and killXP==2450 and unknownKills==0,'overlapping same-stage quests use maximum required kills, not their sum')
killPlan.ids[3]=803
killXP,unknownKills,kills=R.KillTotal(killPlan,40)
check(kills==15 and killXP==3675,'generic kill-credit objectives reuse specific mob kills')
killPlan.ids={801,802}; killPlan.stages[802]=1
killXP,unknownKills,kills=R.KillTotal(killPlan,40)
check(kills==18 and killXP==4410,'sequential chain quests cannot reuse kills completed before acceptance')
killPlan.ids={804,805,806,807}
killXP,unknownKills,kills=R.KillTotal(killPlan,40)
check(kills==0 and unknownKills==3,'unknown drops, out-of-zone mobs and elite XP excluded; non-kill interaction ignored')
nativeObjectives[804][1].numFulfilled=10
killRows,missing=R.CaptureKills(804,true)
check(#killRows==0 and missing==0,'completed drop objective needs no remaining grinding estimate')
nativeObjectives[801][1].numRequired=secret
killRows,missing=R.CaptureKills(801,true)
check(#killRows==0 and missing==1,'restricted native counts never enter arithmetic')
nativeObjectives[801][1].numRequired=12; nativeObjectives[801][1].numFulfilled=10
C_QuestLog.IsOnQuest=function(id) return id==801 end
killXP,unknownKills,kills=R.KillTotal({ids={801},zone=10,logged={[801]=true}},40)
check(kills==2 and killXP==490,'accepted quest progress is sampled when rendering without invalidating lists')
check(R.MobXP(10,8)==61 and R.MobXP(10,5)==20,'Forever below-level formula matches recorded native kill samples')
check(R.MobXP(46,36)==0 and R.MobXP(60,60)==0,'gray mobs and level cap grant no projected kill XP')
check(R.MobXP(40,45)==245,'higher-level mobs receive conservative base XP without speculative bonus')
ranked=R.Rank({{zone=10,rewardPlan={ids={801},zone=10,logged={[801]=true}}},{zone=20,rewardPlan={ids={702},zone=20}}},'xp',40)
check(ranked[1].total.xp==590 and ranked[1].total.questXP==100 and ranked[1].total.killXP==490,'XP sorting and projection use combined quest plus deduplicated kill XP')
projected=R.Project(ranked[1].total,{level=40,cap=60,xp=90500,xpMax=90700})
check(projected.level==41,'objective kills contribute to projected level')
local readsBeforeAbandon=objectiveReads
C_QuestLog.IsOnQuest=function() return false end
killXP,unknownKills,kills=R.KillTotal({ids={801},zone=10},40)
check(kills==0 and unknownKills==1,'abandoned quest never reuses its old partially completed kill count')
check(objectiveReads==readsBeforeAbandon,'abandonment invalidation makes no unaccepted objective request')
ranked=R.Rank({{zone=1,rewardPlan={ids={701}}},{zone=2,rewardPlan={ids={701,702}}}},'quests')
check(ranked[1].row.zone==2,'quest sort uses the compact row total including reachable follow-ups')
print('QuestOverlap rewards: '..checks..' checks passed')
