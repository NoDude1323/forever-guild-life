local _,F=...
local button
local function attach()
    local frame=CommunitiesFrame
    if not frame or (InCombatLockdown and InCombatLockdown()) then return end
    if not button then
        button=CreateFrame("Button","ForeverGuildLifeCommunityTab",frame,"BackdropTemplate")
        button:SetSize(50,50);button:SetFrameLevel(frame:GetFrameLevel()+5)
        button:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=16});button:SetBackdropBorderColor(.83,.74,.53,1)
        local bg=button:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.11,.08,.05,1)
        local icon=button:CreateTexture(nil,"ARTWORK");icon:SetPoint("TOPLEFT",5,-5);icon:SetPoint("BOTTOMRIGHT",-5,5);icon:SetTexCoord(.07,.93,.07,.93)
        icon:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01")
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        button:SetScript("OnClick",function() F.Open() end)
        button:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_LEFT");GameTooltip:SetText("Forever Guild Life");GameTooltip:AddLine(F.T("Gildenverwaltung öffnen","Open guild management"),1,1,1);GameTooltip:Show() end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local last,lowest
    local right=frame:GetRight()
    if right then
        for _,child in ipairs({frame:GetChildren()}) do
            if child~=button and child:IsShown() and child:IsObjectType("Button") then
                local x,y=child:GetLeft(),child:GetBottom()
                local w,h=child:GetSize()
                if x and y and w and h and x>=right-12 and x<=right+30 and w>=23 and w<=65 and h>=23 and h<=65 then
                    if not lowest or y<lowest then lowest=y;last=child end
                end
            end
        end
    end
    button:ClearAllPoints()
    if last then button:SetSize(math.max(50,last:GetWidth()),math.max(50,last:GetHeight()));button:SetPoint("TOP",last,"BOTTOM",0,-8)
    else button:SetSize(50,50);button:SetPoint("TOPLEFT",frame,"TOPRIGHT",-4,-228) end
    button:Show()
end
local hooked
local function setup()
    if not CommunitiesFrame then return end
    if hooked~=CommunitiesFrame then
        hooked=CommunitiesFrame
        hooked:HookScript("OnShow",function() C_Timer.After(.1,attach) end)
    end
    if CommunitiesFrame:IsShown() then C_Timer.After(.1,attach) end
end
local f=CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED");f:RegisterEvent("PLAYER_LOGIN");f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent",function() setup() end)
