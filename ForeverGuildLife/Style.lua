local _,F=...
-- Presentation helpers only. Use built-in WoW textures, not external assets.
local V={};F.Visual=V
local icons="Interface\\Icons\\"
V.nav={activities="INV_Misc_Note_01",members="INV_Shirt_GuildTabard_01",dungeons="INV_Sword_04",calendar="INV_Misc_Book_09",professions="Trade_BlackSmithing",workshop="INV_Hammer_15",roles="INV_Shield_05"}
V.activity={"INV_Misc_Note_01","INV_Misc_Gem_01","INV_Sword_04","Ability_DualWield","INV_Misc_QuestionMark"}
V.prof={ [164]="Trade_BlackSmithing",[165]="INV_Misc_ArmorKit_17",[171]="Trade_Alchemy",[182]="Trade_Herbalism",[185]="INV_Misc_Food_15",[186]="Trade_Mining",[197]="Trade_Tailoring",[202]="Trade_Engineering",[333]="Trade_Engraving",[356]="Trade_Fishing",[393]="INV_Misc_Pelt_Wolf_01",[129]="Spell_Holy_Heal" }
V.classes={WARRIOR="Ability_Warrior_DefensiveStance",PALADIN="Spell_Holy_SealOfMight",HUNTER="Ability_Hunter_BeastCall",ROGUE="Ability_Stealth",PRIEST="Spell_Holy_PowerWordShield",SHAMAN="Spell_Nature_Lightning",MAGE="Spell_Frost_FrostBolt02",WARLOCK="Spell_Shadow_DeathCoil",DRUID="Spell_Nature_Regeneration",DEATHKNIGHT="Spell_Deathknight_ClassIcon",MONK="ClassIcon_Monk",DEMONHUNTER="ClassIcon_DemonHunter",EVOKER="ClassIcon_Evoker"}
local function path(name)
    if type(name)=="number" then return name end
    if type(name)~="string" or name=="" then return icons.."INV_Misc_QuestionMark" end
    if name:find("\\",1,true) then return name end
    return icons..name
end
function V.inline(name,size)
    if not name then return "" end
    size=size or 14
    return "|T"..path(name)..":"..size..":"..size..":0:0|t "
end
function V.icon(parent,name,x,y,size)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetPoint("TOPLEFT",x,y);t:SetSize(size,size);t:SetTexture(path(name));t:SetTexCoord(.07,.93,.07,.93)
    return t
end
function V.setIcon(t,name) t:SetTexture(path(name)) end
local function edge(p,point,relative,x,y,w,h)
    local t=p:CreateTexture(nil,"BORDER");t:SetPoint(point,p,relative,x,y);t:SetSize(w,h);t:SetColorTexture(.43,.32,.19,.68);return t
end
-- Borders are textured frame strips, so no additional input overlays or secure UI hooks.
function V.card(p,w,h,accent)
    local b=p:CreateTexture(nil,"BACKGROUND",nil,-7);b:SetAllPoints();b:SetColorTexture(.125,.091,.057,1)
    local grain=p:CreateTexture(nil,"BACKGROUND",nil,-6);grain:SetAllPoints();grain:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background");grain:SetVertexColor(.65,.48,.30);grain:SetAlpha(.18)
    edge(p,"TOPLEFT","TOPLEFT",0,0,w,1)
    edge(p,"BOTTOMLEFT","BOTTOMLEFT",0,0,w,1)
    edge(p,"TOPLEFT","TOPLEFT",0,0,1,h)
    edge(p,"TOPRIGHT","TOPRIGHT",0,0,1,h)
    if accent then local t=p:CreateTexture(nil,"BORDER");t:SetPoint("TOPLEFT",2,-2);t:SetSize(2,h-4);t:SetColorTexture(unpack(accent)) end
end
function V.section(p,x,y,w)
    local t=p:CreateTexture(nil,"ARTWORK");t:SetPoint("TOPLEFT",x,y);t:SetSize(w,1);t:SetColorTexture(.52,.38,.20,.64)
end
function V.body(p)
    local t=p:CreateTexture(nil,"ARTWORK",nil,-1);t:SetPoint("TOPLEFT",8,-67);t:SetPoint("BOTTOMRIGHT",-8,8);t:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background");t:SetVertexColor(.55,.38,.24);t:SetAlpha(.13)
end
local function itemIcon(e)
    local t=e.itemID and F.Safe(C_Item and C_Item.GetItemIconByID or GetItemIcon,e.itemID)
    if F.Public(t) and t and (type(t)=="number" or type(t)=="string") then return t end
    local sid=e.spellID or tonumber(type(e.recipeID)=="string" and e.recipeID:match("^spell:(%d+)$") or "")
    t=sid and F.Safe(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture,sid)
    if F.Public(t) and t and (type(t)=="number" or type(t)=="string") then return t end
end
function V.cell(mode,member,key,e,value)
    if not value then return value end
    if key=="class" and e.classFile then return V.inline(V.classes[e.classFile])..value end
    if key=="role" and value~="-" then
        local roleIcons={[F.RoleLabel("TANK")]="INV_Shield_05",[F.RoleLabel("HEALER")]="Spell_Holy_GreaterHeal",[F.RoleLabel("DAMAGER")]="Ability_DualWield"}
        local a,b=value:match("^(.-) / (.+)$");a=a or value
        return V.inline(roleIcons[a],13)..a..(b and (" / "..V.inline(roleIcons[b],13)..b) or "")
    end
    if not member then
        if key=="name" and mode=="dungeons" then return V.inline(V.nav.dungeons)..value end
        if key=="name" and mode=="professions" then return V.inline(itemIcon(e) or V.prof[tonumber(e.professionKey or e.id)] or V.nav.professions)..value end
        if key=="name" and mode=="workshop" then return V.inline(itemIcon(e) or V.nav.workshop)..value end
        if key=="title" and mode=="calendar" then return V.inline(V.nav.calendar)..value end
    end
    return value
end
function V.rangeColor(range)
    local lo,hi=tostring(range):match("^(%d+)%-(%d+)$")
    if not lo then return end
    local level=F.Value(F.Safe(UnitLevel,"player"),"number",0)
    if level<tonumber(lo) then return  .88,.54,.38 end
    if level>tonumber(hi) then return .65,.62,.56 end
    return .50,.85,.46
end
