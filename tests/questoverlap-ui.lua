-- Native widget contract harness. It validates controls and scrolling without
-- claiming to reproduce the game's fonts/art or a live-client visual test.
local checks, frames, named = 0, {}, {}
local function check(value, message) assert(value, message); checks=checks+1 end
local methods={}
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetHeight() return self.height or 0 end
function methods:GetCenter() return self.centerX or 960,self.centerY or 540 end
function methods:SetPoint(...) self.points[#self.points+1]={...} end
function methods:ClearAllPoints() self.points={} end
function methods:SetText(text)
    self.textSets=(self.textSets or 0)+1
    self.text=text
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,false) end
end
function methods:GetText() return self.text or '' end
function methods:GetStringHeight()
    local text=(self.text or ''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('||','|')
    local height=0
    for line in (text..'\n'):gmatch('(.-)\n') do
        height=height+(self.wordWrap==false and 1 or math.max(1,math.ceil(#line*7/(self.width or 500))))*(14+(self.spacing or 0))
    end
    return height
end
function methods:SetSpacing(spacing) self.spacing=spacing end
function methods:SetWordWrap(value) self.wordWrap=value end
function methods:SetJustifyH() end
function methods:SetJustifyV() end
function methods:SetHighlightTexture() end
function methods:SetFrameStrata() end
function methods:SetClampedToScreen() end
function methods:SetMovable() end
function methods:EnableMouse(value) self.mouse=value end
function methods:RegisterForDrag() end
function methods:RegisterForClicks(...) self.clickButtons={...} end
function methods:RegisterEvent(event) self.events=self.events or {}; self.events[event]=true end
function methods:UnregisterEvent(event) self.events[event]=nil end
function methods:SetScript(name,callback) self.scripts[name]=callback end
function methods:HookScript(name,callback)
    local old=self.scripts[name]
    self.scripts[name]=function(...) if old then old(...) end; callback(...) end
end
function methods:IsShown() return not self.hidden end
function methods:Show() self.hidden=false end
function methods:Hide()
    local was=self:IsShown(); self.hidden=true
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetShown(value) if value then self:Show() else self:Hide() end end
function methods:SetEnabled(value) self.enabled=value end
function methods:SetAutoFocus(value) self.autofocus=value end
function methods:SetMaxLetters(value) self.maxletters=value end
function methods:ClearFocus() self.focused=false end
function methods:StartMoving() self.moving=true end
function methods:StopMovingOrSizing() self.moving=false end
function methods:SetScrollChild(child) self.child=child end
function methods:UpdateScrollChildRect() end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:SetVerticalScroll(value)
    self.scroll=value
    if self.scripts.OnVerticalScroll then self.scripts.OnVerticalScroll(self,value) end
end
local function widget(kind,name,parent,template)
    local f=setmetatable({kind=kind,name=name,parent=parent,template=template,scripts={},points={},enabled=true}, {__index=methods})
    frames[#frames+1]=f
    if name then named[name]=f; _G[name]=f end
    return f
end
function methods:CreateFontString(name,layer,template) return widget('FontString',name,self,template) end
UIParent=widget('Frame','UIParent')
UISpecialFrames={}
CreateFrame=function(kind,name,parent,template)
    local f=widget(kind,name,parent,template)
    if template=='BasicFrameTemplateWithInset' then
        f.TitleText=f:CreateFontString(nil,'OVERLAY','GameFontNormal')
        f.CloseButton=widget('Button',nil,f)
        f.CloseButton:SetScript('OnClick',function() f:Hide() end)
    end
    if template=='ScrollFrameTemplate' then
        f:SetScript('OnVerticalScroll',function() f.nativeScrollCalls=(f.nativeScrollCalls or 0)+1 end)
        f:SetScript('OnMouseWheel',function(self,delta) self:SetVerticalScroll(math.max(0,self:GetVerticalScroll()-delta*30)) end)
    end
    return f
end
GameTooltip={SetOwner=function() end,AddLine=function() end,Show=function() end,Hide=function() end}
local registeredDB, brokerObject
local broker={NewDataObject=function(_,name,object) brokerObject=object; return object end}
local icons={Register=function(_,name,object,db)
    registeredDB=db
    local icon=widget('Button','LibDBIcon10_'..name,UIParent)
    icon:SetScript('OnClick',object.OnClick)
end}
LibStub=function(name) return name=='LibDataBroker-1.1' and broker or icons end
QuestOverlapDB={minimap={minimapPos=130}}
local menuChoices={}
MenuUtil={CreateContextMenu=function(owner, generator)
    menuChoices={}
    generator(owner,{CreateRadio=function(_,text,selected,action) menuChoices[text]={selected=selected,action=action} end})
end}
local P={records={},zoneGroups={[16591]=1,[33]=1,[405]=2},groupNames={[1]='Eastern Kingdoms',[2]='Kalimdor',[99]='Other zones'},names={[16591]='Riverglades',[33]='Stranglethorn Vale',[405]='Desolace'}}
P.LevelText=function(id) return 'Quest level '..P.records[id].level..' | Requires level '..P.records[id].minimum end
P.Acceptance=function(_,status) return ({available='Available - can accept now',future='Locked - cannot accept: requires level 45',completed='Completed - already turned in',active='Active - already accepted',ready='Ready to turn in - already accepted'})[status] end
for i=1,500 do P.names[20000+i]='Zone '..string.format('%03d',i); P.zoneGroups[20000+i]=2 end
function P.FindZones(query)
    local found={}
    for id,name in pairs(P.names) do if name:lower():find(query:lower(),1,true) then found[#found+1]=id end end
    table.sort(found)
    return found
end
local pending, requests, cancelled = nil, 0, 0
local cached,invalidations={},0
local function key(command,argument) return command..':'..(argument or '') end
function P.Cached(command,argument) return cached[key(command,argument)] end
function P.InvalidateCache() cached={}; invalidations=invalidations+1 end
function P.Request(command,argument,callback,owner,useCache)
    assert(useCache==true,'UI must request session caching')
    requests=requests+1
    pending={command=command,argument=argument,callback=callback,owner=owner}
end
function P.Cancel(owner)
    if pending and pending.owner==owner then pending=nil; cancelled=cancelled+1 end
end
local function respond(data,err)
    local old=assert(pending,'response requires a pending request'); pending=nil
    if data then cached[key(old.command,old.argument)]=data end
    old.callback(data,err)
end
local uiCombat=false
local timers={}
C_Timer={NewTimer=function(delay, callback)
    local timer={delay=delay,callback=callback,Cancel=function(self) self.cancelled=true end}
    timers[#timers+1]=timer; return timer
end}
local dirty=0
function P.MarkStatesDirty() cached={}; dirty=dirty+1 end
InCombatLockdown=function() return uiCombat end
local rewardWatch,rewardChanged,rewardRetries,rewardStarts,rewardStops,rewardTotalsOnly=nil,nil,0,0,0,nil
local R={Read=function() return {xp=2500,money=12345,reputation={{name='Stormwind',value=250}},
    items={{name='Reward sword',count=1}},choices={{name='Choice shield',count=1},{name='Choice staff',count=1}},itemsKnown=true,choicesKnown=true} end,
    Stop=function() rewardStops=rewardStops+1; rewardWatch,rewardChanged=nil,nil end,
    Watch=function(rows,callback,totalsOnly) rewardStarts=rewardStarts+1; rewardWatch,rewardChanged,rewardTotalsOnly=rows,callback,totalsOnly end,
    Total=function(ids) return {count=#ids,xp=5000,xpKnown=1,money=0,moneyKnown=0} end,
    Retry=function() rewardRetries=rewardRetries+1 end}
local logStamp,logReads='1:active',0
local sortMode,progressReads
progressReads=0
R.Rank=function(input,mode)
    sortMode=mode
    local output={}
    for _,row in ipairs(input) do output[#output+1]={row=row,total=R.Total(row.rewardPlan and row.rewardPlan.ids or {})} end
    return output
end
R.PlayerProgress=function() progressReads=progressReads+1; return {level=40} end
R.Project=function() return {level=41,percent=25} end
local Q={Planner=P,Rewards=R,Giver=function() return 'From Known Giver - Riverglades' end,Call=function(fn,...) return fn(...) end,
    QuestLogSignature=function() logReads=logReads+1; return logStamp end}
assert(loadfile('QuestOverlap/UI.lua'))('QuestOverlap',Q)
local events=frames[#frames]
events.scripts.OnEvent(events,'ADDON_LOADED','AnotherAddon')
check(not named.LibDBIcon10_QuestOverlap,'waits for own saved variables')
events.scripts.OnEvent(events,'ADDON_LOADED','QuestOverlap')
local launcher=named.LibDBIcon10_QuestOverlap
check(launcher and not named.QuestOverlapPanel,'only launcher exists until opened')
check(requests==0,'UI load does no planning')
check(not named.QuestOverlapLauncher,'old rectangular launcher removed')
check(registeredDB==QuestOverlapDB.minimap and registeredDB.minimapPos==130,'icon uses saved position')
check(not events.events.ADDON_LOADED,'launcher initialization event removed')
check(brokerObject.type=='launcher' and brokerObject.icon,'round icon registered with shared library')
local function click(f) assert(f.enabled~=false,'disabled control clicked'); f.scripts.OnClick(f) end
click(launcher)
local panel=named.QuestOverlapPanel
check(panel and panel:IsShown(),'launcher opens panel')
check(UISpecialFrames[1]=='QuestOverlapPanel','Escape close registered')
check(pending.command=='next','opening requests recommendations')
local function control(text)
    for _,f in ipairs(frames) do if f.parent==panel and f.kind=='Button' and f.text==text then return f end end
    error('Control not found: '..text)
end
local best,choose,refresh=control('Best zones'),control('Choose zone'),control('Refresh')
local zoneQuests,pickups=control('Zone quests'),control('Outside pickups')
check(refresh.enabled==false,'refresh disabled during query')
local scroll,search
for _,f in ipairs(frames) do
    if f.parent==panel and f.kind=='ScrollFrame' then scroll=f end
    if f.parent==panel and f.kind=='EditBox' then search=f end
end
check(scroll and search and search.autofocus==false,'native scroll and non-focus-stealing search')
check(scroll.template=='ScrollFrameTemplate','verified Forever scroll template')
check(not search:IsShown(),'search hidden for recommendations')
local recommendations={kind='next',level=40,rows={}}
for i=1,100 do recommendations.rows[i]={zone=20000+i,name=P.names[20000+i],total=120-i,available=110-i,active=10} end
respond(recommendations)
check(refresh.enabled,'refresh re-enabled after result')
local function rows()
    local result={}; for _,f in ipairs(frames) do if f.parent==scroll.child and f.kind=='Button' then result[#result+1]=f end end
    return result
end
local visible=rows()
check(#visible<=10,'recommendation list renders only viewport rows')
check(visible[1].zone==20001,'first recommendation selectable')
check(visible[1].text.text:find('AvailableQuestIcon',1,true),'best recommendation marked with native icon')
scroll:SetVerticalScroll(scroll.child.height-scroll.height)
check(scroll.nativeScrollCalls>0,'native scrollbar synchronization preserved')
local last=false
for _,r in ipairs(rows()) do if r:IsShown() and r.zone==20100 then last=true end end
check(last,'last of 100 recommendations reachable by scrolling')
check(#rows()<=10,'scrolling reuses bounded row pool')
scroll:SetVerticalScroll(0); click(rows()[1])
check(pending.command=='zone' and pending.argument=='20001','zone row opens inbound query')
P.records[1]={name='Lost Shipping Crate',level=40,minimum=35}
P.records[2]={name='Report to Riverglades',level=48,minimum=45}
local emptyCounts={active=0,available=0,future=0,ready=0,completed=0}
local inbound={kind='zone',zone=16591,name='Riverglades',level=40,rows={},
    quests={{id=1,status='available',destination='zone quest'},{id=2,status='future',destination='turn-in'}},
    counts={active=0,available=1,future=1,ready=0,completed=0}}
for i=1,40 do inbound.rows[i]={id=1,pickups={'Giver '..i..' - Desolace','Other Giver - Stranglethorn Vale'},route={destination=2,reason='turn-in',hops=2}} end
respond(inbound)
check(zoneQuests:IsShown() and pickups:IsShown(),'zone detail tabs visible')
check(rows()[1].text.text:find('can accept now',1,true),'zone selection opens status list')
check(rows()[1].text.text:find('Quest level 40',1,true) and rows()[1].text.text:find('Requires level 35',1,true),'quest difficulty and acceptance levels distinct')
local locked=false
for _,r in ipairs(rows()) do if r:IsShown() and r.text.text:find('cannot accept',1,true) then locked=true end end
check(locked,'level-locked quests visible in zone list')
local tabRequests=requests
click(pickups)
check(requests==tabRequests,'tab switch reuses completed query')
check(rows()[1].zone==nil and rows()[1].chain and rows()[1].mouse,'outside rows support chain preview even without map coordinates')
check(rows()[1].text.text:find('Desolace',1,true) and rows()[1].text.text:find('[40]',1,true)
    and rows()[1].text.text:find('Chain',1,true) and rows()[1].text.text:find('~2500',1,true),'compact pickup shows level, source, chain and XP')
scroll:SetVerticalScroll(scroll.child.height-scroll.height)
local lastPickup=false
for _,r in ipairs(rows()) do if r:IsShown() and r.text.text:find('Giver 40 -',1,true) then lastPickup=true end end
check(lastPickup,'last pickup accessible without slash pagination')
click(choose)
check(pending.command=='zones' and search:IsShown(),'choose button opens searchable selector')
local savedRecords=P.records
P.records=nil
respond({kind='zones',rows=P.FindZones(''),search=''})
check(rows()[1].group==1 and rows()[2].group==2 and not rows()[1].zone,'picker initially shows collapsed continent groups without quest metadata')
local groupRequests=requests
click(rows()[1])
check(rows()[2].zone~=nil and requests==groupRequests,'expanding continent reveals zones without planner query')
click(rows()[1])
check(rows()[2].group==2,'continent collapses again')
click(rows()[2])
scroll:SetVerticalScroll(scroll.child.height-scroll.height)
local lastZone=false
for _,r in ipairs(rows()) do if r:IsShown() and r.zone==20500 then lastZone=true end end
check(lastZone,'expanded continent exposes its final zone through pooled scrolling')
scroll:SetVerticalScroll(0)
click(rows()[2])
P.records=savedRecords
check(#rows()<=11,'500-zone selector keeps frame count bounded')
search:SetText('River'); search.scripts.OnTextChanged(search,true)
check(rows()[1].zone==16591,'search filters selector by name')
check(scroll:GetVerticalScroll()==0,'filter resets scrolling')
local beforeRequests=requests
search:SetText('No matching zone'); search.scripts.OnTextChanged(search,true)
check(rows()[1].text.text:find('No matching zone',1,true),'empty search explained')
check(requests==beforeRequests,'search filters cached names without quest scans')
search:SetText('River'); search.scripts.OnTextChanged(search,true)
search.scripts.OnEnterPressed(search)
check(pending.command=='zone' and pending.argument=='16591','Enter selects a single match')
respond({kind='zone',zone=16591,name='Riverglades',quests={},counts=emptyCounts,rows={}})
check(rows()[1].text.text:find('No known relevant',1,true),'empty zone status result explained')
click(pickups)
check(rows()[1].text.text:find('No known eligible',1,true),'empty inbound result explained')
click(refresh)
check(pending.command=='zone' and pending.argument=='16591','refresh repeats selected destination')
respond(nil,'Use the planner after combat.')
check(rows()[1].text.text:find('after combat',1,true) and refresh.enabled,'query error displayed with retry')
click(best)
local oldCallback=pending.callback
click(panel.CloseButton)
check(not panel:IsShown() and not pending and cancelled==1,'closing cancels owned query')
oldCallback(recommendations)
check(not panel:IsShown(),'late result cannot reopen panel')
click(launcher)
check(pending.command=='next','reopening refreshes last view')
respond(recommendations)
click(choose); respond({kind='zones',rows=P.FindZones(''),search=''})
search.scripts.OnEscapePressed(search)
check(not panel:IsShown(),'Escape in search closes panel')
click(launcher)
check(panel:IsShown(),'minimap icon reopens panel')
check(not pending,'reopening completed view uses cached page without request')
check(#rows()<=11,'repeated views reuse widget pool')
for _,f in ipairs(frames) do check(f.scripts.OnUpdate==nil,'no UI frame has a polling script') end
-- Many sources cannot turn a single pickup into an oversized wall of text.
click(best); respond(recommendations); click(rows()[1])
local long={}
for i=1,120 do long[i]='Long pickup location '..i..' - Stranglethorn Vale' end
respond({kind='zone',zone=16591,name='Riverglades',quests={},counts=emptyCounts,rows={{id=1,pickups=long,route={destination=2,reason='turn-in',hops=1}}}})
click(pickups)
check(scroll.child.height<=scroll.height,'many sources keep the pickup row compact')
check(rows()[1].text.text:find('location 1 -',1,true) and not rows()[1].text.text:find('location 120',1,true),'only primary source appears in list')
local pickupHover, savedAddLine={},GameTooltip.AddLine
GameTooltip.AddLine=function(_,text) pickupHover[#pickupHover+1]=text end
rows()[1].scripts.OnEnter(rows()[1])
GameTooltip.AddLine=savedAddLine
check(#pickupHover==10 and pickupHover[10]:find('+115 more',1,true),'source hover is bounded with omitted count')
-- Filter through the real controls; gather every scrollable row, not just the
-- initial viewport. No filter click should schedule another planner request.
local filterButton=control('Status: Not completed  v')
local function selectFilter(text)
    click(filterButton)
    assert(menuChoices[text], 'missing filter choice').action()
end
local function filterSelected(text)
    click(filterButton)
    return menuChoices[text].selected()
end
check(not filterButton:IsShown(),'status filters hidden in outside pickups')
local filtered={kind='zone',zone=16591,name='Riverglades',level=40,rows=inbound.rows,quests={},
    counts={active=1,available=1,future=1,ready=1,completed=1}}
for id,status in ipairs({'active','available','future','ready','completed'}) do
    P.records[id]={name='Test '..status,level=40,minimum=35}
    filtered.quests[id]={id=id,status=status,destination='zone quest'}
end
click(refresh); respond(filtered); click(zoneQuests)
local function listed()
    local texts={}
    for offset=0,scroll.child.height,40 do
        scroll:SetVerticalScroll(math.min(offset,math.max(0,scroll.child.height-scroll.height)))
        for _,row in ipairs(rows()) do if row:IsShown() then texts[row.text.text]=true end end
    end
    local result={}; for text in pairs(texts) do result[#result+1]=text end
    return table.concat(result,'\n')
end
local filterRequests=requests
local text=listed()
check(filterButton:IsShown() and filterSelected('Not completed'),'not-completed filter selected by default')
check(filterButton.points[1][3]==zoneQuests.points[1][3] and filterButton.points[1][2]>=310,
    'status dropdown shares the tab row without covering tabs')
check(not text:find('Test completed',1,true) and text:find('Test ready',1,true),'default hides turned-in quests but retains ready quests')
selectFilter('All'); text=listed()
check(text:find('Test completed',1,true),'All restores completed history')
selectFilter('Active'); text=listed()
check(text:find('Test active',1,true) and text:find('Test ready',1,true),'Active includes active and ready-to-turn-in quests')
check(not text:find('Test available',1,true) and not text:find('Test future',1,true) and not text:find('Test completed',1,true),'Active excludes other statuses')
check(scroll:GetHeight()==296,'status dropdown shares tabs row and gives list more space')
selectFilter('Available'); text=listed()
check(text:find('Test available',1,true) and not text:find('Test active',1,true) and not text:find('Test future',1,true),'Available shows only available quests')
selectFilter('Locked'); text=listed()
check(text:find('Test future',1,true) and not text:find('Test available',1,true) and not text:find('Test completed',1,true),'Locked shows only future quests')
check(requests==filterRequests,'filter changes never trigger a new quest scan')
check(scroll:GetVerticalScroll()==0,'short filtered result resets to top')
click(pickups)
check(not filterButton:IsShown() and scroll:GetHeight()==296,'tabs share compact header without moving the list')
click(zoneQuests)
check(filterSelected('Locked'),'tab switch preserves selected filter')
click(refresh)
check(not filterButton:IsShown(),'filters hidden during pending refresh')
respond(filtered)
check(filterSelected('Locked') and listed():find('Test future',1,true),'refresh preserves filter and renders new data')
local noLocked={kind='zone',zone=16591,name='Riverglades',level=40,rows={},
    quests={{id=5,status='completed',destination='zone quest'}},
    counts={active=0,available=0,future=0,ready=0,completed=1}}
click(refresh); respond(noLocked)
check(rows()[1].text.text:find('No quests match this filter',1,true),'empty filter distinguished from empty zone')
selectFilter('All')
check(rows()[1].text.text:find('Test completed',1,true),'All recovers from empty filtered results')
selectFilter('Not completed')
local reopenRequests=requests
local reopenScroll=scroll:GetVerticalScroll()
click(panel.CloseButton); click(launcher)
check(not pending and requests==reopenRequests and scroll:GetVerticalScroll()==reopenScroll,'reopening preserves cached page and scroll position')
check(filterSelected('Not completed') and not listed():find('Test completed',1,true),'filter retained after closing and reopening')
click(best); respond(recommendations)
check(not filterButton:IsShown(),'filters do not affect recommendations')
click(rows()[1]); respond(filtered)
check(filterSelected('Not completed'),'filter retained when choosing another zone')
-- Level changes invalidate once; hidden windows remain idle until next opened.
local beforeLevel=invalidations
events.scripts.OnEvent(events,'PLAYER_LEVEL_UP',41)
check(invalidations==beforeLevel+1 and pending.command=='zone','visible level-up refreshes current query')
respond(filtered)
click(panel.CloseButton)
events.scripts.OnEvent(events,'PLAYER_LEVEL_UP',42)
check(not pending,'hidden level-up does no scanning')
click(launcher); check(pending~=nil,'opening after level-up requests new snapshot'); respond(filtered)
uiCombat=true
events.scripts.OnEvent(events,'PLAYER_LEVEL_UP',43)
check(not pending,'level-up refresh deferred during combat')
uiCombat=false
events.scripts.OnEvent(events,'PLAYER_REGEN_ENABLED')
check(pending~=nil,'deferred refresh resumes after combat'); respond(filtered)
-- Clickable outside rows pass the correct source, cycle sources, and keep the
-- current cached page when opening the map temporarily hides the panel.
local shownLocation, pinCleared, mapFails
P.ShowPickup=function(_,location) shownLocation=location; if mapFails then return false,'Map blocked' end; return true end
P.ClearMapPin=function() pinCleared=true; return true end
local locations={{label='Travel Giver - Desolace',x=44.5,y=55},{label='STV source'}}
filtered.rows={{id=1,pickups={'Giver - Desolace'},locations=locations,route={destination=2,reason='turn-in',hops=1}}}
click(refresh); respond(filtered); click(pickups)
local mapRequests=requests
check(rows()[1].mouse and rows()[1].pickup,'outside quest with coordinates clickable')
check(rows()[1].text.text:find('Travel Giver - Desolace (44.5, 55.0)',1,true),'displayed source and coordinates match first map target')
click(rows()[1])
check(shownLocation==locations[1] and not panel:IsShown(),'click opens first known pickup map and dismisses panel')
click(launcher)
check(requests==mapRequests and not pending,'return from map preserves cached outside list')
click(rows()[1]); check(shownLocation==locations[2],'second click cycles another pickup location')
click(launcher); click(control('Clear map pin')); check(pinCleared,'clear button removes owned pin')
mapFails=true; click(rows()[1])
check(panel:IsShown(),'map failure keeps panel open')
local mapError=false
for _,f in ipairs(frames) do if f.parent==panel and f.text=='Map blocked' then mapError=true end end
check(mapError,'map failure explained in panel')
rows()[1].scripts.OnClick(rows()[1],'RightButton')
check(pending.command=='chain' and pending.argument=='1','right-click outside quest requests its chain')
local chainData={kind='chain',id=1,level=40,rows={
    {id=1,status='available',depth=0,prerequisites={},optional=true,zoneName='Desolace'},
    {id=2,status='future',depth=1,from=1,prerequisites={{id=1,exact=true}},zoneName='Riverglades',exclusive=true}}}
respond(chainData)
check(rewardWatch==chainData.rows and rewardChanged,'reward loading only watches opened chain')
local chainText=listed()
check(chainText:find('Optional breadcrumb',1,true) and chainText:find('Follows:',1,true),'chain links and optional lead-in visible')
check(chainText:find('Requires all completed:',1,true) and chainText:find('exact quest required',1,true),'additional requirements visible')
check(chainText:find('XP estimate at your level: 2500',1,true) and chainText:find('Money: 1g 23s 45c',1,true),'XP and money rewards displayed')
check(chainText:find('Guaranteed items: Reward sword',1,true) and chainText:find('Choose one: Choice shield; Choice staff',1,true),'guaranteed and choice rewards distinguished')
check(chainText:find('+250 Stormwind',1,true),'base reputation reward visible')
local rewardScroll=scroll:GetVerticalScroll()
rewardChanged()
check(scroll:GetVerticalScroll()==rewardScroll,'client reward updates preserve scroll')
click(rows()[1]); check(rewardRetries==1,'clicking chain step retries its client rewards')
local chainRequests=requests
click(panel.CloseButton); check(not rewardWatch,'closing chain stops reward requests and watcher')
click(launcher)
check(requests==chainRequests and rewardWatch==chainData.rows,'reopening cached chain avoids planner scan and resumes reward watcher')
local chainStarts,chainStops,chainChecks=rewardStarts,rewardStops,requests
for i=1,100 do events.scripts.OnEvent(events,'QUEST_LOG_UPDATE') end
timers[#timers].callback()
check(requests==chainChecks and rewardStarts==chainStarts and rewardStops==chainStops,'unchanged log burst neither queries nor restarts chain rewards')
events.scripts.OnEvent(events,'QUEST_TURNED_IN',777)
timers[#timers].callback(); respond(chainData)
check(rewardStarts==chainStarts and rewardStops==chainStops,'unchanged chain result keeps existing reward watcher')
local changedChain={kind='chain',id=1,level=40,rows={
    {id=1,status='ready',depth=0,prerequisites={},optional=true,zoneName='Desolace'},chainData.rows[2]}}
logStamp='1:ready'
events.scripts.OnEvent(events,'QUEST_WATCH_UPDATE',1)
timers[#timers].callback(); respond(changedChain)
check(rewardStarts==chainStarts and rewardStops==chainStops,'readiness-only chain change keeps reward queue running')
rewardChanged()
check(listed():find('Ready to turn in',1,true),'existing reward callback renders the latest chain state')
logStamp='1:active'
timers={} -- Isolate the subsequent event-burst scenario.
click(control('Back to pickups'))
check(not rewardWatch and pending.command=='zone' and pending.argument=='16591','back returns to original outside zone and stops reward work')
respond(filtered)

-- Live updates coalesce event bursts, preserve scroll/filter and stop while
-- hidden or in combat. No polling remains after the finite refresh.
click(zoneQuests); selectFilter('All')
scroll:SetVerticalScroll(80)
local liveRequests,oldDirty=requests,dirty
events.scripts.OnEvent(events,'QUEST_ACCEPTED',123)
events.scripts.OnEvent(events,'QUEST_LOG_UPDATE')
check(requests==liveRequests and dirty==oldDirty,'notifications alone do not invalidate cached pages')
check(#timers==1 and timers[1].delay>=1,'event burst coalesced while Forever turn-in state settles')
timers[1].callback()
check(pending and requests==liveRequests+1,'one visible status request per event burst')
check(rows()[1]:IsShown() and filterButton:IsShown() and refresh.enabled,'background status refresh leaves list and controls usable')
local running=pending
events.scripts.OnEvent(events,'QUEST_LOG_UPDATE')
timers[#timers].callback()
check(pending==running and requests==liveRequests+1,'settlement during a running query does not cancel its database build')
respond(filtered)
check(scroll:GetVerticalScroll()==80 and filterSelected('All'),'live refresh preserves scroll and filter')
events.scripts.OnEvent(events,'QUEST_REMOVED',123)
local cancelledTimer=timers[#timers]
click(panel.CloseButton)
check(cancelledTimer.cancelled,'closing cancels scheduled status refresh')
local hiddenTimers=#timers
local hiddenReads=logReads
events.scripts.OnEvent(events,'QUEST_TURNED_IN',123)
for i=1,1000 do events.scripts.OnEvent(events,'QUEST_LOG_UPDATE') end
check(#timers==hiddenTimers and not pending,'hidden quest changes perform no planning or timer work')
check(logReads==hiddenReads,'hidden notification burst performs no quest-log probes')
click(launcher); check(not pending,'reopening retains list while recent changes settle')
check(#timers==hiddenTimers+1,'opening after a hidden event schedules one settlement check')
timers[#timers].callback(); respond(filtered)
hiddenTimers=#timers
uiCombat=true
logStamp='1:ready'
events.scripts.OnEvent(events,'QUEST_WATCH_UPDATE',123)
check(not pending and #timers==hiddenTimers,'quest refresh waits during combat')
uiCombat=false; events.scripts.OnEvent(events,'PLAYER_REGEN_ENABLED')
check(not pending,'combat end schedules a probe instead of immediately reloading the list')
timers[#timers].callback(); respond(filtered)

-- A thousand routine notifications across twenty windows should produce only
-- twenty small probes, with zero planner queries, redraws or reward restarts.
local restrictedRequests=requests
logStamp=nil
events.scripts.OnEvent(events,'QUEST_TURNED_IN',777)
timers[#timers].callback()
check(requests==restrictedRequests and not pending,'restricted log state retains current results without a query')
logStamp='1:ready'
events.scripts.OnEvent(events,'QUEST_LOG_UPDATE')
timers[#timers].callback(); respond(filtered)
check(requests==restrictedRequests+1,'next readable event preserves and processes the deferred turn-in')
local noisyRequests,noisyDirty,noisyReads=requests,dirty,logReads
local noisyText=rows()[1].text.textSets
local noisyStarts,noisyStops=rewardStarts,rewardStops
for burst=1,20 do
    for i=1,50 do events.scripts.OnEvent(events,i%2==0 and 'QUEST_LOG_UPDATE' or 'QUEST_WATCH_UPDATE',123) end
    timers[#timers].callback()
end
check(logReads-noisyReads==20,'1000 routine notifications coalesce into 20 bounded probes')
check(requests==noisyRequests and dirty==noisyDirty,'unchanged probes leave all cached queries valid')
check(rows()[1].text.textSets==noisyText,'unchanged probes perform zero row redraws')
check(rewardStarts==noisyStarts and rewardStops==noisyStops,'unchanged probes do not touch reward loading')

-- Use the scroll position at completion, and anchor by quest if statuses move
-- rows. Do not pull the player back to where a background query started.
local function topAnchor()
    local top=scroll:GetVerticalScroll()
    for _,r in ipairs(rows()) do
        local offset=-(r.points[1] and r.points[1][5] or 0)
        if r:IsShown() and offset<=top and offset+r.height>top then return r.text.text,top-offset end
    end
end
events.scripts.OnEvent(events,'QUEST_TURNED_IN',777)
timers[#timers].callback()
scroll:SetVerticalScroll(30)
local anchorText,anchorOffset=topAnchor()
local reordered={kind='zone',zone=16591,name='Riverglades',level=40,rows=filtered.rows,counts=filtered.counts,
    quests={filtered.quests[5],filtered.quests[1],filtered.quests[2],filtered.quests[3],filtered.quests[4]}}
respond(reordered)
local afterText,afterOffset=topAnchor()
check(anchorText and afterText==anchorText and afterOffset==anchorOffset,'changed list preserves the quest being read after scrolling during a query')
click(refresh); respond(filtered)

-- Verbose detour data stays out of the compact list; full chain remains on right-click.
filtered.rows[1].groups={{key='405:npc:1',zoneName='Desolace',giver='Travel Giver'}}
filtered.rows[1].detour={count=4,minimum=45,rewards={'Destination quest - Choice: Useful sword'}}
click(pickups)
local detourText=listed()
check(detourText:find('Travel Giver - Desolace',1,true),'compact source names giver and zone')
check(not detourText:find('Potential:',1,true),'detour destination count omitted from list')
check(not detourText:find('up to level',1,true) and not detourText:find('Extra prerequisites',1,true),'verbose path requirements omitted from list')
check(not detourText:find('Useful sword',1,true) and detourText:find('~2500',1,true),'pickup XP replaces verbose reward examples')
filtered.rows[1].route.hops=0
P.following={[1]={2}}
click(zoneQuests); click(pickups)
check(listed():find('Chain',1,true),'direct destination with known follow-up still marked as chain')
P.following=nil
local savedRead=R.Read
R.Read=function() return {} end
click(zoneQuests); click(pickups)
check(listed():find('Single',1,true) and listed():find('|cffbb88ff?|r',1,true),'standalone pickup and unknown XP remain explicit')
R.Read=savedRead
filtered.rows[1].route.hops=1

-- Best-zone reward estimates never start client loading until explicitly asked.
local startsBeforeGold=rewardStarts
click(best)
local estimate={kind='next',level=40,rows={{zone=16591,name='Riverglades',total=2,available=2,active=0,
    rewardPlan={ids={1,2},starts=1,future=1,minimum=45,omitted=2,levelLow=44,levelHigh=50}}}}
respond(estimate)
check(rewardStarts==startsBeforeGold,'Best zones does not automatically request gold')
local estimateText=listed()
check(estimateText:find('[44~50]',1,true),'compact quest-level range appears beside zone name')
check(estimateText:find('XP_Icon',1,true) and estimateText:find('~5000',1,true),'compact XP icon shows estimated combined total')
check(estimateText:find('UI-GoldIcon',1,true) and estimateText:find('?',1,true),'missing gold stays visibly unknown beside coin icon')
check(not estimateText:find('Reward plan',1,true) and not estimateText:find('Net gold',1,true)
    and not estimateText:find('Potential follow',1,true) and not estimateText:find('up to level',1,true),'verbose plan warnings removed from main rows')
check(estimateText:find('~Level 41 (25%)',1,true),'compact projected level remains visible')
check(estimateText:find('Quests: Available:',1,true) and estimateText:find('Total:',1,true)
    and estimateText:find('In your log:',1,true),'compact row retains only requested quest counts')
local hoverLines={}
local oldAddLine=GameTooltip.AddLine
GameTooltip.AddLine=function(_,text) hoverLines[#hoverLines+1]=text end
local hoverRequests,hoverStarts=requests,rewardStarts
rows()[1].scripts.OnEnter(rows()[1])
check(table.concat(hoverLines,'\n'):find('Quest XP: 5000 (1/2 known)',1,true),'coverage and reward breakdown move to native hover tooltip')
check(requests==hoverRequests and rewardStarts==hoverStarts,'hover breakdown does no planning or reward loading')
GameTooltip.AddLine=oldAddLine
local sortRequests,sortStarts=requests,rewardStarts
click(control('XP'))
check(sortMode=='xp' and not control('XP').enabled and QuestOverlapCharDB.bestSort=='xp','XP sort selection and preference persist')
check(listed():find('AvailableQuestIcon',1,true),'XP sort marks its leading result without extra text')
click(control('Gold'))
check(sortMode=='money' and not control('Gold').enabled,'gold sort uses known money totals')
click(control('Quests'))
check(sortMode=='quests' and not control('Quests').enabled,'quest sort restores ordinary ranking')
check(requests==sortRequests and rewardStarts==sortStarts,'sorting starts no planner queries or reward lookups')
click(control('XP'))
local gold=control('Load rewards')
local goldRequests=requests
click(gold)
check(rewardTotalsOnly and #rewardWatch==2 and not gold.enabled,'Load rewards starts one explicit totals-only queue')
local goldTimers=#timers
for i=1,100 do rewardChanged() end
rewardChanged(true)
check(#timers==goldTimers+1,'reward response bursts coalesce into one display update')
timers[#timers].callback()
check(requests==goldRequests and gold.enabled,'reward updates do not requery quest lists and re-enable the button')
rewardChanged()
local pendingGoldTimer=timers[#timers]
click(panel.CloseButton)
check(pendingGoldTimer.cancelled and not rewardWatch,'closing cancels pending gold redraw and loader')
local startsAfterGold=rewardStarts
local progressBeforeOpen=progressReads
click(launcher)
check(requests==goldRequests and rewardStarts==startsAfterGold,'reopening cached Best zones does not reload quests or restart gold requests')
check(progressReads==progressBeforeOpen+1,'reopening samples current XP progress without reloading quests')
click(rows()[1])
if pending then respond(filtered) end

-- Simulate a fresh login by reloading the UI with only saved preferences.
-- No quest result is serialized; restoration always requests current state.
click(zoneQuests); selectFilter('Available')
panel.centerX,panel.centerY=1100,600
local drag
for _,f in ipairs(frames) do if f.parent==panel and f.scripts.OnDragStop then drag=f end end
drag.scripts.OnDragStop(drag)
check(QuestOverlapCharDB.position.x==140 and QuestOverlapCharDB.position.y==60,'drag stop saves panel center offset')
events.scripts.OnEvent(events,'PLAYER_LOGOUT')
check(QuestOverlapCharDB.command=='zone' and QuestOverlapCharDB.argument=='16591','selected zone saved per character')
check(QuestOverlapCharDB.filter=='available' and QuestOverlapCharDB.zoneMode=='quests','status filter and zone tab saved')
check(not QuestOverlapCharDB.rows and not QuestOverlapCharDB.quests,'saved preferences contain no quest snapshots')
local finalPool=#rows()
click(panel.CloseButton); cached={}
assert(loadfile('QuestOverlap/UI.lua'))('QuestOverlap',Q)
events=frames[#frames]; events.scripts.OnEvent(events,'ADDON_LOADED','QuestOverlap')
click(named.LibDBIcon10_QuestOverlap)
panel=named.QuestOverlapPanel
check(pending.command=='zone' and pending.argument=='16591','fresh login restores zone and requests fresh statuses')
check(panel.points[1][4]==140 and panel.points[1][5]==60,'fresh login restores panel position')
respond(filtered)
filterButton=control('Status: Available  v')
check(filterSelected('Available'),'fresh login restores status filter')
check(QuestOverlapCharDB.bestSort=='xp','fresh login retains the selected Best zones sort')
for _,f in ipairs(frames) do
    if f.parent==panel and f.kind=='ScrollFrame' then scroll=f end
    if f.parent==panel and f.kind=='EditBox' then search=f end
end
click(control('Best zones')); respond(estimate)
check(sortMode=='xp' and not control('XP').enabled,'fresh login applies saved XP sort to Best zones')
click(rows()[1])
if pending then respond(filtered) end
click(control('Outside pickups'))
rows()[1].scripts.OnClick(rows()[1],'RightButton'); respond(chainData)
events.scripts.OnEvent(events,'PLAYER_LOGOUT')
check(QuestOverlapCharDB.command=='zone' and QuestOverlapCharDB.zoneMode=='pickups','chain preview saves its outside-pickup return page')
click(control('Choose zone')); respond({kind='zones',rows=P.FindZones(''),search=''})
search:SetText('River'); search.scripts.OnTextChanged(search,true)
events.scripts.OnEvent(events,'PLAYER_LOGOUT')
check(QuestOverlapCharDB.search=='River' and QuestOverlapCharDB.command=='zones','zone search and picker view saved')
click(panel.CloseButton); cached={}
assert(loadfile('QuestOverlap/UI.lua'))('QuestOverlap',Q)
events=frames[#frames]; events.scripts.OnEvent(events,'ADDON_LOADED','QuestOverlap')
click(named.LibDBIcon10_QuestOverlap)
panel=named.QuestOverlapPanel
check(pending.command=='zones','fresh login restores zone picker')
for _,f in ipairs(frames) do if f.parent==panel and f.kind=='EditBox' then search=f end end
check(search:GetText()=='River','fresh login restores search text')
respond({kind='zones',rows=P.FindZones(''),search=''})
for _,f in ipairs(frames) do if f.parent==panel and f.kind=='ScrollFrame' then scroll=f end end
local function guideData(state)
    local data={kind='guide',route='pickup',faction='Horde',level=55,completed=0,xp=100,xpKnown=1,remaining=8,nextStep=1,rows={}}
    for i=1,8 do data.rows[i]={id=4902+i,name=i==1 and "Warlord's Command" or 'Kibler quest',status=i==1 and state or 'future',
        level=60,minimum=55,xp=i==1 and 100 or nil,pickupText='Kargath giver',turninText='Kargath turn-in',note='Dungeon directions',
        stop=1,stopText='Pick up: Kargath giver',locations={{label='Pickup',map=1,area=3,x=5,y=47,purpose='Pickup'}},
        turnins={{label='Turn-in',map=1,area=3,x=6,y=48,purpose='Turn in'}}} end
    return data
end
local beforeGuideRewards=rewardStarts
click(control('Onyxia guide'))
check(pending.command=='onyxia' and pending.argument=='pickup','Onyxia button opens pickup route')
respond(guideData('available'))
check(rewardStarts==beforeGuideRewards and not rewardWatch,'guide never starts reward requests')
local guideText=listed()
check(guideText:find('Stop 1',1,true) and guideText:find('Pick up: Kargath giver',1,true),'pickup stops and directions displayed')
check(guideText:find('XP_Icon:14|t |cffbb88ff?',1,true),'unknown XP displayed beside reused XP icon')
check(not guideText:find('Dungeon directions',1,true) and not guideText:find('pin:',1,true),'long directions and coordinates removed from main list')
check(control('Next step'):IsShown() and not control('Zone quests'):IsShown(),'guide uses its own controls')
check(control('Clear map pin').points[1][2]==420,'guide map control avoids route and next buttons')
click(control('Next step')); check(scroll:GetVerticalScroll()>0,'next step jumps past overview')
local guideRow
for _,row in ipairs(rows()) do if row:IsShown() and row.guide and row.guide.id==4903 then guideRow=row; break end end
check(guideRow~=nil,'next step is visible')
check(guideRow.text.text:find('AvailableQuestIcon',1,true) and guideRow.text.text:find('[60]',1,true),'available quest icon and quest level visible')
check(guideRow.text.wordWrap==false and select(2,guideRow.text.text:gsub('\n',''))==1 and guideRow.height==52,'guide quest has exactly two unwrapped lines')
local guideHover,guideAddLine={},GameTooltip.AddLine
GameTooltip.AddLine=function(_,line) guideHover[#guideHover+1]=line end
guideRow.scripts.OnEnter(guideRow)
GameTooltip.AddLine=guideAddLine
local guideDetails=table.concat(guideHover,'\n')
check(guideDetails:find("Warlord's Command [4903]",1,true) and guideDetails:find('Requires level 55',1,true),'hover retains name, ID and minimum level')
check(guideDetails:find('Dungeon directions',1,true) and guideDetails:find('Turn in: Kargath turn-in',1,true),'hover retains route instructions and both handoffs')
check(guideDetails:find('Pickup pin: Pickup (5.0, 47.0)',1,true) and guideDetails:find('Turn-in pin: Turn-in (6.0, 48.0)',1,true),'hover retains both map positions')
for _,line in ipairs(guideHover) do check(type(line)=='string' and line~='0','hover has no stray string-substitution count') end
mapFails=false; shownLocation=nil
local guideScroll,guideRequests=scroll:GetVerticalScroll(),requests
guideRow.scripts.OnClick(guideRow,'RightButton')
check(shownLocation.purpose=='Turn in' and panel:IsShown(),'right-click opens turn-in map and keeps guide open')
guideRow.scripts.OnClick(guideRow,'LeftButton')
check(shownLocation.purpose=='Pickup' and panel:IsShown(),'left-click opens pickup map and keeps guide open')
check(scroll:GetVerticalScroll()==guideScroll and requests==guideRequests and not pending,'map clicks preserve scroll and cached guide without a query')
mapFails=true; guideRow.scripts.OnClick(guideRow,'LeftButton')
check(panel:IsShown() and scroll:GetVerticalScroll()==guideScroll,'map failure keeps guide and position intact')
mapFails=false
scroll:SetVerticalScroll(0)
check(rows()[1].mouse and rows()[1].tip and rows()[1].text.wordWrap==false,'compact route overview accepts hover without a click action')
check(rows()[1].tip[1]:find('Availability is predicted',1,true),'route overview preserves availability and XP notes on hover')
events.scripts.OnEvent(events,'QUEST_ACCEPTED',4903)
timers[#timers].callback(); check(pending and pending.command=='onyxia','acceptance schedules guide refresh')
respond(guideData('active'))
check(listed():find('In your log',1,true),'accepted guide quest visibly marked')
check(listed():find('Turn in: Kargath turn-in',1,true),'accepted quest shows its hand-in destination')
events.scripts.OnEvent(events,'QUEST_TURNED_IN',4903)
timers[#timers].callback(); respond(guideData('completed'))
check(listed():find('Completed',1,true) and listed():find('ReadyCheck-Ready',1,true),'completed guide quest visibly marked with check icon')
click(control('Route: Pickup route  v'))
check(menuChoices['Pickup route'].selected() and menuChoices['LBRS extras'],'Horde route dropdown includes extras and current selection')
menuChoices['Attunement'].action(); local full=guideData('ready'); full.route='attunement'; respond(full)
check(listed():find('Ready to turn in',1,true),'ready state distinguished from merely accepted')
click(control('Refresh'))
local longGuide=guideData('unknown'); longGuide.route='attunement'
longGuide.rows[1].name=string.rep('Long name ',40)..'\nsecond name line'
longGuide.rows[1].pickupText=string.rep('Long giver ',40)..'\nsecond location line'
longGuide.rows[1].note=string.rep('Long instructions\n',40)
longGuide.rows[1].locations={}
longGuide.rows[1].reason='Missing history'; longGuide.rows[1].optional=true
respond(longGuide); click(control('Next step'))
for _,row in ipairs(rows()) do if row:IsShown() and row.guide and row.guide.id==4903 then guideRow=row; break end end
check(select(2,guideRow.text.text:gsub('\n',''))==1 and guideRow.height==52,'long names and multiline locations cannot expand compact quest rows')
check(guideRow.text.text:find('Check status',1,true),'unknown status remains distinct')
guideDetails=table.concat(guideRow.tip,'\n')
check(guideDetails:find(longGuide.rows[1].name,1,true) and guideDetails:find(longGuide.rows[1].note,1,true),'hover keeps full long name and multiline instructions')
check(guideDetails:find('Missing history',1,true) and guideDetails:find('Optional LBRS extra',1,true),'hover retains eligibility and optional-quest information')
check(guideDetails:find('Pickup pin: coordinates unavailable',1,true),'unknown map location explained on hover')
shownLocation=nil; click(guideRow)
check(panel:IsShown() and shownLocation==nil,'missing pickup coordinates keep guide open without a map call')
click(control('Best zones')); if pending then respond(estimate) end
for _,row in ipairs(rows()) do if row:IsShown() then check(row.text.wordWrap==true,'recycled rows restore wrapping outside guide') end end
Q.OpenOnyxia('attunement'); if pending then respond(full) end
click(control('Route: Attunement  v')); menuChoices['Winterfall'].action()
local winter=guideData('available'); winter.route='winterfall'; respond(winter)
events.scripts.OnEvent(events,'PLAYER_LOGOUT')
check(QuestOverlapCharDB.command=='onyxia' and QuestOverlapCharDB.argument=='winterfall','guide route saved per character')
click(panel.CloseButton); cached={}
assert(loadfile('QuestOverlap/UI.lua'))('QuestOverlap',Q)
events=frames[#frames]; events.scripts.OnEvent(events,'ADDON_LOADED','QuestOverlap')
Q.ToggleUI(); panel=named.QuestOverlapPanel
check(pending.command=='onyxia' and pending.argument=='winterfall','fresh login restores chosen guide route')
respond(winter)
Q.OpenOnyxia('attunement'); full.faction='Alliance'; respond(full)
click(control('Route: Attunement  v'))
check(not menuChoices['LBRS extras'],'Horde-only extras hidden from Alliance')
check(rewardStarts==beforeGuideRewards,'all guide interactions remain free of reward requests')
print('QuestOverlap UI: '..checks..' checks passed; '..finalPool..' pooled rows for 503 zones.')
