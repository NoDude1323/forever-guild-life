local _, F = ...
F.version = "0.9.5"
local de = GetLocale() == "deDE"
function F.T(a,b) return de and a or b end
local T = F.T
F.members = {}
F.guild = nil
F.demo = false
function F.Safe(fn,...)
    if type(fn) ~= "function" then return nil end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q = pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q end
end
function F.Public(v)
    return not issecretvalue or not issecretvalue(v)
end
function F.Value(v,kind,fallback)
    if F.Public(v) and type(v)==kind then return v end
    return fallback
end
function F.DB()
    if type(ForeverGuildLifeDB)~="table" then ForeverGuildLifeDB={} end
    return ForeverGuildLifeDB
end
function F.Request()
    if F.demo or not IsInGuild() then return end
    F.Safe(C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster)
end
function F.Scan()
    if F.demo then return end
    local guild = F.Value(F.Safe(GetGuildInfo,"player"),"string",nil)
    if not IsInGuild() then F.guild=nil; F.members={}; return end
    if guild and guild~=F.guild then F.members={}; F.guild=guild end
    local count=F.Value(F.Safe(GetNumGuildMembers),"number",0)
    if count==0 then return end
    local list={}
    for i=1,count do
        local name,rank,_,level,class,zone,_,_,online,_,classFile,_,_,mobile,_,_,guid=F.Safe(GetGuildRosterInfo,i)
        name=F.Value(name,"string",nil)
        if name then
            list[#list+1]={name=name,guid=F.Value(guid,"string",nil),rank=F.Value(rank,"string","-"),
                level=F.Value(level,"number",0),class=F.Value(class,"string","-"),
                classFile=F.Value(classFile,"string",""),zone=F.Value(zone,"string","-"),
                online=F.Public(online) and (online==true or online==1) and not (F.Public(mobile) and mobile==true)}
        end
    end
    if #list>0 then F.members=list end
