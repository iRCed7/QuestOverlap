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
print('QuestOverlap rewards: '..checks..' checks passed')
