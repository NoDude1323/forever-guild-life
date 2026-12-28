local _,F=...
local T=F.T
local prefix="FGLProf1"
local received={}
local receivedRoles={}
local receivedRecipes,incoming={},{}
local recipeQueue,recipeCursor={},1
local recipeSent={}
local lastRecipeRequest,lastRecipeShare=-1000,-1000
local queueGeneration=0
local recipePending,recipePendingForce,recipeForceTimer=false,false,false
local lastRoleQuery,lastRoleShare=-1000,-1000
local scope=nil
local lastQuery,lastShare=-1000,-1000
local registered=false
local sendResult="-"
local function key(name)
    return F.Public(name) and type(name)=="string" and name:lower() or ""
end
local function short(name)
    return key(name):match("^[^-]+") or ""
end
local function rosterName(name)
    local k=key(name)
    for _,m in ipairs(F.members) do if key(m.name)==k then return m.name end end
    local match
    for _,m in ipairs(F.members) do
        if short(m.name)==short(name) then
            if match then match=false;break end
            match=m.name
        end
    end
    return match or nil
end
local function ownIdentity()
    local guid=F.Value(F.Safe(UnitGUID,"player"),"string",nil)
    if guid then for _,m in ipairs(F.members) do if m.guid==guid then return m.name,guid end end end
    local n,r=F.Safe(UnitFullName,"player")
    n=F.Value(n,"string",nil);r=F.Value(r,"string",nil)
    if not n or n=="" then
        local plain,realm=F.Safe(UnitName,"player")
        n=F.Value(plain,"string",nil);r=F.Value(realm,"string",nil)
    end
    if not n or n=="" then n=F.Value(F.Safe(GetUnitName,"player",true),"string",nil) end
    if (not n or n=="") and guid then
        local _,_,_,_,_,name,realm=F.Safe(GetPlayerInfoByGUID,guid)
        n=F.Value(name,"string",nil);r=F.Value(realm,"string",nil)
    end
    if not n or n=="" then return nil,guid end
    local full=r and r~="" and not n:find("-",1,true) and n.."-"..r or n
    return rosterName(full) or rosterName(n) or full,guid
end
function F.OwnGuildCharacter() return ownIdentity() end
function F.GuildMemberName(name) return rosterName(name) end
local function myName()
    local name=ownIdentity()
    return name
end
local function ownGuild()
    if not IsInGuild() then return nil end
    return F.Value(F.Safe(GetGuildInfo,"player"),"string",nil) or F.guild
end
local function recordName(rec)
    if type(rec)~="table" then return nil end
    local name,guid=ownIdentity()
    if ownGuild() and ((guid and rec.guid==guid) or (name and rec.name and key(name)==key(rec.name))) then return name or rec.name end
    return rosterName(rec.name)
end
-- Own character is verified by the player and guild APIs, even if the roster is incomplete.
function F.ProfessionMembers()
    if F.demo then return F.GetMembers() end
    local members=F.GetMembers()
    local name=myName()
    if not name or not ownGuild() or rosterName(name) then return members end
    local list={}
    for i,m in ipairs(members) do list[i]=m end
    local _,rank=F.Safe(GetGuildInfo,"player")
    local class,classFile=F.Safe(UnitClass,"player")
    list[#list+1]={name=name,rank=F.Value(rank,"string","-"),level=F.Value(F.Safe(UnitLevel,"player"),"number",0),
        class=F.Value(class,"string","-"),classFile=F.Value(classFile,"string",""),
        zone=F.Value(F.Safe(GetRealZoneText),"string","-"),online=true}
    return list
end
local function checkScope()
    local g=ownGuild()
    if g~=scope then received={};receivedRoles={};receivedRecipes={};incoming={};recipeQueue={};recipeCursor=1;recipeSent={};queueGeneration=queueGeneration+1;recipePending=false;recipePendingForce=false;recipeForceTimer=false;lastRecipeRequest=-1000;lastRecipeShare=-1000;scope=g;lastQuery=-1000;lastShare=-1000;lastRoleQuery=-1000;lastRoleShare=-1000 end
    return g~=nil and IsInGuild()
end
local function send(msg)
    if F.demo or not registered or not checkScope() then return false end
    local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if type(fn)~="function" or #msg>240 then return false end
    local ok,result=pcall(fn,prefix,msg,"GUILD")
    sendResult=ok and tostring(result) or "error"
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and (result==nil or result==true or result==0 or success~=nil and result==success)
end
-- Role profiles are separate from profession sharing. No automatic class/spec inference.
local roleLabels={TANK=T("Tank","Tank"),HEALER=T("Heiler","Healer"),DAMAGER=T("Schaden","Damage")}
function F.RoleLabel(role) return roleLabels[role] or T("Keine","None") end
local function roleRecords(create)
    local guild=ownGuild()
    if not guild then return nil end
    local db=F.DB()
    if type(db.roles)~="table" then if not create then return nil end;db.roles={} end
    if type(db.roles[guild])~="table" then if not create then return nil end;db.roles[guild]={} end
    return db.roles[guild]
