-- Independent two-quest smoke route. Public game facts, no Zygor code/data.
-- https://www.forever-xp.com/quests/179/ ; https://forever-xp.com/quests/170/
local P={revision="crv-pilot-v1",title="Coldridge Valley pilot"}
P.route={
    {id="crv179-accept",kind="ACCEPT",questID=179,title="Accept Dwarven Outfitters",instruction="Sten Stoutarm (29.9, 71.2).",mapID=1426,x=29.9,y=71.2},
    {id="crv179-objective",kind="OBJECTIVE",questID=179,title="Dwarven Outfitters",instruction="Collect 8 Tough Wolf Meat per character.",questType="COLLECT"},
    {id="crv179-turnin",kind="TURNIN",questID=179,title="Turn in Dwarven Outfitters",instruction="Return to Sten Stoutarm (29.9, 71.2).",mapID=1426,x=29.9,y=71.2},
    {id="crv170-accept",kind="ACCEPT",questID=170,title="Accept A New Threat",instruction="Balir Frosthammer (29.7, 71.2).",mapID=1426,x=29.7,y=71.2},
    {id="crv170-objective",kind="OBJECTIVE",questID=170,title="A New Threat",instruction="Defeat 6 Rockjaw Troggs and 6 Burly Rockjaw Troggs.",questType="KILL"},
    {id="crv170-turnin",kind="TURNIN",questID=170,title="Turn in A New Threat",instruction="Return to Balir Frosthammer (29.7, 71.2).",mapID=1426,x=29.7,y=71.2}
}
return P
