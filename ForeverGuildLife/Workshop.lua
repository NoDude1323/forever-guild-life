local _,F=...
local T=F.T
local prefix="FGLWork1"
local registered=false
local scope,queue,cursor,transfers,materials,requests=nil,{},1,{},{},{}
local generation,serial=0,0
local running=false
local lastQuery,lastReply=-1000,-1000
local initialShare=false
local states={OPEN=true,TAKEN=true,DONE=true,CANCELLED=true}
local function now() return F.Value(F.Safe(GetServerTime),"number",nil) or time() end
local function equal(a,b) return type(a)=="string" and type(b)=="string" and a:lower()==b:lower() end
local function guildKey()
    if not IsInGuild() then return nil end
    local guild=F.Value(F.Safe(GetGuildInfo,"player"),"string",nil) or F.guild
    if not guild then return nil end
    return (F.Value(F.Safe(GetRealmName),"string","") or "").."|"..guild
end
local function checkScope()
    local g=guildKey()
    if g~=scope then
        scope=g;queue={};cursor=1;transfers={};materials={};requests={};generation=generation+1;running=false
        lastQuery,lastReply=-1000,-1000;initialShare=false
    end
    return g
end
local function store(create)
    local g=checkScope();if not g then return nil end
    local db=F.DB()
    if type(db.workshop)~="table" then if not create then return nil end;db.workshop={} end
    if type(db.workshop[g])~="table" then if not create then return nil end;db.workshop[g]={} end
    return db.workshop[g]
end
local function trimOrders(records)
    for id,o in pairs(records) do
        if type(o)~="table" or ((o.state=="DONE" or o.state=="CANCELLED") and now()-(o.updated or 0)>30*86400) then records[id]=nil end
    end
end
local function encode(v)
    return (tostring(v or ""):gsub("[^%w%._%- ]",function(c) return string.format("%%%02X",c:byte()) end))
end
local function decode(v) return (v:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)) end
local function pack(values)
    local out={}
    for i,v in ipairs(values) do out[i]=encode(v) end
    return table.concat(out,"|")