end
local function ownRoleRecord(create)
    if F.demo then return nil end
    local name,guid=ownIdentity()
    local records=roleRecords(create)
    if not name or not records then return nil end
    local k=guid and "guid:"..guid or key(name)
    local rec=records[k]
    if not rec then
        for oldKey,old in pairs(records) do
            if type(old)=="table" and ((guid and old.guid==guid) or (not old.guid and key(old.name)==key(name))) then
                rec=old
                if create and oldKey~=k then records[oldKey]=nil;records[k]=old end
                break
            end
        end
    end
    if create then
        if not rec then rec={};records[k]=rec end
        rec.name=name;rec.guid=guid or rec.guid
    end
    return rec
end
function F.GetOwnRoles()
    local r=ownRoleRecord(false)
    return r and r.primary or nil,r and r.secondary or nil
end
function F.CanSetRoles() return not F.demo and ownGuild()~=nil and myName()~=nil end
function F.ShareRoles(force)
    if F.demo or not checkScope() then return end
    local a,b=F.GetOwnRoles()
    if not force and GetTime()-lastRoleShare<10 then return end
    lastRoleShare=GetTime()
    if roleLabels[a] then send("R|"..a.."|"..(roleLabels[b] and b or "-")) else send("RX") end
end
function F.RequestRoles()
    if F.demo or not checkScope() or GetTime()-lastRoleQuery<15 then return end
    lastRoleQuery=GetTime();send("RQ");F.ShareRoles(false)
end
local function notifyRoles()
    if F.Refresh then F.Refresh() end
    if F.RefreshCalendarRoles then F.RefreshCalendarRoles() end
end
function F.SetOwnRoles(a,b)
    if not roleLabels[a] then a=nil end
    if not a or b==a or not roleLabels[b] then b=nil end
    local r=ownRoleRecord(true)
    if not r then return false end
    r.primary=a;r.secondary=b;r.share=nil
    F.ShareRoles(true)
    notifyRoles()
    return true
end
function F.RoleFor(name)
    if F.demo then
        if name=="Thorgar" then return "TANK","DAMAGER" elseif name=="Mirella" then return "HEALER","DAMAGER" elseif name=="Aelira" or name=="Veyron" then return "DAMAGER" end
        return nil
    end
    checkScope()
    local canonical=rosterName(name) or name
    for _,r in pairs(roleRecords(false) or {}) do
        local n=recordName(r)
        if n and key(n)==key(canonical) and roleLabels[r.primary] then return r.primary,r.secondary end
    end
    local r=receivedRoles[key(canonical)]
    if r and rosterName(canonical) then return r.primary,r.secondary end
end
function F.RoleText(name)
    local a,b=F.RoleFor(name)
    if not roleLabels[a] then return "-" end
    return roleLabels[a]..(roleLabels[b] and (" / "..roleLabels[b]) or "")
end

function F.ProfessionShareEnabled() return true end
function F.ShareProfessions()
    if F.demo or not F.ProfessionShareEnabled() or not checkScope() or GetTime()-lastShare<10 then return end
    local parts={"P"}
    for _,p in ipairs(F.Professions()) do
        local name=p.name:gsub("[|,;\r\n]","")
        local part=string.format("%d,%d,%d,%s",p.id or 0,p.current or 0,p.max or 0,name)
        if #name<=60 and #table.concat(parts,"|")+#part+1<=240 then parts[#parts+1]=part end
    end
    lastShare=GetTime()
    send(table.concat(parts,"|"))
end
function F.RequestProfessions()
    if F.demo or not checkScope() or GetTime()-lastQuery<10 then return end
    lastQuery=GetTime()
    send("Q")
    F.ShareProfessions()
end
local function profKey(p)
    if p.id and p.id>0 then return tostring(p.id) end
    return key(p.name)
end
local function ownRecords()
    local db=F.DB()
    if type(db.ownProfessions)~="table" then db.ownProfessions={} end
    local guild=ownGuild()
    if not guild then return nil end
    if type(db.ownProfessions[guild])~="table" then db.ownProfessions[guild]={} end
    return db.ownProfessions[guild]
