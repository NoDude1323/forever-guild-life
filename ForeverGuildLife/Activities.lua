local _,F=...
local T=F.T
local prefix="FGLAct1"
local registered,loggedIn=false,false
local offlineGrace=180
local scope,own,records=nil,nil,{}
local serial=0
local lastQuery,lastShare=-1000,-1000
local function clock() return F.Value(F.Safe(GetServerTime),"number",nil) or time() end
local function key(s) return type(s)=="string" and s:lower() or "" end
local realm
local missingSince,notGuildSince
local lastActivityChange="none"
local guildSource="none"
local function guildKey()
    local inGuild=F.Safe(IsInGuild)
    guildSource="none"
    if not F.Public(inGuild) then return nil,false end
    if inGuild~=true and inGuild~=1 then return nil,inGuild==false or inGuild==0 end
    local name=F.Value(F.Safe(GetGuildInfo,"player"),"string",nil)
    if name and name~="" then
        guildSource="direct"
    else
        name=F.Value(F.guild,"string",nil)
        if name and name~="" then guildSource="roster" end
    end
    if not name or name=="" then return nil,false end
    -- Forever may supply an empty realm. Keep the same key convention as
    -- the workshop and 0.9.6, and keep it stable for this login.
    if realm==nil then realm=F.Value(F.Safe(GetRealmName),"string","") or "" end
    return realm.."|"..name,false
end
local restoreOwn,clearSaved
local function resetScope(g,reason)
    if own then clearSaved(scope,own) end
    if scope then lastActivityChange=reason end
    scope=g;own=nil;records={};lastQuery,lastShare=-1000,-1000
end
local function checkScope()
    local g,notGuild=guildKey()
    if not g then
        missingSince=missingSince or GetTime()
        if notGuild then
            notGuildSince=notGuildSince or GetTime()
            if scope and GetTime()-notGuildSince>=offlineGrace then resetScope(nil,"guild left") end
        else
            notGuildSince=nil
        end
        -- Do not discard local state when guild information is temporarily unavailable.
        -- No addon traffic is sent when membership or the guild name is unavailable.
        return nil
    end
    local recovered=missingSince~=nil
    missingSince,notGuildSince=nil,nil
    if g~=scope then resetScope(g,"guild changed") end
    if recovered then lastQuery,lastShare=-1000,-1000 end
    if loggedIn and not own and not F.demo then restoreOwn(g) end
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
-- SavedVariables are written by WoW on logout/reload; an abrupt process crash may lose recent data.
local function activityStore(g,create)
    if not g then return nil end
    local db=F.DB()
    if type(db.activeActivities)~="table" then
        if not create then return nil end
        db.activeActivities={}
    end
    if type(db.activeActivities[g])~="table" then
        if not create then return nil end
        db.activeActivities[g]={}
    end
    return db.activeActivities[g]
end
local function identity()
    local name,guid=F.OwnGuildCharacter()
    if not name or name=="" then return nil end
    local charKey=guid and guid~="" and ("guid:"..guid) or ("name:"..key(name))
    return charKey,name
end
clearSaved=function(g,r)
    local store=activityStore(g,false)
    if store and r and r.storageKey then store[r.storageKey]=nil end
end
local function persistOwn()
    if not own or not scope or not own.storageKey then return end
    local store=activityStore(scope,true)
    store[own.storageKey]={id=own.id,kind=own.kind,title=own.title,zone=own.zone,min=own.min,max=own.max,started=own.started,expires=own.expires,savedAt=clock()}
end
local function groupSize()
    local n=F.Value(F.Safe(GetNumGroupMembers),"number",0)
    n=math.max(1,math.min(40,math.floor(n)))
    local max=(n>5 or F.Safe(IsInRaid)==true) and 40 or 5
    return n,max
end
restoreOwn=function(g)
    local charKey,name=identity()
    if not charKey then return end
    local store=activityStore(g,false)
    if not store then return end
    local saved=store[charKey]
    if type(saved)~="table" then return end
    local t=clock()
    local kind,started,expires,seen=saved.kind,saved.started,saved.expires,saved.savedAt
    local min,max=saved.min,saved.max
    if type(kind)~="number" or not F.activityKinds[kind] or type(started)~="number" or type(expires)~="number" or type(seen)~="number" or expires<=t or expires-started>7200 or started>t or seen>t+30 or t-seen>=offlineGrace or type(min)~="number" or type(max)~="number" or min<0 or max<0 or min>60 or max>60 or (min>0 and max>0 and min>max) or type(saved.id)~="string" or not saved.id:match("^"..started..":%d+$") or clean(saved.title,100)~=saved.title or saved.title=="" or type(saved.zone)~="string" or clean(saved.zone,60)~=saved.zone then
        store[charKey]=nil;lastActivityChange="saved activity invalid or expired";return
    end
    local size,cap=groupSize()
    own={id=saved.id,owner=name,mine=true,kind=kind,title=saved.title,zone=saved.zone,min=min,max=max,size=size,cap=cap,started=started,expires=expires,seen=GetTime(),storageKey=charKey}
    serial=math.max(serial,tonumber(saved.id:match(":(%d+)$")) or 0)
    lastActivityChange="restored"
    lastShare=-1000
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
    persistOwn()
    local r=own
    local msg=table.concat({"A",r.id,r.kind,r.started,r.expires,r.min,r.max,r.size,r.cap,r.title,r.zone},"|")
    lastShare=GetTime()
    return send(msg)