end
local function unpackFields(data)
    local fields={}
    for s in (data.."|"):gmatch("([^|]*)|") do fields[#fields+1]=decode(s) end
    return fields
end
local function positive(v,max)
    v=tonumber(v)
    if v and v>=1 and v<=max and v==math.floor(v) then return v end
end
local function materialData(list)
    if type(list)~="table" then return nil end
    local rows={}
    for _,m in ipairs(list) do
        rows[#rows+1]=pack({m.itemID or 0,m.quantity or 0,m.slot or 0,m.alternative and 1 or 0,m.optional and 1 or 0,m.name or "",m.icon or ""})
    end
    return table.concat(rows,";")
end
local function readMaterials(data)
    if type(data)~="string" or #data>10000 then return nil end
    local out={}
    for row in data:gmatch("[^;]+") do
        local f=unpackFields(row)
        local id=positive(f[1],100000000);local qty=positive(f[2],100000);local slot=tonumber(f[3])
        if #f~=7 or not qty or not slot or (not id and f[6]=="") or #f[6]>160 or #f[7]>200 or #out>=100 then return nil end
        out[#out+1]={itemID=id,quantity=qty,slot=slot,alternative=f[4]=="1",optional=f[5]=="1",name=f[6]~="" and f[6] or nil,icon=f[7]~="" and (tonumber(f[7]) or f[7]) or nil}
    end
    return out
end
local function send(msg)
    if not registered or not checkScope() or #msg>240 then return false end
    local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,prefix,msg,"GUILD")
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and (result==nil or result==true or result==0 or success~=nil and result==success)
end
local function pump(g)
    if not checkScope() or g~=generation then return end
    local msg=queue[cursor]
    if not msg then queue={};cursor=1;running=false;return end
    if not send(msg) then
        -- Retry once; incomplete chunks are never committed. A later sync repairs missed packets.
        C_Timer.After(1,function()
            if not checkScope() or g~=generation then return end
            send(msg);cursor=cursor+1;C_Timer.After(.55,function() pump(g) end)
        end)
        return
    end
    cursor=cursor+1;C_Timer.After(.55,function() pump(g) end)
end
local function enqueue(kind,data)
    if not registered or not checkScope() or #data>20000 or #queue-cursor>1800 then return end
    serial=serial+1
    local token=tostring(serial)
    local n=math.max(1,math.ceil(#data/180))
    queue[#queue+1]="H|"..kind.."|"..token.."|"..n
    for i=1,n do queue[#queue+1]="D|"..token.."|"..i.."|"..data:sub((i-1)*180+1,i*180) end
    if not running then running=true;pump(generation) end
end
local function wire(o)
    return pack({o.id,o.requester,o.name,o.recipeID,o.itemID or 0,o.spellID or 0,o.profession or "",o.qty,o.notes or "",o.created,o.state,o.assignee or "",o.rev,o.updated,o.actor,o.outputMin or 0,o.outputMax or 0,materialData(o.materials) or ""})
end
local function fromWire(data)
    local f=unpackFields(data)
    if #f~=18 then return nil end
    local qty=positive(f[8],999);local rev=positive(f[13],10000)
    local created=positive(f[10],9999999999);local updated=positive(f[14],9999999999)
    local mats=readMaterials(f[18])
    if not qty or not rev or not created or not updated or not states[f[11]] or not mats
        or #f[1]>180 or f[1]=="" or f[2]=="" or #f[2]>100 or #f[3]>160 or f[3]=="" or #f[4]>200 or #f[7]>80 or #f[9]>200 or #f[12]>100 or #f[15]>100 or f[15]=="" then return nil end
    if f[11]=="TAKEN" and f[12]=="" or f[11]=="OPEN" and f[12]~="" then return nil end
    return {id=f[1],requester=f[2],name=f[3],recipeID=f[4],itemID=positive(f[5],100000000),spellID=positive(f[6],100000000),profession=f[7],qty=qty,notes=f[9],created=created,state=f[11],assignee=f[12],rev=rev,updated=updated,actor=f[15],outputMin=positive(f[16],999),outputMax=positive(f[17],999),materials=mats}
end
local function notify()
    if F.Refresh then F.Refresh() end
    if F.RefreshRecipeDetails then F.RefreshRecipeDetails() end
end
local function share(o) enqueue("O",wire(o)) end
local function merge(o)
    local records=store(true);if not records then return end
    trimOrders(records)
    local old=records[o.id]
    -- Immutable creation metadata is not replaced by a conflicting snapshot.
    if old and (not equal(old.requester,o.requester) or old.recipeID~=o.recipeID or old.created~=o.created or old.qty~=o.qty) then return end
    if old then
        if o.rev<old.rev then return end
        if o.rev==old.rev then
            local a,b=o.actor:lower(),old.actor:lower()
            if o.updated>old.updated or o.updated==old.updated and a>=b then return end
        end
    else
        local n=0;for _ in pairs(records) do n=n+1 end;if n>=250 then return end
    end
    records[o.id]=o;notify()
end
function F.WorkshopGet(id) local r=store(false);return r and r[id] end
function F.WorkshopStatus(o)
    return ({OPEN=T("Offen","Open"),TAKEN=T("Übernommen","Claimed"),DONE=T("Erledigt","Done"),CANCELLED=T("Storniert","Cancelled")})[o.state] or "-"
end
function F.WorkshopOrders()
    local records=store(false) or {};trimOrders(records)
    local out={}
    for _,o in pairs(records) do
        local copy={};for k,v in pairs(o) do copy[k]=v end
        copy.statusText=F.WorkshopStatus(o);copy.assignee=o.assignee~="" and o.assignee or "-"
        out[#out+1]=copy
    end
    local priority={OPEN=1,TAKEN=2,DONE=3,CANCELLED=4}
    table.sort(out,function(a,b)
        if a.state~=b.state then return priority[a.state]<priority[b.state] end
        if a.created~=b.created then return a.created>b.created end
        return a.id<b.id
    end)
    return out
end
function F.CreateWorkshopOrder(recipe,qty,notes)
    local name,guid=F.OwnGuildCharacter()
    local records=store(true)
    qty=positive(qty,999);notes=type(notes)=="string" and notes or ""
    if not name or not records or not qty or type(recipe.materials)~="table" or #notes>200 then return false,T("Auftragsdaten unvollständig.","Incomplete order data.") end
    trimOrders(records);local n=0;for _ in pairs(records) do n=n+1 end
    if n>=250 then return false,T("Auftragsbuch ist voll.","Order book is full.") end
    local mats=readMaterials(materialData(recipe.materials))
    if not mats then return false,T("Materialdaten nicht lesbar.","Unreadable reagent data.") end
    local db=F.DB();db.workshopSerial=(tonumber(db.workshopSerial) or 0)+1
    local stamp=now()
    local id=(guid or name)..":"..stamp..":"..db.workshopSerial
    local o={id=id,requester=name,name=recipe.name,recipeID=recipe.id,itemID=recipe.itemID,spellID=recipe.spellID,profession=recipe.profession,qty=qty,notes=notes,created=stamp,state="OPEN",assignee="",rev=1,updated=stamp,actor=name,outputMin=recipe.outputMin,outputMax=recipe.outputMax,materials=mats}
    local data=wire(o)
    if #data>20000 or not fromWire(data) then return false,T("Auftragsdaten zu lang oder unvollständig.","Order data too long or incomplete.") end
    records[id]=o;share(o);notify()
    return true,id
end
function F.WorkshopActions(o)
    local name=F.OwnGuildCharacter()
    if not name or not o then return false,false,false,false end
    local mine=equal(name,o.assignee);local owner=equal(name,o.requester)
    return o.state=="OPEN",o.state=="TAKEN" and mine,o.state=="TAKEN" and mine,(o.state=="OPEN" or o.state=="TAKEN") and owner
end
function F.WorkshopAction(id,action)
    local o=F.WorkshopGet(id);if not o then return false end
    local name=F.OwnGuildCharacter();local claim,release,done,cancel=F.WorkshopActions(o)
    if action=="claim" and claim then o.state="TAKEN";o.assignee=name
    elseif action=="release" and release then o.state="OPEN";o.assignee=""
    elseif action=="done" and done then o.state="DONE"
    elseif action=="cancel" and cancel then o.state="CANCELLED"
    else return false end
    o.rev=o.rev+1;o.updated=now();o.actor=name;share(o);notify();return true
end
function F.WorkshopMaterial(id)
    checkScope();return materials[id]
end
function F.RequestWorkshopMaterial(id)
    if type(id)~="string" or #id>200 or not checkScope() or GetTime()-(requests[id] or -1000)<15 then return end
    local msg="M|"..encode(id)
    if #msg<=240 then requests[id]=GetTime();send(msg) end
end
function F.WorkshopSync()
    if not registered or not checkScope() or GetTime()-lastQuery<60 then return end
    lastQuery=GetTime();send("Q")
    if not initialShare then
        initialShare=true
        local records=store(false) or {};trimOrders(records)
        local name=F.OwnGuildCharacter()
        for _,o in pairs(records) do if equal(o.requester,name) or equal(o.actor,name) then share(o) end end
    end
end
local function receive(kind,data)
    if kind=="O" then
        local o=fromWire(data)
        if o and F.GuildMemberName(o.requester) and F.GuildMemberName(o.actor) then merge(o) end
    elseif kind=="M" then
        local f=unpackFields(data)
        if #f~=4 or #f[1]>200 then return end
        local list=readMaterials(f[4])
        if list and requests[f[1]] then
            materials[f[1]]={materials=list,outputMin=positive(f[2],999),outputMax=positive(f[3],999)}
            notify()
        end
    end
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN");frame:RegisterEvent("CHAT_MSG_ADDON")
frame:SetScript("OnEvent",function(_,event,p,msg,channel,sender)
    if event=="PLAYER_LOGIN" then
        local fn=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        if type(fn)=="function" then local ok,result=pcall(fn,prefix);registered=ok and result~=false end
        C_Timer.After(7+math.random()*4,F.WorkshopSync);return
    end
    if p~=prefix or channel~="GUILD" or not checkScope() or not F.Public(msg) or type(msg)~="string" or #msg>240 or not F.Public(sender) then return end
    local name=F.GuildMemberName(sender)
    if not name or equal(name,F.OwnGuildCharacter()) then return end
    if msg=="Q" then
        if GetTime()-lastReply<20 then return end
        lastReply=GetTime();local g=scope
        C_Timer.After(2+math.random()*6,function()
            if checkScope()~=g then return end
            local records=store(false) or {};trimOrders(records)
            for _,o in pairs(records) do share(o) end
        end)
    elseif msg:sub(1,2)=="M|" then
        local id=decode(msg:sub(3));local r=F.LocalRecipeDetails(id)
        if r and type(r.materials)=="table" then
            local g=scope
            C_Timer.After(1+math.random()*3,function()
                if checkScope()==g then enqueue("M",pack({id,r.outputMin or 0,r.outputMax or 0,materialData(r.materials)})) end
            end)
        end
    elseif msg:sub(1,2)=="H|" then
        local kind,token,n=msg:match("^H|([OM])|(%d+)|(%d+)$");n=positive(n,120)
        if kind and n then transfers[name]={kind=kind,token=token,n=n,got=0,parts={},at=GetTime()} end
    elseif msg:sub(1,2)=="D|" then
        local token,i,data=msg:match("^D|(%d+)|(%d+)|(.+)$")
        local r=transfers[name];i=positive(i,120)
        if not r or token~=r.token or not i or i>r.n or GetTime()-r.at>180 then return end
        if not r.parts[i] then r.parts[i]=data;r.got=r.got+1 end
        if r.got==r.n then transfers[name]=nil;receive(r.kind,table.concat(r.parts)) end
    end
end)