end
function F.CaptureOwnProfessions()
    if F.demo then return nil end
    local records=ownRecords()
    local me,guid=ownIdentity()
    if not records then return nil,"no-guild" end
    if not me then return nil,"no-player-name" end
    local k=guid and "guid:"..guid or key(me)
    local rec=records[k]
    if type(rec)~="table" then
        for oldKey,old in pairs(records) do
            if type(old)=="table" and ((guid and old.guid==guid) or (not old.guid and key(old.name)==key(me))) then
                rec=old
                if oldKey~=k then records[oldKey]=nil end
                break
            end
        end
        if type(rec)~="table" then rec={name=me,professions={},recipes={}} end
        records[k]=rec
    end
    rec.name=me;rec.guid=guid or rec.guid
    local current=F.Professions()
    if #current>0 then rec.professions=current end
    rec.at=GetServerTime and GetServerTime() or time()
    if type(rec.recipes)~="table" then rec.recipes={} end
    return rec
end
-- Recipe snapshots contain only the current character's own learned recipes.
-- Chunk below the WoW addon-message limit; commit only complete transfers.
function F.LocalRecipeDetails(id)
    for _,rec in pairs(ownRecords() or {}) do
        if recordName(rec) and type(rec.recipes)=="table" then
            for _,group in pairs(rec.recipes) do
                for _,r in ipairs(group.items or {}) do if r.id==id and type(r.materials)=="table" then return r end end
            end
        end
    end
end
local function encode(v)
    return tostring(v or ""):gsub("[%%|;,\r\n]",function(c) return string.format("%%%02X",c:byte()) end)
end
local function decode(v)
    return (v:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end))
end
local function queueBusy() return recipeCursor<=#recipeQueue end
local function pumpRecipes(generation)
    if generation~=queueGeneration or not checkScope() then return end
    if not queueBusy() then
        recipeQueue={};recipeCursor=1
        if recipePendingForce then recipePendingForce=false;recipePending=false;F.ShareRecipes(true)
        elseif recipePending then recipePending=false;F.ShareRecipes(false) end
        return
    end
    local msg=recipeQueue[recipeCursor]
    if not send(msg) then
        -- A transient throttle must never create a partially committed snapshot.
        recipeQueue={};recipeCursor=1;recipeSent={};recipePending=false;return
    end
    recipeCursor=recipeCursor+1
    C_Timer.After(.65,function() pumpRecipes(generation) end)
