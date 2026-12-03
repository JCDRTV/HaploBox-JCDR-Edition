-- Loaded after all JCDRbox and Leveling Guide modules via the TOC.
local HB=HaploBox
local M=HB.LevelingGuideModules
local api=M.LiveEvents.native()
if M.LiveEvents.attach(HB,M,api,CreateFrame) then
    HB.LevelingGuide.RegisterRoute(M.PilotRoute.revision,M.PilotRoute.route)
    M.PilotUI.attach(HB,M,api,CreateFrame,UIParent,SlashCmdList,_G)
end
