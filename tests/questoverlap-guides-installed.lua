local T = ...
local Q, check, same = T.Q, T.check, T.same
assert(loadfile('QuestOverlap/Guides.lua'))('QuestOverlap',Q)
local G = Q.Guides
T.setLevel(55); T.setRace(2)
local all = {}
for _, route in pairs(G.routes) do
    for _, step in ipairs(route) do
        for _, id in ipairs(type(step[1]) == 'table' and step[1] or {step[1]}) do
            all[id]=true
            check(Q.db.QueryQuestSingle(id,'name')~=nil,'installed guide quest exists: '..id)
        end
    end
end
local function clear()
    for id in pairs(all) do T.on[id],T.ready[id],T.completed[id]=nil,nil,nil end
end
clear()
local records=Q.Planner.records
Q.Planner.records=nil
local h=Q.Planner.Query('onyxia','attunement',55)
same(Q.Planner.records,nil,'cold guide query does not build all-zone indexes')
Q.Planner.records=records
same(#h.rows,15,'installed Horde route includes Forever introduction')
same(h.rows[1].status,'available','installed Blood and Thunder introduction available at 55')
local needsIntro=Q.db.QueryQuestSingle(4903,'availableStartingWith')==98325
same(h.rows[2].status,needsIntro and 'future' or 'available','Warlord command respects installed introduction requirement')
T.on[98325]=true
same(G.Query(55,'attunement').rows[2].status,'available','Warlord command available after accepting introduction')
same(h.rows[2].locations[1].id,9077,'Goretooth pickup pin uses installed NPC')
same(h.rows[2].locations[1].area,3,'Goretooth pickup in Badlands')
same(h.rows[13].status,'future','Axtroz locked before skull prerequisites')
for _,id in ipairs({6582,6583}) do T.completed[id]=true end
same(G.Query(55,'attunement').rows[13].status,'future','two skull hand-ins insufficient for Axtroz')
T.completed[6584]=true
same(G.Query(55,'attunement').rows[13].status,'available','three skull hand-ins unlock Axtroz')
clear(); T.on[4903]=true
local p=G.Query(55,'pickup')
local picked; for _,row in ipairs(p.rows) do if row.id==4903 then picked=row end end
check(picked and picked.status=='active' and picked.stopText:find('already in your log',1,true),'installed acceptance reflected in route')
T.ready[4903]=true; p=G.Query(55,'pickup')
check(p.rows[1].id==4903 and p.rows[1].status=='ready','installed readiness moves required hand-in first')
clear(); T.setRace(1)
local a=G.Query(55,'attunement')
same(#a.rows,16,'installed Alliance has all sixteen handoffs')
same(a.rows[1].status,'available','Alliance starter available')
same(#a.rows[10].locations,0,'item-started BRD note has no invented fixed pin')
same(#a.rows[8].turnins,0,'invalid Windsor dungeon coordinates not mapped')
T.completed[99435]=true; a=G.Query(55,'attunement')
same(a.rows[14].status,'completed','Forever Masquerade completion recognized')
same(a.rows[15].status,'available','Forever Masquerade unlocks Dragon Eye')
clear(); T.completed[6403]=true; a=G.Query(55,'attunement')
same(a.rows[14].id,6403,'legacy completion recognized in same step')
same(a.rows[15].status,'available','legacy Masquerade unlocks Dragon Eye')
clear(); T.setLevel(47)
same(G.Query(47,'attunement').rows[1].status,'future','starter level gate retained')
clear(); T.setLevel(55); T.setRace(2)