end
local serial=0
function F.ShareRecipes(force)
    if F.demo or not registered or not checkScope() then return end
    if queueBusy() then if force then recipePendingForce=true else recipePending=true end;return end
    if force and GetTime()-lastRecipeShare<15 then
        if not recipeForceTimer then
            recipeForceTimer=true;local g=scope
            C_Timer.After(15-(GetTime()-lastRecipeShare)+.2,function()
                if ownGuild()~=g then return end
                recipeForceTimer=false;F.ShareRecipes(true)
            end)
        end
        return
    end
    local rec=F.CaptureOwnProfessions()
    if not rec then return end
    local valid={}
    for _,v in ipairs(rec.professions or {}) do valid[profKey(v)]=true end
    local queue={}
    for pk,g in pairs(rec.recipes or {}) do
        if valid[pk] and type(g.items)=="table" and #g.items>0 then
            local entries={}
            for _,r in ipairs(g.items) do
                local id=tonumber(r.id and r.id:match("^spell:(%d+)$")) or 0
                local entry=id..","..(tonumber(r.itemID) or 0)..","..encode(r.name)..","..encode(r.itemName)
                if #entry>195 then entry=id..","..(tonumber(r.itemID) or 0)..","..encode(r.name).."," end
                if #entry<=195 then entries[#entries+1]=entry end
            end
            table.sort(entries)
            local fingerprint=table.concat(entries,";")
            if #entries>0 and (force or recipeSent[pk]~=fingerprint) then
                local chunks,part={},""
                for _,entry in ipairs(entries) do
                    if #part+#entry+1>205 then chunks[#chunks+1]=part;part="" end
                    part=part=="" and entry or part..";"..entry
                end
                if part~="" then chunks[#chunks+1]=part end
                if #chunks<=600 then
                    serial=serial+1
                    local token=tostring(serial)
                    queue[#queue+1]="B|"..token.."|"..encode(pk).."|"..encode(g.name).."|"..#chunks
                    for i,chunk in ipairs(chunks) do queue[#queue+1]="D|"..token.."|"..i.."|"..chunk end
                    recipeSent[pk]=fingerprint
                end
            end
        end
    end
    if #queue==0 then return end
    recipeQueue=queue;recipeCursor=1;lastRecipeShare=GetTime()
    queueGeneration=queueGeneration+1
    pumpRecipes(queueGeneration)
end
function F.SyncGuild()
    if F.demo or not checkScope() then return end
    F.RequestRoles();F.RequestProfessions()
    F.ShareRecipes(false)
    if GetTime()-lastRecipeRequest>=60 then lastRecipeRequest=GetTime();send("GQ") end
    if F.WorkshopSync then F.WorkshopSync() end
end
local function receiveRecipes(name,msg)
    if msg:sub(1,2)=="B|" then
        local token,pk,label,n=msg:match("^B|(%d+)|([^|]+)|([^|]+)|(%d+)$")
        n=tonumber(n)
        if not token or #token>10 or not n or n<1 or n>600 then return end
        pk,label=decode(pk),decode(label)
        if #pk>80 or #label>80 then return end
        incoming[name]={token=token,pk=pk,name=label,n=n,parts={},got=0,at=GetTime()}
    elseif msg:sub(1,2)=="D|" then
        local token,i,data=msg:match("^D|(%d+)|(%d+)|(.+)$")
        local r=incoming[name];i=tonumber(i)
        if not r or token~=r.token or not i or i<1 or i>r.n or GetTime()-r.at>600 then return end
        if not r.parts[i] then r.parts[i]=data;r.got=r.got+1 end
        if r.got~=r.n then return end
        local items,seen={},{}
        for j=1,r.n do
            for entry in r.parts[j]:gmatch("[^;]+") do
                local spell,item,label,result=entry:match("^(%d+),(%d+),([^,]+),([^,]*)$")
                if not spell then incoming[name]=nil;return end
                spell,item=tonumber(spell),tonumber(item);label,result=decode(label),decode(result)
                if #label>160 or #result>160 or #items>=1500 then incoming[name]=nil;return end
                local id=spell>0 and "spell:"..spell or "name:"..r.pk..":"..key(label)
                if not seen[id] then seen[id]=true;items[#items+1]={id=id,name=label,itemID=item>0 and item or nil,itemName=result~="" and result or nil} end
            end
        end
        receivedRecipes[name]=receivedRecipes[name] or {}
        receivedRecipes[name][r.pk]={name=r.name,professionKey=r.pk,items=items}
        incoming[name]=nil
        if F.Refresh then F.Refresh() end
    end
end
local scanning=false
local tradeOpen,craftOpen=false,false
local function visible(frame)
    return frame and F.Safe(frame.IsVisible or frame.IsShown,frame)==true
end
local function windowState()
    local craft=craftOpen or visible(CraftFrame)
    local trade=tradeOpen or visible(TradeSkillFrame) or visible(ProfessionsFrame)
    return craft,trade
end
local function windowOpen()
    local craft,trade=windowState()
    return craft or trade
end
local scanStatus="-"
local function clean(v)
    return F.Value(v,"string","")
end
local function scanRecipeKey(p)
    local data=F.Professions()
    for _,v in ipairs(data) do if p.id and p.id>0 and p.id==v.id or key(p.name)==key(v.name) then return profKey(v),v end end
end
local function currentTrade()
    local ui=C_TradeSkillUI
    if ui then
        for _,fn in pairs({ui.IsTradeSkillLinked,ui.IsTradeSkillGuild,ui.IsNPCCrafting}) do
            local v=F.Safe(fn)
            if F.Public(v) and v==true then return nil,"foreign-window" end
        end
    end
    local function legacy(fn,kind)
        local name,rank,maxRank=F.Safe(fn)
        if F.Public(name) and type(name)=="string" and name~="" and name~="UNKNOWN" then
            return {name=name,id=F.ClassicProfessionID(name) or 0,current=F.Value(rank,"number",0),max=F.Value(maxRank,"number",0)},kind
        end
    end
    local craft,trade=windowState()
    local fallback,backend
    if craft then
        local p,k=legacy(GetCraftDisplaySkillLine,"craft")
        if p then
            if F.Value(F.Safe(GetNumCrafts),"number",0)>0 then return p,k end
            fallback,backend=p,k
        end
    end
    if trade then
        local p,k=legacy(GetTradeSkillLine,"trade")
        if p then
            if F.Value(F.Safe(GetNumTradeSkills),"number",0)>0 then return p,k end
            if not fallback then fallback,backend=p,k end
        end
    end
    if (trade or craft) and ui then
        local base=F.Safe(ui.GetBaseProfessionInfo)
        if F.Public(base) and type(base)=="table" then
            local name=clean(base.professionName)
            if name~="" and (not fallback or key(fallback.name)==key(name)) then
                return {name=name,id=F.Value(base.professionID,"number",0)}, "modern"
            end
        end
    end
    if fallback then return fallback,backend end
    return nil,"no-window-info"
end
-- Keep raw reagent item IDs and quantities; never infer a bill of materials.
local function modernReagents(id)
    local ui=C_TradeSkillUI
    local schematic=F.Safe(ui and ui.GetRecipeSchematic,id,false)
    if not F.Public(schematic) or type(schematic)~="table" then return nil end
    local slots=schematic.reagentSlotSchematics
    if not F.Public(slots) or type(slots)~="table" then return nil end
    local list={}
    for i,slot in ipairs(slots) do
        if F.Public(slot) and type(slot)=="table" then
            local quantity=F.Value(slot.quantityRequired,"number",0)
            local reagents=slot.reagents
            if quantity>0 then
                if not F.Public(reagents) or type(reagents)~="table" or #reagents==0 then return nil end
                for j,r in ipairs(reagents) do
                    local itemID=F.Public(r) and type(r)=="table" and F.Value(r.itemID,"number",nil)
                    if not itemID or itemID<=0 then return nil end
                    local basic=Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
                    local optional=F.Public(slot.required) and slot.required==false or basic~=nil and F.Public(slot.reagentType) and slot.reagentType~=nil and slot.reagentType~=basic
                    list[#list+1]={itemID=itemID,quantity=quantity,slot=i,alternative=#reagents>1,index=j,optional=optional==true}
                end
            end
        else return nil end
    end
    return list,F.Value(schematic.outputItemID,"number",nil),F.Value(schematic.quantityMin,"number",nil),F.Value(schematic.quantityMax,"number",nil)
end
local function legacyReagents(index,isCraft)
    local countFn,infoFn,linkFn
    if isCraft then countFn,infoFn,linkFn=GetCraftNumReagents,GetCraftReagentInfo,GetCraftReagentItemLink
    else countFn,infoFn,linkFn=GetTradeSkillNumReagents,GetTradeSkillReagentInfo,GetTradeSkillReagentItemLink end
    local count=F.Value(F.Safe(countFn,index),"number",nil)
    if count==nil or count<0 or count>100 then return nil end
    local list={}
    for i=1,count do
        local name,texture,quantity=F.Safe(infoFn,index,i)
        name=F.Value(name,"string",nil);quantity=F.Value(quantity,"number",nil)
        local link=clean(F.Safe(linkFn,index,i));local itemID=tonumber(link:match("item:(%d+)"))
        if not quantity or quantity<=0 or not itemID and not name then return nil end
        list[#list+1]={itemID=itemID,name=name,icon=F.Value(texture,"number",nil) or F.Value(texture,"string",nil),quantity=quantity,slot=i}
    end
    return list
end
function F.ScanRecipes(manual)
    if F.demo or scanning or not windowOpen() or (InCombatLockdown and InCombatLockdown()) then
        if manual then print("FGL: "..T("Bitte ein eigenes Berufsfenster öffnen und außerhalb des Kampfes scannen.","Open one of your own profession windows and scan outside combat.")) end
        return
    end
    scanning=true
    local rec,reason=F.CaptureOwnProfessions()
    local p,kind=currentTrade()
    local pk,prof
    if p then pk,prof=scanRecipeKey(p) end
    -- A classic own profession window can report a skill when the skill list is collapsed.
    if rec and p and not pk and (kind=="trade" or kind=="craft") and p.id>0 and p.current>0 and p.max>=p.current then
        p.skill=p.current.." / "..p.max
        pk,prof=profKey(p),p
        local found=false
        for i,v in ipairs(rec.professions) do if profKey(v)==pk then rec.professions[i]=p;found=true;break end end
        if not found then rec.professions[#rec.professions+1]=p end
    end
    if not rec or not pk then
        scanning=false
        scanStatus=not rec and (reason or "no-guild-character") or not p and kind or "unmatched-profession"
        if manual then
            local names={}
            for _,v in ipairs(F.Professions()) do names[#names+1]=v.name end
            print("FGL recipes: "..scanStatus.." | window="..tostring(p and p.name or "-").." | API="..tostring(kind))
            print("FGL profession list: "..(#names>0 and table.concat(names,", ") or "-"))
            local name,guid=ownIdentity()
            print("FGL identity: guild="..tostring(ownGuild()~=nil).." | name="..tostring(name~=nil).." | guid="..tostring(guid~=nil).." | roster="..tostring(name and rosterName(name)~=nil or false).." | members="..#F.members)
        end
        return false
    end
    local list={}
    local seen={}
    local apiCount,infoCount,learnedCount=0,0,0
    local function add(id,name,itemID,materials,outputMin,outputMax)
        if name=="" or #name>160 then return end
        local rk=(id and id>0) and ("spell:"..id) or ("name:"..pk..":"..key(name))
        if seen[rk] then return end
        seen[rk]=true
        local itemName
        if itemID and itemID>0 then itemName=F.Value(F.Safe(C_Item and C_Item.GetItemNameByID,itemID),"string",nil) or F.Value(F.Safe(GetItemInfo,itemID),"string",nil) end
        list[#list+1]={id=rk,name=name,itemID=itemID,itemName=itemName,materials=materials,outputMin=outputMin,outputMax=outputMax}
    end
    if kind=="modern" and C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then
        local ids=F.Safe(C_TradeSkillUI.GetAllRecipeIDs)
        if F.Public(ids) and type(ids)=="table" then
            apiCount=#ids
            for _,id in ipairs(ids) do
                if #list>=1500 then break end
                if F.Public(id) and type(id)=="number" then
                    local r=F.Safe(C_TradeSkillUI.GetRecipeInfo,id)
                    if F.Public(r) and type(r)=="table" then infoCount=infoCount+1 end
                    if F.Public(r) and type(r)=="table" and F.Public(r.learned) and r.learned==true then
                        learnedCount=learnedCount+1
                        local output=F.Safe(C_TradeSkillUI.GetRecipeOutputItemData,id)
                        local itemID=F.Public(output) and type(output)=="table" and F.Value(output.itemID,"number",nil) or nil
                        local materials,schematicItem,minOutput,maxOutput=modernReagents(id)
                        if not itemID then itemID=schematicItem end
                        if not itemID then
                            local link=clean(F.Safe(C_TradeSkillUI.GetRecipeItemLink,id))
                            itemID=tonumber(link:match("item:(%d+)"))
                        end
                        add(id,clean(r.name),itemID,materials,minOutput,maxOutput)
                    end
                end
            end
        end
    elseif kind=="craft" then
        local count=F.Value(F.Safe(GetNumCrafts),"number",0)
        for i=1,math.min(count,1500) do
            local name,_,difficulty=F.Safe(GetCraftInfo,i)
            if F.Public(difficulty) and difficulty and difficulty~="header" and difficulty~="subheader" and difficulty~="unavailable" then
                local link=clean(F.Safe(GetCraftRecipeLink,i))
                local item=clean(F.Safe(GetCraftItemLink,i))
                add(tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)")),clean(name),tonumber(item:match("item:(%d+)")),legacyReagents(i,true))
            end
        end
    elseif kind=="trade" and type(GetNumTradeSkills)=="function" then
        local count=F.Value(F.Safe(GetNumTradeSkills),"number",0)
        for i=1,math.min(count,1500) do
            local name,kind=F.Safe(GetTradeSkillInfo,i)
            if F.Public(kind) and kind and kind~="header" and kind~="subheader" and kind~="unavailable" then
                local link=clean(F.Safe(GetTradeSkillRecipeLink,i))
                local item=clean(F.Safe(GetTradeSkillItemLink,i))
                add(tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)")),clean(name),tonumber(item:match("item:(%d+)")),legacyReagents(i,false),F.Value(F.Safe(GetTradeSkillNumMade,i),"number",nil))
            end
        end
    end
    scanning=false
    -- Do not overwrite a valid previous scan with an empty/temporarily loading list.
    if #list>0 then
        local previous=rec.recipes[pk]
        local byID={}
        if previous and type(previous.items)=="table" then for _,r in ipairs(previous.items) do byID[r.id]=r end end
        for _,r in ipairs(list) do
            local old=byID[r.id]
            if old then
                if r.materials==nil then r.materials=old.materials end
                r.itemID=r.itemID or old.itemID;r.itemName=r.itemName or old.itemName
                r.outputMin=r.outputMin or old.outputMin;r.outputMax=r.outputMax or old.outputMax
            end
        end
        rec.recipes[pk]={name=prof.name,professionKey=pk,items=list,at=GetServerTime and GetServerTime() or time()}
        scanStatus=prof.name..": "..#list.." ("..kind..")"
    else scanStatus="0 / no readable recipes ("..kind..") | ids="..apiCount.." | info="..infoCount.." | learned="..learnedCount end
    if manual then print("FGL recipes: "..scanStatus) end
    if #list>0 then F.ShareRecipes(false) end
    if F.Refresh then F.Refresh() end
    return #list>0
end
function F.RecipeDirectory()
    local out,map={},{}
    local function add(name,group,r)
        local entry=map[r.id]
        if not entry then
            entry={id=r.id,name=r.itemName or r.name,recipeName=r.name,profession=group.name,professionKey=group.professionKey or key(group.name),characters={},total=0,on=0}
            map[r.id]=entry;out[#out+1]=entry
        end
        entry.itemID=entry.itemID or r.itemID
        entry.spellID=entry.spellID or tonumber(r.id and r.id:match("^spell:(%d+)$"))
        if entry.materials==nil and type(r.materials)=="table" then
            entry.materials=r.materials;entry.outputMin=r.outputMin;entry.outputMax=r.outputMax
        end
        entry.characters[key(name)]=T("Bekannt","Known")
    end
    if F.demo then
        for i,m in ipairs(F.GetMembers()) do
            if i%2==0 then add(m.name,{name=T("Alchemie","Alchemy")},{id="demo:potion",name=T("Heiltrank","Healing Potion")})
            else add(m.name,{name=T("Verzauberkunst","Enchanting")},{id="demo:enchant",name=T("Waffe - Stärke","Weapon - Strength")}) end
        end
    else
        local records=ownRecords() or {}
        for _,rec in pairs(records) do
            local name=recordName(rec)
            if name and type(rec.recipes)=="table" then
                local valid={}
                for _,p in ipairs(rec.professions or {}) do valid[profKey(p)]=true end
                for pk,group in pairs(rec.recipes) do
                    if valid[pk] and type(group.items)=="table" then
                        for _,r in ipairs(group.items) do add(name,group,r) end
                    end
                end
            end
        end
    end
    if not F.demo and checkScope() then
        for name,groups in pairs(receivedRecipes) do
            local canonical=rosterName(name)
            if canonical then
                for _,group in pairs(groups) do
                    for _,r in ipairs(group.items) do add(canonical,group,r) end
                end
            end
        end
    end
    local memberMap={};for _,m in ipairs(F.ProfessionMembers()) do memberMap[key(m.name)]=m.online and 1 or 0 end
    for _,r in ipairs(out) do for name in pairs(r.characters) do if memberMap[name]~=nil then r.total=r.total+1;r.on=r.on+memberMap[name] end end end
    table.sort(out,function(a,b) if a.name==b.name then return a.id<b.id end return a.name<b.name end)
    return out
end
-- Do not restart the timer for every data-update event: a busy UI can otherwise
-- postpone the scan indefinitely. Read at least twice and retry briefly while open.
local scanToken=0
local scanPending=false
local lastAutoScan=-1000
local function stopScan()
    scanToken=scanToken+1;scanPending=false
end
local function scheduleScan(reset)
    if F.demo then return end
    if reset then stopScan() end
    if scanPending or (not reset and GetTime()-lastAutoScan<1.5) then return end
    scanPending=true;scanToken=scanToken+1
    local token=scanToken
    local attempt=0
    local delays={.6,1.3,2,3}
    local function step()
        if token~=scanToken then return end
        if not windowOpen() or F.demo then scanPending=false;return end
        attempt=attempt+1
        local ok=F.ScanRecipes(false)
        lastAutoScan=GetTime()
        if (ok and attempt>=2) or attempt>=#delays then scanPending=false
        else C_Timer.After(delays[attempt+1],step) end
    end
    C_Timer.After(delays[1],step)
end
local ownPending=false
local scanFrame=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE","SKILL_LINES_CHANGED","TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_CLOSE","TRADE_SKILL_DATA_SOURCE_CHANGED","TRADE_SKILL_DETAILS_UPDATE","CRAFT_SHOW","CRAFT_UPDATE","CRAFT_CLOSE","NEW_RECIPE_LEARNED","PLAYER_REGEN_ENABLED"}) do pcall(scanFrame.RegisterEvent,scanFrame,e) end
scanFrame:SetScript("OnEvent",function(_,event)
    if event=="TRADE_SKILL_SHOW" then tradeOpen=true;scheduleScan(true)
    elseif event=="TRADE_SKILL_CLOSE" then tradeOpen=false;stopScan();if craftOpen then scheduleScan(true) end
    elseif event=="CRAFT_SHOW" then craftOpen=true;scheduleScan(true)
    elseif event=="CRAFT_CLOSE" then craftOpen=false;stopScan();if tradeOpen then scheduleScan(true) end
    elseif event=="NEW_RECIPE_LEARNED" then if windowOpen() then scheduleScan(true) end
    elseif event=="TRADE_SKILL_LIST_UPDATE" or event=="TRADE_SKILL_DATA_SOURCE_CHANGED" or event=="TRADE_SKILL_DETAILS_UPDATE" or event=="CRAFT_UPDATE" or event=="PLAYER_REGEN_ENABLED" then
        if windowOpen() then scheduleScan(false) end
    elseif not ownPending then ownPending=true;C_Timer.After(.7,function()
        ownPending=false;F.CaptureOwnProfessions();F.ShareProfessions()
        if windowOpen() then scheduleScan(false) end
        if F.Refresh then F.Refresh() end
    end) end
end)


function F.ProfessionDirectory()
    checkScope()
    local directory={}
    local function add(name,p)
        local k=profKey(p)
        local d=directory[k]
        if not d then d={id=k,name=p.name,characters={},total=0,on=0};directory[k]=d end
        d.characters[key(name)]=p.skill
    end
    if F.demo then
        local members=F.GetMembers()
        local p=F.Professions()
        for i,m in ipairs(members) do
            local source=p[(i-1)%#p+1]
            add(m.name,{id=source.id,name=source.name,skill=tostring(100+(i*19)%200).." / 300"})
        end
    else
        local me=myName()
        F.CaptureOwnProfessions()
        local records=ownRecords() or {}
        for _,rec in pairs(records) do local name=recordName(rec);if name then for _,prof in ipairs(rec.professions or {}) do add(name,prof) end end end
        -- Only count a player verified to belong to the current guild.
        if me and ownGuild() then for _,p in ipairs(F.Professions()) do add(me,p) end end
        for name,record in pairs(received) do
            if rosterName(name) and key(name)~=key(me) then
                for _,p in ipairs(record) do add(rosterName(name),p) end
            end
        end
    end
    local out={}
    for _,d in pairs(directory) do
        for _,m in ipairs(F.ProfessionMembers()) do
            if d.characters[key(m.name)] then d.total=d.total+1;if m.online then d.on=d.on+1 end end
        end
        out[#out+1]=d
    end
    table.sort(out,function(a,b) return a.name<b.name end)
    return out
end
function F.ProfessionDebug()
    print("FGL profession: prefix="..tostring(registered)..", share="..tostring(F.ProfessionShareEnabled())..", send="..sendResult..", recipes="..scanStatus)
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent",function(_,event,p,msg,channel,sender)
    if event=="PLAYER_LOGIN" then
        local fn=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        if type(fn)=="function" then local ok,result=pcall(fn,prefix);registered=ok and result~=false end
        C_Timer.After(5+math.random()*4,function() F.Scan();F.SyncGuild() end)
        return
    end
    if F.demo or p~=prefix or channel~="GUILD" or not checkScope() then return end
    if not F.Public(msg) or type(msg)~="string" or #msg>240 or not F.Public(sender) then return end
    local name=rosterName(sender)
    if not name or key(name)==key(myName()) then return end
    if msg=="GQ" then
        C_Timer.After(3+math.random()*8,function() F.ShareRecipes(true) end)
    elseif msg:sub(1,2)=="B|" or msg:sub(1,2)=="D|" then
        receiveRecipes(name,msg)
    elseif msg=="RQ" then
        C_Timer.After(1+math.random()*3,function() F.ShareRoles(false) end)
    elseif msg=="RX" then
        receivedRoles[key(name)]=nil;notifyRoles()
    elseif msg:sub(1,2)=="R|" then
        local a,b=msg:match("^R|([A-Z]+)|([A-Z%-]+)$")
        if roleLabels[a] and (b=="-" or (roleLabels[b] and b~=a)) then
            receivedRoles[key(name)]={primary=a,secondary=b~="-" and b or nil};notifyRoles()
        end
    elseif msg=="Q" then
        C_Timer.After(1+math.random()*3,F.ShareProfessions)
    elseif msg=="X" then
        received[name]=nil;receivedRecipes[name]=nil;incoming[name]=nil
        if F.Refresh then F.Refresh() end
    elseif msg=="P" or msg:sub(1,2)=="P|" then
        local list={}
        for part in msg:sub(3):gmatch("[^|]+") do
            local id,a,z,label=part:match("^(%d+),(%d+),(%d+),([^,|]+)$")
            id,a,z=tonumber(id),tonumber(a),tonumber(z)
            if id and id<=100000 and a and z and a<=z and z<=1000 and #label<=60 and #list<8 then
                list[#list+1]={id=id,name=label,current=a,max=z,skill=a.." / "..z}
            end
        end
        received[name]=list
        if receivedRecipes[name] then
            local active={};for _,v in ipairs(list) do active[profKey(v)]=true end
            for pk in pairs(receivedRecipes[name]) do if not active[pk] then receivedRecipes[name][pk]=nil end end
        end
        if F.Refresh then F.Refresh() end
    end
end)




