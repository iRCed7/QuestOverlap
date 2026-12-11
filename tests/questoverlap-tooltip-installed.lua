local T=...
local Q,check,same=T.Q,T.check,T.same
T.setLevel(55);T.setRace(2)
for _,id in ipairs({8464,4802,5201,8469,9202,7831,7794,5542,5544}) do Q.IndexQuest(id) end
T.completed[975]=true -- E'ko access, using installed prerequisite semantics.
T.completed[8464]=nil
local function rows(npc)
    local out={}; for _,row in ipairs(Q.AvailableRows(npc,true)) do out[row.id]=row end
    return out
end
local winter=rows(7438)
same(winter[8464].category,'quest','real Winterfall Activity is a one-time mob objective')
same(winter[4802].category,'repeatable','real Winterfall Eko separated')
same(winter[9202].category,'repeatable','real repeatable potion writ separated despite ordinary loot')
check(not winter[5201],'ineligible repeatable remains excluded')
same(winter[4802].items,"Winterfall E'ko",'real Eko loot explanation')
local dogs=rows(8597)
same(dogs[5542].category,'quest','real Demon Dogs is a one-time objective')
same(dogs[7831].category,'loot','real one-time Mageweave donation separated from Demon Dogs')
same(dogs[7831].items,'Mageweave Cloth','real donation names common loot match')
check(not dogs[7794],'opposite faction donation excluded')
local grubs=rows(8603)
same(grubs[5544].category,'quest','real Carrion Grubbage quest-specific item stays primary')
T.completed[8464]=true
winter=rows(7438)
check(not winter[8464],'completed ordinary quest omitted')
same(winter[8469].category,'repeatable','real reputation bead turn-in unlocked and separated')
T.setRace(1)
check(not rows(7438)[5201],'level-58 Alliance repeatable excluded at level 55')
T.setLevel(58)
winter=rows(7438)
same(winter[5201].category,'repeatable','real repeatable kill objective remains separated')
T.on[4802]=true
check(not rows(7438)[4802],'accepted repeatable excluded from unaccepted tooltip suggestions')
T.on[4802],T.completed[975],T.completed[8464]=nil,nil,nil
T.setLevel(55);T.setRace(2)
