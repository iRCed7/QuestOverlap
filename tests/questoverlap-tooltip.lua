local checks=0
local function check(value,message) assert(value,message); checks=checks+1 end
local function same(a,b,message) check(a==b,message..': expected '..tostring(b)..', got '..tostring(a)) end
local quests,items,states={},{},{}
local Q={}
local db={QuestPointers={},DoableStates={},GetQuest=function() end,IsDoableVerbose=function() end}
local itemNameReads=0
db.QueryQuestSingle=function(id,field) return quests[id] and quests[id][field] end
db.QueryItemSingle=function(id,field)
    if field=='name' then itemNameReads=itemNameReads+1 end
    return items[id] and items[id][field]
end
local player={HasRequiredRace=function() return true end}
assert(loadfile('QuestOverlap/Core.lua'))('QuestOverlap',Q)
Q.Bind(db,player,{hiddenQuests={}},{},{})
Q.Status=function(id) return states[id] or 'available' end
Q.Giver=function(id) return 'Giver '..id end
local function quest(id,fields)
    quests[id]={name='Quest '..id,questLevel=60,requiredLevel=50,objectives={{{10}}}}
    for k,v in pairs(fields or {}) do quests[id][k]=v end
    db.QuestPointers[id]=true
end
items[20]={name='Cloth | sample',class=7,npcDrops={10}}
items[21]={name='Repeatable token',class=12,npcDrops={10}}
items[22]={name='Quest-specific fang',class=12,npcDrops={10}}
items[23]={name='Letter in bag',class=12,itemDrops={24}}
items[24]={name='Bag',npcDrops={10},itemDrops={23}}
items[25]={name='Unclassified loot',npcDrops={10}}
items[26]={name='Other target item',class=12,npcDrops={11}}
quest(1,{objectives={{{10}},nil,{{20}}}})
quest(2,{specialFlags=3,objectives={nil,nil,{{21}}}})
quest(3,{objectives={nil,nil,{{20},{20}}},reputationReward={{72,100}}})
quest(4,{objectives={nil,nil,{{22}}}})
quest(5,{questFlags=4096}); quest(6,{questFlags=32768}); quest(7,{questFlags=65536})
quest(8,{specialFlags=5}); quest(9,{specialFlags=2})
quest(10,{objectives={nil,nil,{{25}}}})
quest(11); states[11]='active'
quest(12,{specialFlags=1}); states[12]='future'
quest(13,{reputationReward={{72,100}}})
quest(14,{objectives={nil,nil,{{20}},nil,{{{10,11},12}}}})
quest(15,{objectives={nil,nil,{{20},{26}}}})
quest(16,{objectives={nil,nil,{{23}}}})
for id in pairs(quests) do Q.IndexQuest(id) end
local rows=Q.AvailableRows(10,false)
same(#rows,14,'available matching quests deduplicated')
same(itemNameReads,0,'collapsed classification does not read item names')
local byID={}; for _,row in ipairs(rows) do byID[row.id]=row end
same(byID[1].category,'quest','direct kill wins over common loot')
same(byID[2].category,'repeatable','repeatable quest item kept separate')
same(byID[2].repeatKind,'Repeatable','repeatable bit recognized with event bit')
same(byID[3].category,'loot','one-time reputation donation is an item turn-in')
same(byID[4].category,'quest','quest-specific item remains ordinary objective')
same(byID[5].repeatKind,'Daily','daily separated even without repeatable special bit')
same(byID[6].repeatKind,'Weekly','weekly separated')
same(byID[7].repeatKind,'Monthly','monthly flag separated')
same(byID[8].repeatKind,'Monthly','monthly special flag recognized')
same(byID[9].category,'quest','event flag alone is not repeatable')
same(byID[10].category,'loot','unknown item class remains explicit other loot match')
same(byID[13].category,'quest','reputation reward alone does not imply farming')
same(byID[14].category,'quest','kill credit wins over item match')
same(byID[15].category,'loot','quest item from another mob does not upgrade this mob match')
same(byID[16].category,'quest','quest item inside ordinary container remains specific')
check(not byID[11] and not byID[12],'active and locked quests stay excluded')
local last=0
for _,row in ipairs(rows) do local rank=({quest=1,repeatable=2,loot=3})[row.category]; check(rank>=last,'category order'); last=rank end
rows=Q.AvailableRows(10,true); byID={}; for _,row in ipairs(rows) do byID[row.id]=row end
same(byID[3].items,'Cloth | sample','item explanation deduplicated')
same(byID[15].items,'Cloth | sample','explanation includes only this mob matching item')
same(byID[16].items,'Letter in bag','container explanation names the required quest item')
local oldGet=db.QueryQuestSingle
db.QueryQuestSingle=function(_,field) assert(field~='questFlags' and field~='specialFlags','cached kind should not query flags') end
same(Q.RepeatKind(2),'Repeatable','static classification cached')
db.QueryQuestSingle=oldGet

-- Exercise the actual native tooltip hook with these same categories.
local scripts,hooks,output,warnings,post={},{},{},{},nil
local shift=false
local data={guid='Creature-0-1-2-3-10-0000001'}
local requestCount=0
C_QuestLog={RequestLoadQuestByID=function() requestCount=requestCount+1 end}
HaveQuestData=function() requestCount=requestCount+1 end
IsInInstance=function() return false end
InCombatLockdown=function() return false end
IsShiftKeyDown=function() return shift end
debugprofilestop=function() return 0 end
CreateFrame=function() return {SetScript=function(_,k,v) scripts[k]=v end,RegisterEvent=function() end} end
GameTooltip={GetPrimaryTooltipData=function() return data end,HookScript=function(_,k,v) hooks[k]=v end,
    IsShown=function() return true end,IsForbidden=function() return false end,
    AddLine=function(_,text) output[#output+1]=text end,
    RebuildFromTooltipInfo=function(self) hooks.OnTooltipCleared(self);output={};post(self,data) end}
Enum={TooltipDataType={Unit=1}}
TooltipDataProcessor={AddTooltipPostCall=function(_,fn) post=fn end}
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) warnings[#warnings+1]=text end}
Questie={IsForever=true,API={isReady=true,RegisterOnReady=function(fn) fn() end}}
QuestieLoader={ImportModule=function(_,name) return ({QuestieDB=db,QuestiePlayer=player,QuestieCorrections={hiddenQuests={}},QuestieQuestBlacklist={},TrackerUtils={}})[name] end}
assert(loadfile('QuestOverlap/Tooltip.lua'))('QuestOverlap',Q)
scripts.OnEvent(nil,'PLAYER_LOGIN'); scripts.OnUpdate()
same(scripts.OnUpdate,nil,'finite startup leaves no polling')
post(GameTooltip,data)
same(output[1],'QuestOverlap: 6 one-time objectives (Shift)','headline excludes repeatable and incidental loot matches')
same(output[2],'  Also available: 5 repeatable / 3 loot/item turn-ins','secondary counts explicit')
same(#output,2,'collapsed tooltip remains compact')
shift=true;scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT')
local text=table.concat(output,'\n')
check(text:find('One-time objectives (6)',1,true) and text:find('Repeatable quests (5)',1,true) and text:find('Other loot/item turn-ins (3)',1,true),'expanded category headers')
check(text:find('[Daily]',1,true) and text:find('[Weekly]',1,true) and text:find('[Monthly]',1,true),'periodic quest labels')
check(text:find('Loot match: Cloth || sample',1,true),'loot explanation escapes UI markup')
shift=false;scripts.OnEvent(nil,'MODIFIER_STATE_CHANGED','LSHIFT');same(#output,2,'Shift release restores compact summary')
for id in pairs(quests) do states[id]='active' end
states[2]='available'
hooks.OnTooltipCleared(GameTooltip);output={};post(GameTooltip,data)
same(output[1],'QuestOverlap: 0 one-time objectives (Shift)','repeatable-only mob does not claim normal quest progress')
same(output[2],'  Also available: 1 repeatable','repeatable-only tooltip still discoverable')
states[2]='active';states[3]='available';hooks.OnTooltipCleared(GameTooltip);output={};post(GameTooltip,data)
same(output[2],'  Also available: 1 loot/item turn-ins','loot-only match remains discoverable')
states[3]='active';hooks.OnTooltipCleared(GameTooltip);output={};post(GameTooltip,data)
same(#output,0,'no available quests produces no section')
same(requestCount,0,'classification and tooltip never request client data')
same(#warnings,0,'no tooltip runtime warnings')
print('QuestOverlap tooltip: '..checks..' checks passed.')
