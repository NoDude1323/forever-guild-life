local _,F=...
local T=F.T
local prefix="FGLAct1"
local registered=false
local scope,own,records=nil,nil,{}
local serial=0
local lastQuery,lastShare=-1000,-1000
local function clock() return F.Value(F.Safe(GetServerTime),"number",nil) or time() end
local function key(s) return type(s)=="string" and s:lower() or "" end
local function guildKey()
    if not IsInGuild() then return nil end
    local name=F.Value(F.Safe(GetGuildInfo,"player"),"string",nil) or F.guild
    if not name then return nil end
    return (F.Value(F.Safe(GetRealmName),"string","") or "").."|"..name
end
local function checkScope()
    local g=guildKey()
    if g~=scope then scope=g;own=nil;records={};lastQuery,lastShare=-1000,-1000 end
    return g
end
local function notify()
    if F.RefreshActivities then F.RefreshActivities() end
end
local function clean(s,limit)
    s=type(s)=="string" and s or ""
    s=s:gsub("[%c|]"," "):gsub("^%s+",""):gsub("%s+$","")
    while #s>limit do
        local shortened=s:gsub("[%z\1-\127\194-\244][\128-\191]*$","")
        if shortened==s then return nil end
        s=shortened
    end
    return s
end
F.activityKinds={T("Questen","Questing"),T("Farmen","Farming"),"Dungeon","PvP",T("Sonstiges","Other")}
function F.ActivityZone()
    return clean(F.Value(F.Safe(GetRealZoneText),"string",nil) or F.Value(F.Safe(GetZoneText),"string",""),60) or ""
end
local function groupSize()
    local n=F.Value(F.Safe(GetNumGroupMembers),"number",0)
    n=math.max(1,math.min(40,math.floor(n)))
    local max=(n>5 or F.Safe(IsInRaid)==true) and 40 or 5
    return n,max
end
local function send(msg)
    if not registered or not checkScope() or #msg>240 then return false end
    local fn=C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    if type(fn)~="function" then return false end
    local ok,res=pcall(fn,prefix,msg,"GUILD")
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and (res==nil or res==true or res==0 or success~=nil and res==success)
end
local function share()
    if not checkScope() or not own or own.expires<=clock() then return false end
    own.size,own.cap=groupSize()
    own.seen=GetTime()
    local r=own
    local msg=table.concat({"A",r.id,r.kind,r.started,r.expires,r.min,r.max,r.size,r.cap,r.title,r.zone},"|")
    lastShare=GetTime()
    return send(msg)
end
local function prune()
    checkScope()
    local t=clock()
    local changed=false
    if own and own.expires<=t then own=nil;changed=true end
    for k,r in pairs(records) do
        if r.expires<=t or GetTime()-r.seen>95 then records[k]=nil;changed=true end
    end
    return changed
