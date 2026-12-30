-- ForeverReload: Ctrl+Shift+R reloads the UI, in or out of combat.
-- Meant as a quick way out of the WoW Forever graphics restart loop on zoning.
-- Acts on key press, not release, so a brief moment of window focus is enough.
local KEY='CTRL-SHIFT-R'
local button=CreateFrame('Button','ABRForeverReload',UIParent)
button:RegisterForClicks('AnyDown')
button:SetScript('OnClick',function() ReloadUI() end)
local ev=CreateFrame('Frame')
local bound=false
local function bind()
 if bound or InCombatLockdown() then return end -- retried when combat ends
 SetOverrideBindingClick(button,true,KEY,'ABRForeverReload','LeftButton')
 bound=true
 ev:UnregisterAllEvents()
end
ev:RegisterEvent('PLAYER_LOGIN')
ev:RegisterEvent('PLAYER_REGEN_ENABLED')
ev:SetScript('OnEvent',bind)
bind() -- as early as possible, before the world is on screen
