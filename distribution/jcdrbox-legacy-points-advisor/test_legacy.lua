local root=assert(arg[1])
HaploBox={db={}}
local HB=HaploBox
local roster={
 {guid="G1",name="Mael Ashgrove",class="DRUID",level=27},
 {guid="G2",name="Lyra Ashgrove",class="DRUID",level=28},
 {guid="G3",name="Nyra Ashgrove",class="DRUID",level=29},
 {guid="G4",name="Warrior Test",class="WARRIOR",level=24},
 {guid="G5",name="Mage Test",class="MAGE",level=10},
}
local snapshots={
 G2={skills={ALC={skill=145,cap=150},HERB={skill=150,cap=225}}},
 G3={skills={ALC={skill=140,cap=150},LW={skill=146,cap=150}}},
 G4={skills={BS={skill=200,cap=225},MIN={skill=150,cap=225}}},
 G5={skills={TAIL={skill=74,cap=75},COOK={skill=150,cap=225}}},
}
local skills={ALC={skill=142,cap=150},ENG={skill=75,cap=75}}
local team={id="A"}
local skillReads=0
HaploBoxProfessionGuide={
 GetActiveTeam=function()return team,roster end,
 GetProfessionSkills=function(g)return snapshots[g] end,
 ReadMySkills=function()skillReads=skillReads+1;return skills end,
 PROFESSIONS={ALC={name="Alchemy"},BS={name="Blacksmithing"},ENG={name="Engineering"},LW={name="Leatherworking"},
 TAIL={name="Tailoring"},HERB={name="Herbalism"},MIN={name="Mining"},COOK={name="Cooking"}},
}
function UnitGUID()return "G1" end
function UnitLevel()return 27 end
Constants={LegacyConsts={
 LEGACY_TREE_PROFESSIONS_ID=1187,LEGACY_TREE_ADVENTURE_ID=1188,
 LEGACY_POINTS_TRAIT_CURRENCY_ID=4225,LEGACY_REWARD_TRACK_FACTION_ID=2802}}
local earned,available,spent,cap=8,3,5,16
local staged=false
local rank={Well=2,Working=3,Thrill=0}
C_MajorFactions={GetCurrentRenownLevel=function(id)assert(id==2802);return earned end}
C_Traits={
 GetConfigIDByTreeID=function(id)return id+100 end,
 GetTreeCurrencyInfo=function(cfg,tree,committed)assert(tree==1187 and committed==true)
   return {{traitCurrencyID=999,quantity=99},{traitCurrencyID=4225,quantity=available,maxQuantity=cap,spent=spent}} end,
 ConfigHasStagedChanges=function()return staged end,
 GetTreeNodes=function(id)return id==1187 and {2} or {1,3}end,
 GetNodeInfo=function(_,id)return {entryIDs={id},currentRank=({rank.Well,rank.Working,rank.Thrill})[id],maxRanks=5}end,
 GetEntryInfo=function(_,eid)return {definitionID=eid}end,
 GetDefinitionInfo=function(id)return {spellID=1000+id}end,
}
C_Spell={GetSpellName=function(id)return ({[1001]="Well Rested",[1002]="Working Overtime",[1003]="Thrill of Adventure"})[id]end}
local data={}
local achievementReads=0
function GetCategoryList()return {1,2}end
function GetCategoryNumAchievements(cat)return #(data[cat] or {})end
function GetAchievementInfo(cat,i)
    achievementReads=achievementReads+1
    local x=data[cat][i];return x.id,x.name,1,x.done