end
function F.OwnActivity() prune();return own end
function F.ActiveActivities()
    prune()
    local list={}
    if own then list[#list+1]=own end
    for _,r in pairs(records) do list[#list+1]=r end
    table.sort(list,function(a,b)
        if a.mine~=b.mine then return a.mine==true end
        if a.started~=b.started then return a.started>b.started end
        return a.owner<b.owner
    end)
    return list
end
function F.CreateActivity(kind,title,min,max,duration)
    if not checkScope() or F.demo then return false,T("Keine Gilde verfügbar.","No guild available.") end
    local name=F.OwnGuildCharacter()
    if not name then return false,T("Charakterdaten fehlen.","Character data unavailable.") end
    title=clean(title,100)
    kind=tonumber(kind);min=tonumber(min) or 0;max=tonumber(max) or 0;duration=tonumber(duration)
    if not title or title=="" then return false,T("Bitte eine Aktivität beschreiben.","Enter an activity description.") end
    if not kind or not F.activityKinds[kind] or min<0 or max<0 or min>60 or max>60 or (min>0 and max>0 and min>max) or min~=math.floor(min) or max~=math.floor(max) then
        return false,T("Ungültiger Levelbereich.","Invalid level range.")
    end
    if duration~=30 and duration~=60 and duration~=120 then return false,T("Ungültige Dauer.","Invalid duration.") end
    serial=serial+1
    local t=clock()
    local size,cap=groupSize()
    own={id=t..":"..serial,owner=name,mine=true,kind=kind,title=title,zone=F.ActivityZone(),min=min,max=max,size=size,cap=cap,started=t,expires=t+duration*60,seen=GetTime()}
    local ok=share()
    notify()
    return true,not ok and T("Lokal erstellt, Gildenübertragung noch nicht bestätigt.","Created locally; guild delivery not confirmed yet.") or nil
end
function F.EndActivity()
    checkScope()
    if not own then return end
    local id=own.id
    own=nil;send("X|"..id);notify()
end
function F.ActivityRequest()
    if not registered or not checkScope() then return end
    if GetTime()-lastQuery>=20 then lastQuery=GetTime();send("Q") end
end
local function positive(v,lo,hi)
    v=tonumber(v)
    if v and v>=lo and v<=hi and v==math.floor(v) then return v end
end
local function decode(msg,sender)
    local id,kind,started,expires,min,max,size,cap,title,zone=msg:match("^A|(%d+:%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)$")
    if not id then return end
    local t=clock()
    kind=positive(kind,1,#F.activityKinds);started=positive(started,1,9999999999);expires=positive(expires,1,9999999999)
    min=positive(min,0,60);max=positive(max,0,60);size=positive(size,1,40);cap=positive(cap,5,40)
    if not kind or not started or not expires or expires<=t or started>t+30 or expires-started>7200 or expires<=started or not min or not max or (min>0 and max>0 and min>max) or not size or not cap or size>cap or #id>30 or #title<1 or #title>100 or #zone>60 then return end
    if (cap~=5 and cap~=40) or not id:match("^"..started..":%d+$") or clean(title,100)~=title or clean(zone,60)~=zone then return end
    local old=records[key(sender)]
    if old and old.started>started then return end
    records[key(sender)]={id=id,owner=sender,kind=kind,started=started,expires=expires,min=min,max=max,size=size,cap=cap,title=title,zone=zone,seen=GetTime(),mine=false}
    notify()
end
local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN");frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("GROUP_ROSTER_UPDATE");frame:RegisterEvent("PLAYER_GUILD_UPDATE")
frame:SetScript("OnEvent",function(_,event,p,msg,channel,sender)
    if event=="PLAYER_LOGIN" then
        local fn=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        if type(fn)=="function" then local ok,result=pcall(fn,prefix);registered=ok and result~=false end
        C_Timer.After(6,F.ActivityRequest);return
    elseif event=="GROUP_ROSTER_UPDATE" then
        if checkScope() and own and GetTime()-lastShare>=3 then share();notify() end;return
    elseif event=="PLAYER_GUILD_UPDATE" then checkScope();F.ActivityRequest();notify();return end
    if p~=prefix or channel~="GUILD" or not checkScope() or not F.Public(msg) or type(msg)~="string" or #msg>240 or not F.Public(sender) then return end
    local name=F.GuildMemberName(sender)
    if not name or key(name)==key(F.OwnGuildCharacter()) then return end
    if msg=="Q" then
        if own and GetTime()-lastShare>=5 then
            local g=scope
            C_Timer.After(.5+math.random()*1.5,function() if checkScope()==g and own and GetTime()-lastShare>=5 then share() end end)
        end
    elseif msg:sub(1,2)=="X|" then
        local r=records[key(name)];if r and r.id==msg:sub(3) then records[key(name)]=nil;notify() end
    elseif msg:sub(1,2)=="A|" then decode(msg,name) end
end)
local function tick()
    local changed=prune()
    if own and GetTime()-lastShare>=25 then share();changed=true end
    -- Refresh elapsed times and expiry in the dashboard only.
    if changed or F.RefreshActivities then notify() end
    C_Timer.After(10,tick)
end
C_Timer.After(10,tick)