end
local demoNames={"Aelira","Thorgar","Mirella","Veyron","Ardan","Selina","Darian","Elowen","Bram","Talia","Nerion","Kora","Riven","Elandra","Marek","Fenna"}
local classes={"MAGE","WARRIOR","PRIEST","ROGUE","HUNTER","DRUID","PALADIN","WARLOCK"}
function F.GetMembers()
    if not F.demo then return F.members end
    local list={}
    for i,name in ipairs(demoNames) do
        local class=classes[(i-1)%#classes+1]
        local localized=(LOCALIZED_CLASS_NAMES_MALE or {})[class] or class
        list[i]={name=name,rank=T("Mitglied","Member"),level=18+(i*7)%43,class=localized,classFile=class,zone=T("Sturmwind","Stormwind"),online=i%3~=0}
    end
    return list
end
local lastCalendar=-1000
F.calendarState={count=nil,parsed=0,updates=0}
function F.NativeCalendarOpen()
    for _,f in pairs({CalendarFrame,CalendarCreateEventFrame,CalendarViewEventFrame}) do
        if f and F.Safe(f.IsVisible or f.IsShown,f)==true then return true end
    end
    return false
end
function F.RequestCalendar(force)
    if F.demo or F.NativeCalendarOpen() then return end
    if not force and GetTime()-lastCalendar<30 then return end
    lastCalendar=GetTime()
    F.Safe(C_Calendar and C_Calendar.OpenCalendar)
end
function F.Calendar()
    if F.demo then return {{title=T("Gemeinsamer Dungeonabend","Dungeon night"),date="30.12.2026 20:00",capacity=5},{title=T("Gilden-Raid","Guild raid"),date="02.01.2027 19:30",capacity=10}} end
    if not C_Calendar or not C_Calendar.GetNumGuildEvents or not C_Calendar.GetGuildEventInfo then return {},T("Kalender-API nicht verfügbar.","Calendar API unavailable.") end
    local n=F.Value(F.Safe(C_Calendar.GetNumGuildEvents),"number",nil)
    F.calendarState.count=n
    if not n then return {},T("Kalenderdaten noch nicht verfügbar.","Calendar data not ready.") end

    local out={}
    for i=1,n do
        local e=F.Safe(C_Calendar.GetGuildEventInfo,i)
        if F.Public(e) and type(e)=="table" then
            local title=F.Value(e.title,"string",nil)
            local y,m,d=F.Value(e.year,"number",0),F.Value(e.month,"number",0),F.Value(e.monthDay,"number",0)
            local h,min=F.Value(e.hour,"number",0),F.Value(e.minute,"number",0)
            local typ=F.Value(e.calendarType,"string","GUILD_EVENT")
            if title and y>0 and m>0 and d>0 and (typ=="GUILD_EVENT" or typ=="GUILD_ANNOUNCEMENT") then
                out[#out+1]={id=F.Value(e.eventID,"number",0),index=i,eventType=F.Value(e.eventType,"number",4),calendarType=F.Value(e.calendarType,"string","GUILD_EVENT"),title=title,date=string.format("%02d.%02d.%04d %02d:%02d",d,m,y,h,min),sort=y*100000000+m*1000000+d*10000+h*100+min}
            end
        end
    end
    table.sort(out,function(a,b) return a.sort<b.sort end)
    F.calendarState.parsed=#out
    if #out==0 then return out,n==0 and T("WoW meldet 0 Gildentermine. Bitte Testtermin anlegen.","WoW reports 0 guild events. Please create a test event.") or T("Kalenderdaten erhalten, aber nicht lesbar: ","Calendar returned entries, but none parsed: ")..n end
    return out
end
function F.CalendarDebug()
    F.Calendar(); print("FGL calendar: API="..tostring(C_Calendar and type(C_Calendar.GetNumGuildEvents)=="function")..", count="..tostring(F.calendarState.count)..", parsed="..F.calendarState.parsed..", updates="..F.calendarState.updates..", native="..tostring(F.NativeCalendarOpen()))
end
local classicSkills={
    {171,"Alchemie","Alchemy"},{164,"Schmiedekunst","Blacksmithing"},
    {333,"Verzauberkunst","Enchanting"},{202,"Ingenieurskunst","Engineering"},
    {182,"Kräuterkunde","Herbalism"},{165,"Lederverarbeitung","Leatherworking"},
    {186,"Bergbau","Mining"},{393,"Kürschnerei","Skinning"},{197,"Schneiderei","Tailoring"},
    {185,"Kochkunst","Cooking"},{129,"Erste Hilfe","First Aid"},{356,"Angeln","Fishing"},
    {755,"Juwelenschleifen","Jewelcrafting"},{773,"Inschriftenkunde","Inscription"}
}
function F.ClassicProfessionID(name)
    if type(name)~="string" then return nil end
    for _,v in ipairs(classicSkills) do
        if name:lower()==v[2]:lower() or name:lower()==v[3]:lower() then return v[1] end
    end
end
function F.Professions()
    if F.demo then return {{name=T("Alchemie","Alchemy"),skill="225 / 300"},{name=T("Kräuterkunde","Herbalism"),skill="280 / 300"}} end
    local out,seen={},{}
    local function add(name,id,skill,maxSkill)
        if not F.Public(name) or type(name)~="string" or name=="" or seen[name:lower()] then return end
        skill=F.Value(skill,"number",0);maxSkill=F.Value(maxSkill,"number",0)
        id=F.Value(id,"number",0);if id==0 then id=F.ClassicProfessionID(name) or 0 end
        seen[name:lower()]=true
        out[#out+1]={name=name,id=id,current=skill,max=maxSkill,skill=skill.." / "..maxSkill}
    end
    if type(GetProfessions)=="function" and type(GetProfessionInfo)=="function" then
        local a,b,c,d,e,f=F.Safe(GetProfessions)
        for _,id in pairs({a,b,c,d,e,f}) do
            if F.Public(id) and type(id)=="number" then
                local name,_,skill,maxSkill,_,_,skillLine=F.Safe(GetProfessionInfo,id)
                add(name,skillLine,skill,maxSkill)
            end
        end
    end
    local n=F.Value(F.Safe(GetNumSkillLines),"number",0)
    for i=1,math.min(n,500) do
        local name,header,_,rank,_,_,maxRank=F.Safe(GetSkillLineInfo,i)
        local id=F.Public(name) and F.ClassicProfessionID(name)
        if id and F.Public(header) and not header then add(name,id,rank,maxRank) end
    end
    table.sort(out,function(a,b) return a.name<b.name end)
    return out
end
local evt=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE","CALENDAR_UPDATE_EVENT_LIST","CALENDAR_UPDATE_GUILD_EVENTS","TRADE_SKILL_LIST_UPDATE","SKILL_LINES_CHANGED"}) do pcall(evt.RegisterEvent,evt,e) end
local pending=false
evt:SetScript("OnEvent",function(_,event)
    if event=="CALENDAR_UPDATE_EVENT_LIST" or event=="CALENDAR_UPDATE_GUILD_EVENTS" then F.calendarState.updates=F.calendarState.updates+1 end
    if event=="PLAYER_LOGIN" or event=="PLAYER_GUILD_UPDATE" then F.Request() end
    if not pending then
        pending=true
        C_Timer.After(.3,function()
            pending=false
            F.Scan()
            if F.Refresh then F.Refresh() end
        end)
    end
end)