end
local function prune()
    checkScope()
    local t=clock()
    local changed=false
    if own and own.expires<=t then clearSaved(scope,own);own=nil;changed=true;lastActivityChange="duration expired" end
    for k,r in pairs(records) do
        if r.expires<=t or GetTime()-r.seen>=offlineGrace then records[k]=nil;changed=true end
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
function F.CreateActivity(kind,title,min,max,duration,zone)
    if not checkScope() or F.demo then return false,T("Keine Gilde verfügbar.","No guild available.") end
    local charKey,name=identity()
    if not charKey then return false,T("Charakterdaten fehlen.","Character data unavailable.") end
    title=clean(title,100)
    zone=clean(zone,60)
    if not zone or zone=="" then zone=F.ActivityZone() end
    kind=tonumber(kind);min=tonumber(min) or 0;max=tonumber(max) or 0;duration=tonumber(duration)
    if not title or title=="" then return false,T("Bitte eine Aktivität beschreiben.","Enter an activity description.") end
    if not kind or not F.activityKinds[kind] or min<0 or max<0 or min>60 or max>60 or (min>0 and max>0 and min>max) or min~=math.floor(min) or max~=math.floor(max) then
        return false,T("Ungültiger Levelbereich.","Invalid level range.")
    end
    if duration~=30 and duration~=60 and duration~=120 then return false,T("Ungültige Dauer.","Invalid duration.") end
    serial=serial+1
    local t=clock()
    local size,cap=groupSize()
    own={id=t..":"..serial,owner=name,mine=true,kind=kind,title=title,zone=zone,min=min,max=max,size=size,cap=cap,started=t,expires=t+duration*60,seen=GetTime(),storageKey=charKey}
    lastActivityChange="published"
    persistOwn()
    local ok=share()
    notify()
    return true,not ok and T("Lokal erstellt, Gildenübertragung noch nicht bestätigt.","Created locally; guild delivery not confirmed yet.") or nil
end
function F.EndActivity()
    checkScope()
    if not own then return end
    local id=own.id
    clearSaved(scope,own);own=nil;lastActivityChange="ended manually";send("X|"..id);notify()
end
function F.ActivityDebug()
    local g=checkScope()
    local now=GetTime()
    print("FGL activity: guildReady="..tostring(g~=nil)..", scope="..tostring(scope~=nil)..", own="..tostring(own~=nil)..", missing="..(missingSince and math.floor(now-missingSince) or 0).."s, registered="..tostring(registered))
    local membership=F.Safe(IsInGuild)
    local direct=F.Value(F.Safe(GetGuildInfo,"player"),"string","")
    local reportedRealm=F.Value(F.Safe(GetRealmName),"string","")
    print("FGL activity API: inGuild="..(F.Public(membership) and tostring(membership) or "restricted")..", direct="..tostring(direct~="")..", roster="..tostring(type(F.guild)=="string" and F.guild~="")..", realm="..tostring(reportedRealm~="")..", source="..guildSource)
    print("FGL activity: last="..lastActivityChange..", remaining="..(own and math.max(0,own.expires-clock()) or 0).."s, heartbeat="..(lastShare>=0 and math.floor(now-lastShare) or -1).."s")
end
function F.ActivityRequest()
    if not registered or not checkScope() then return end
    if own and GetTime()-lastShare>=25 then share();notify() end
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
frame:RegisterEvent("GROUP_ROSTER_UPDATE");frame:RegisterEvent("PLAYER_GUILD_UPDATE");frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent",function(_,event,p,msg,channel,sender)
    if event=="PLAYER_LOGIN" then
        loggedIn=true
        local fn=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
        if type(fn)=="function" then local ok,result=pcall(fn,prefix);registered=ok and result~=false end
        C_Timer.After(1,F.ActivityRequest);C_Timer.After(6,F.ActivityRequest);return
    elseif event=="PLAYER_LOGOUT" then
        if own then
            if own.expires>clock() then persistOwn() else clearSaved(scope,own) end
        end
        return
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
    C_Timer.After(10,tick)
    local changed=prune()
    if own and GetTime()-lastShare>=25 then share();changed=true end
    -- Refresh elapsed times and expiry in the dashboard only.
    if changed or F.RefreshActivities then notify() end
end
C_Timer.After(10,tick)