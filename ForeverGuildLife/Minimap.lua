local _,F=...
local b
local function place()
    if not b then return end
    local angle=math.rad(tonumber(F.DB().minimapAngle) or 155)
    local r=Minimap:GetWidth()/2+8
    b:ClearAllPoints();b:SetPoint("CENTER",Minimap,"CENTER",r*math.cos(angle),r*math.sin(angle))
end
local function make()
    if b or not Minimap then return end
    b=CreateFrame("Button","ForeverGuildLifeMinimapButton",Minimap);b:SetSize(31,31);b:SetFrameStrata("MEDIUM");b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp");b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local t=b:CreateTexture(nil,"ARTWORK");t:SetPoint("CENTER");t:SetSize(21,21)
    local icon="Interface\\Icons\\INV_Shirt_GuildTabard_01"
    if SetPortraitToTexture then SetPortraitToTexture(t,icon) else t:SetTexture(icon) end
    local border=b:CreateTexture(nil,"OVERLAY");border:SetPoint("TOPLEFT");border:SetSize(53,53);border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetScript("OnClick",F.Toggle)
    b:SetScript("OnEnter",function(s) GameTooltip:SetOwner(s,"ANCHOR_LEFT");GameTooltip:AddLine("Forever Guild Life");GameTooltip:AddLine(F.T("Klicken: Öffnen | Ziehen: Verschieben","Click: Open | Drag: Move"),1,1,1);GameTooltip:Show() end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart",function(s) s:SetScript("OnUpdate",function()
        local x,y=Minimap:GetCenter();if not x or not y then return end
        local cx,cy=GetCursorPosition();local scale=Minimap:GetEffectiveScale();if not scale or scale==0 then return end
        local dx,dy=cx/scale-x,cy/scale-y
        local a=math.atan2 and math.atan2(dy,dx) or (dx==0 and (dy>=0 and math.pi/2 or -math.pi/2) or math.atan(dy/dx)+(dx<0 and math.pi or 0))
        F.DB().minimapAngle=math.deg(a);place()
    end) end)
    b:SetScript("OnDragStop",function(s) s:SetScript("OnUpdate",nil) end)
    place()
end
function F.ToggleMinimap()
    local db=F.DB();db.hideMinimap=not db.hideMinimap
    if db.hideMinimap then if b then b:SetScript("OnUpdate",nil);b:Hide() end else make();if b then b:Show() end end
    return not db.hideMinimap
end
local frame=CreateFrame("Frame");frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent",function() if not F.DB().hideMinimap then make() end end)