end
function GetAchievementNumCriteria(id)if id==99 then return 6 end return 0 end
function GetAchievementCriteriaInfo(id,i)assert(id==99);return ({"Hall of Thanes","Ruins of Lordaeron","Wailing Caverns","The Deadmines","Shadowfang Keep","Excavation Site: Wetlands"})[i],1,i<6 end
local function noop()end
local allFrames={}
local function widget()
    local f={shown=true,scripts={},hooks={},children={},buttons={},texts={}}
    for _,k in ipairs({"SetSize","SetPoint","SetWidth","SetHeight","ClearAllPoints","SetFrameStrata","SetClampedToScreen","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetTextColor","SetJustifyH","SetJustifyV","SetScrollChild","SetVerticalScroll"})do f[k]=noop end
    function f:SetText(s)self.value=s end
    function f:GetText()return self.value end
    function f:CreateFontString()local w=widget();self.texts[#self.texts+1]=w;return w end
    function f:GetStringHeight()return 14 end
    function f:SetScript(k,fn)self.scripts[k]=fn end
    function f:HookScript(k,fn)self.hooks[k]=fn end
    function f:Show()self.shown=true;if self.scripts.OnShow then self.scripts.OnShow(self) end end
    function f:Hide()self.shown=false;if self.scripts.OnHide then self.scripts.OnHide(self) end end
    function f:IsShown()return self.shown end
    function f:RegisterEvent(k)self.registered=self.registered or {};self.registered[k]=true end
    return f
end
UIParent=widget()
CreateFrame=function(kind,name,parent)
    local f=widget();f.name=name;f.kind=kind
    allFrames[#allFrames+1]=f
    if parent then parent.children[#parent.children+1]=f end
    return f
end
HB.MenuStyle={Button=noop,HeaderTitle=noop,CloseButton=noop}
local fixed,opened
HB.WindowManager={Fixed=function(f,id)fixed=id end,Open=function()opened=true end}
SlashCmdList={}
dofile(root.."/LegacyAdvisor.lua")
local L=HB.LegacyAdvisor
assert(#L.catalog.Classes==27 and #L.catalog.Crafting==18 and #L.catalog.Dungeons==3)
local id=100
data[1]={}
for _,g in ipairs({"Classes","Crafting","Dungeons"})do
    for _,c in ipairs(L.catalog[g])do
        id=id+1
        data[1][#data[1]+1]={id=c.name=="Novice Spelunker" and 99 or id,name=c.name,
            done=c.name=="Novice Druid" or c.name=="Journeyman Blacksmith"}
    end
end
data[1][#data[1]+1]={id=999,name="Journeyman Miner",done=true}
data[2]={{id=9999,name="Novice Mage",done=true}} -- duplicate title, unknown rather than open/done
local cur=L.ReadCurrency()
assert(cur.earned==8 and cur.available==3 and cur.spent==5 and cur.cap==16)
assert(cur.ranks["Well Rested"]==2 and cur.ranks["Working Overtime"]==3 and cur.ranks["Thrill of Adventure"]==0)
assert(L.Recommend(cur)=="Well Rested 3/5")
rank.Well=5;assert(L.Recommend(L.ReadCurrency())=="Working Overtime 4/5")
rank.Working=5;assert(L.Recommend(L.ReadCurrency())=="Thrill of Adventure 1/5")
rank.Thrill=5;assert(L.Recommend(L.ReadCurrency())=="Priority build complete; review remaining perks")
available=0;assert(L.Recommend(L.ReadCurrency())=="Earn the next Legacy Point")
available=3;rank.Well=2;rank.Working=3;rank.Thrill=0
staged=true;cur=L.ReadCurrency();assert(cur.available==3 and not next(cur.ranks))
assert(L.Recommend(cur)=="Check Well Rested rank in Legacy Tree")
staged=false
local a=L.ReadChallenges()
assert(a["Novice Druid"].done==true and a["Experienced Druid"].done==false)
assert(a["Novice Mage"].ambiguous and a["Journeyman Miner"]==nil)
assert(a["Novice Spelunker"].count==5 and a["Novice Spelunker"].criteria[6].name=="Excavation Site: Wetlands")
local cb,pb=L.TeamProgress()
assert(cb.DRUID.value==29 and cb.DRUID.name=="Nyra" and cb.DRUID.cached)
assert(pb.Alchemy.value==145 and pb.Alchemy.name=="Lyra")
assert(pb.Engineering.value==75 and not pb.Engineering.cached)
assert(not pb.Herbalism and not pb.Mining and not pb.Cooking)
local m=L.BuildModel(L.ReadCurrency(),a,cb,pb)
local by={}
for _,c in ipairs(m.candidates)do assert(not by[c.name]);by[c.name]=c end
assert(by["Experienced Druid"].remaining==16 and not by["Master Druid"] and not by["Novice Druid"])
assert(by["Novice Warrior"].remaining==1 and not by["Experienced Warrior"])
assert(not by["Novice Mage"] and not by["Experienced Mage"],"ambiguous first milestone must block later")
assert(by["Journeyman Alchemist"].remaining==5 and not by["Expert Alchemist"])
assert(by["Expert Blacksmith"].remaining==25 and not by["Journeyman Blacksmith"])
assert(by["Journeyman Engineer"].needsTraining)
assert(by["Novice Spelunker"].remaining==1)
local rows=L.Rows(m,"Dungeons");assert(#rows>=9)
local before=achievementReads
L.events.scripts.OnEvent(L.events,"ACHIEVEMENT_EARNED")
assert(achievementReads==before,"hidden window must not scan")
SlashCmdList.JCDRLEGACY()
assert(fixed=="LegacyAdvisor" and opened and achievementReads>before and L.model)
local f
for _,w in ipairs(allFrames)do if w.name=="JCDRboxLegacyAdvisor" then f=w end end
assert(f and f:IsShown() and #f.lines>0)
local classButton
for _,w in ipairs(f.children)do if w.value=="Classes" then classButton=w end end
assert(classButton);classButton.scripts.OnClick()
assert(f.lines[1].value:find("Novice Warrior",1,true))
local prev=achievementReads
L.events.scripts.OnEvent(L.events,"ACHIEVEMENT_EARNED")
assert(achievementReads>prev)
SlashCmdList.JCDRLEGACY();assert(not f:IsShown())
prev=achievementReads
L.events.scripts.OnEvent(L.events,"CRITERIA_UPDATE");assert(achievementReads==prev)
local saved=Constants;Constants=nil
assert(not L.ReadCurrency().earned and not L.ReadCurrency().available)
Constants=saved
local savedCat=GetCategoryList;GetCategoryList=nil
assert(not next(L.ReadChallenges()))
GetCategoryList=savedCat
team=nil
cb,pb=L.TeamProgress();assert(not next(cb) and not next(pb))
print("Legacy Advisor PASS: native currency/cap/committed ranks, 48 unique milestone titles, dedupe, unknown/ambiguous, criteria, training gate, priority, actual window and visible-only refresh")
