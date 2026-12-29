local _,F=...
local T=F.T
local C=C_Calendar
local panel,form,detail,rows,body,scroll,notice,header,summary,editBtn,yesBtn,maybeBtn,noBtn,saveBtn,kindBtn
local titleBox,dateBox,timeBox,descBox
local descriptionScroll,descriptionBody,descriptionText,descriptionValue
local current,editing,pending,owned,formKind
local dungeonContext,formHint,nativeBtn
local dungeonInfo,roleInfo,dungeonBtn,picker
local eventPerm={}
local writing,writeBlocked,lastAPI=false,false,"-"
local writeTrace={}
local eventTypes={[0]=T("Raid","Raid"),[1]="Dungeon",[2]="PvP",[3]=T("Treffen","Meeting"),[4]=T("Sonstiges","Other"),[5]="Heroic"}
local statusNames={[0]=T("Eingeladen","Invited"),[1]=T("Verfügbar","Available"),[2]=T("Abgesagt","Declined"),[3]=T("Bestätigt","Confirmed"),[4]=T("Abwesend","Out"),[5]=T("Ersatz","Standby"),[6]=T("Angemeldet","Signed up"),[7]=T("Offen","Not signed up"),[8]=T("Vielleicht","Tentative")}
local function nativeOpen()
    return F.NativeCalendarOpen()
end
local function call(fn,...)
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,...)
    return ok and result~=false
end
local function trace(line)
    writeTrace[#writeTrace+1]=line
    if #writeTrace>18 then table.remove(writeTrace,1) end
end
function F.CalendarWriteTrace()
    print("FGL calendar write | blocked="..tostring(writeBlocked))
    if #writeTrace==0 then print("FGL: no calendar write attempted") end
    for _,line in ipairs(writeTrace) do print("FGL: "..line) end
end
local function writeCall(name,fn,...)
    if writeBlocked then return false end
    lastAPI=name
    trace("CALL "..name)
    if type(fn)~="function" then trace("MISSING "..name);return false end
    local ok,result=pcall(fn,...)
    if not ok then
        trace("ERROR "..name.." ("..(F.Public(result) and type(result)=="string" and result:sub(1,120) or "unknown")..")")
        return false
    end
    trace((writeBlocked and "BLOCKED " or "RETURN ")..name.." = "..(F.Public(result) and tostring(result) or "secret"))
    return not writeBlocked and result~=false
end
local function tablevalue(v)
    return F.Public(v) and type(v)=="table" and v or nil
end
local function num(v,d) return F.Value(v,"number",d) end
local function str(v,d) return F.Value(v,"string",d or "") end
local function stamp(y,m,d,h,mi)
    return y*100000000+m*1000000+d*10000+h*100+mi
end
local function timeStamp(t)
    if not tablevalue(t) then return nil end
    local y,m,d=num(t.year,0),num(t.month,0),num(t.monthDay,0)
    if y<2000 or m<1 or d<1 then return nil end
    return stamp(y,m,d,num(t.hour,0),num(t.minute,0))
end
local function now()
    return tablevalue(F.Safe(C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime))
end
local function info()
    return C and tablevalue(F.Safe(C.GetEventInfo))
end
local function match(e,item)
    if not e or not item then return false end
    local typ=str(e.calendarType)
    if typ~="GUILD_EVENT" and typ~="GUILD_ANNOUNCEMENT" then return false end
    local id=num(e.eventID,0)
    if id~=0 and item.id and item.id~=0 and id~=item.id then return false end
    return str(e.title)==item.title and timeStamp(e.time)==item.sort
end
local function same(a,b)
    if a.id and b.id and a.id~=0 and b.id~=0 then return a.id==b.id end
    return a.title==b.title and a.sort==b.sort
end
local function liveItem(item)
    local list=F.Calendar()
    local found
    for _,v in ipairs(list) do
        if same(v,item) then
            if found then return nil end
            found=v
        end
    end
    return found
end
local function message(s) if notice then notice:SetText(s or "") end end
local function guard()
    C=C_Calendar or C
    if F.demo then return false end
    if not C or nativeOpen() then message(T("Bitte den normalen WoW-Kalender schließen.","Please close the native WoW calendar."));return false end
    if InCombatLockdown and InCombatLockdown() then message(T("Im Kampf nicht verfügbar.","Unavailable in combat."));return false end
    return true
end
local function closeOwned()
    if owned and not F.demo and not nativeOpen() and C and match(info(),owned) then call(C.CloseEvent) end
    owned=nil
end
local function readInvites(e)
    local out={}
    local count=num(F.Safe(C.GetNumInvites),nil) or num(F.Safe(C.EventGetNumInvites),0)
    for i=1,math.min(count,500) do
        local v=tablevalue(F.Safe(C.EventGetInvite,i))
        if v then
            local name=str(v.name)
            if name~="" then
                local st=num(v.inviteStatus,-1)
                out[#out+1]={name=name,index=i,class=str(v.classFilename),status=st,mine=F.Public(v.inviteIsMine) and v.inviteIsMine==true,mod=str(v.modStatus)}
            end
        end
    end
    table.sort(out,function(a,b) return a.name<b.name end)
    return out
end
local countCache={}
local batch
local detailOpenedAt=0
local nativeRefreshPending=false
local function eventKey(e)
    return e.id and e.id~=0 and "id:"..e.id or e.title.."|"..tostring(e.sort)
end
-- A native calendar's invite limit is not a planned group size. Accept an
-- explicit [5] or [Plätze: 5] marker, or use the standard five-player dungeon size.
local function explicitCapacity(text)
    if type(text)~="string" then return nil end
    local n=tonumber(text:match("%[(%d+)%]") or text:match("%[[Pp]lätze:%s*(%d+)%]") or text:match("%[[Ss]ize:%s*(%d+)%]"))
    return n and n>=1 and n<=40 and n or nil
end
local function eventAssignments(create)
    if not F.guild then return nil end
    local db=F.DB()
    if type(db.eventDungeons)~="table" then if not create then return nil end;db.eventDungeons={} end
    if type(db.eventDungeons[F.guild])~="table" then if not create then return nil end;db.eventDungeons[F.guild]={} end
    return db.eventDungeons[F.guild]
end
function F.EventDungeon(e,description)
    local cached=countCache[eventKey(e)]
    local desc=description~=nil and description or cached and cached.description or ""
    local d,min=F.DungeonFromMarker(desc)
    if not d then d,min=F.DungeonFromMarker(e.title) end
    if d then return d,min,"shared" end
    local records=eventAssignments(false)
    local chosen=records and records[eventKey(e)]
    if chosen=="none" then return nil end
    d=F.DungeonByID(chosen) or F.DungeonByTitle(e.title)
    if d then local low=F.Range(d);return d,low,chosen and "local" or "title" end
end
local function assignDungeon(e,id)
    local records=eventAssignments(true)
    if records then records[eventKey(e)]=id end
end
local function capacity(e,description)
    local cached=countCache[eventKey(e)]
    if description==nil and cached then description=cached.description end
    local d=F.EventDungeon(e,description)
    return explicitCapacity(e.title) or explicitCapacity(description or "") or (d or e.eventType==1 or e.eventType==5) and 5 or nil
end
local function saveCount(e,list,details)
    local yes=0
    for _,v in ipairs(list) do if v.status==1 or v.status==3 or v.status==6 then yes=yes+1 end end
    local old=countCache[eventKey(e)]
    local desc=details and F.Value(details.description,"string",nil)
    if desc==nil and old and not old.stale then desc=old.description end
    countCache[eventKey(e)]={count=yes,participants=list,description=desc,at=GetTime()}
end
function F.CalendarYesCount(e)
    if F.demo then return e.title and (e.title:find("Raid",1,true) and 14 or 4) or 0 end
    local v=countCache[eventKey(e)]
    return v and not v.stale and v.count or nil
end
function F.MarkCalendarStale()
    for _,v in pairs(countCache) do v.stale=true end
end
function F.CalendarCapacity(e)
    if F.demo then return e.capacity end
    local v=countCache[eventKey(e)]
    return capacity(e,v and v.description)
end
local function levelAllowed(e,description)
    local d,min=F.EventDungeon(e,description)
    if not d then return true end
    local level=num(F.Safe(UnitLevel,"player"),0)
    return level>0 and level>=min,min,level
end
function F.UpcomingEvents()
    local events=F.Calendar()
    local out={}
    local stampNow=timeStamp(now())
    for _,e in ipairs(events) do
        if F.demo or not stampNow or (e.sort and e.sort>=stampNow) then
            out[#out+1]=e
            if #out>=2 then break end
        end
    end
    return out
end
function F.CancelCalendarCounts()
    local b=batch;batch=nil
    if b and b.item and not nativeOpen() and C and match(info(),b.item) then call(C.CloseEvent) end
end
function F.StartCalendarCounts(overview)
    F.CancelCalendarCounts()
    if F.demo or pending or nativeOpen() or (panel and panel:IsShown()) or not C_Calendar or (InCombatLockdown and InCombatLockdown()) then return end
    C=C_Calendar
    local n=now();local shown=tablevalue(F.Safe(C.GetMonthInfo,0))
    if n and shown and (shown.month~=n.month or shown.year~=n.year) then call(C.SetAbsMonth,n.month,n.year) end
    local events=overview and F.UpcomingEvents() or F.Calendar()
    local b={index=0};batch=b
    local function active()
        return batch==b and not F.demo and not nativeOpen() and F.CalendarListVisible and F.CalendarListVisible(overview) and not (InCombatLockdown and InCombatLockdown())
    end
    local nextItem
    local function finish(item)
        if match(info(),item) and not nativeOpen() then call(C.CloseEvent) end
        b.item=nil
        if F.Refresh then F.Refresh() end
        if active() then C_Timer.After(.8,nextItem) end
    end
    nextItem=function()
        if not active() then if batch==b then F.CancelCalendarCounts() end;return end
        b.index=b.index+1
        local item=events[b.index]
        if not item or b.index>20 then batch=nil;return end
        item=liveItem(item)
        if not item then C_Timer.After(.8,nextItem);return end
        local sel=item.id and item.id~=0 and tablevalue(F.Safe(C.GetEventIndexInfo,item.id)) or nil
        if not sel then sel=tablevalue(F.Safe(C.GetGuildEventSelectionInfo,item.index)) end
        local day=sel and num(sel.monthDay,nil);local idx=sel and num(sel.eventIndex,nil)
        if not day or not idx then C_Timer.After(.8,nextItem);return end
        b.item=item
        if not call(C.OpenEvent,num(sel.offsetMonths,num(sel.offsetMonth,0)),day,idx) then b.item=nil;C_Timer.After(.8,nextItem);return end
        local attempt=0
        local function read()
            if not active() then if batch==b then F.CancelCalendarCounts() end;return end
            attempt=attempt+1
            local e=info()
            if match(e,item) then
                local n=num(F.Safe(C.GetNumInvites),nil) or num(F.Safe(C.EventGetNumInvites),nil)
                if n~=nil and (n>0 or attempt>=3) then
                    local list=readInvites(e)
                    if (#list>0 and (#list==n or attempt>=3)) or n==0 and attempt>=3 then saveCount(item,list,e);finish(item);return end
                end
            end
            if attempt>=4 then finish(item);return end
            C_Timer.After(.7,read)
        end
        C_Timer.After(.6,read)
    end
    nextItem()
    return true
end

local function makeLabel(p,text,x,y,w,h,large)
    local f=p:CreateFontString(nil,"OVERLAY",large and "GameFontNormalLarge" or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetWordWrap(false);f:SetText(text or "");return f
end
local function button(p,text,x,y,w,h,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,h);b:SetText(text);b:SetScript("OnClick",fn);return b
end
local function edit(p,x,y,w,max)
    local e=CreateFrame("EditBox",nil,p,"InputBoxTemplate");e:SetPoint("TOPLEFT",x,y);e:SetSize(w,26);e:SetAutoFocus(false);e:SetMaxLetters(max)
    e:SetScript("OnEnterPressed",function(s) s:ClearFocus() end);e:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
    return e
end
local lastParticipants={}
local function setParticipants(list)
    lastParticipants=list
    body:SetHeight(math.max(1,#list*23))
    for i,v in ipairs(list) do
        local r=rows[i]
        if not r then
            r=CreateFrame("Frame",nil,body);r:SetSize(610,23);r:SetPoint("TOPLEFT",0,-(i-1)*23)
            local bg=r:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints()
            if i%2==0 then bg:SetColorTexture(.16,.12,.085,.9) else bg:SetColorTexture(.105,.081,.060,.86) end
            r.name=makeLabel(r,"",5,0,245,23)
            r.role=makeLabel(r,"",250,0,205,23)
            r.status=makeLabel(r,"",455,0,150,23)
            rows[i]=r
        end
        r.name:SetText(v.name);r.name:SetTextColor(1,1,1)
        local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[v.class]
        if color then r.name:SetTextColor(color.r,color.g,color.b) end
        r.role:SetText(str(F.Safe(F.RoleText,v.name),"-"));r.role:SetTextColor(.85,.75,.49)
        r.status:SetText(statusNames[v.status] or "-")
        r.status:SetTextColor(v.status==2 and 1 or .85,v.status==2 and .4 or .75,v.status==2 and .4 or .49)
        r:Show()
    end
    for i=#list+1,#rows do rows[i]:Hide() end
    if scroll.UpdateScrollChildRect then F.Safe(scroll.UpdateScrollChildRect,scroll) end
end
local function updateDungeonInfo(list,description)
    if not current or not dungeonInfo then return end
    local d,min,source=F.EventDungeon(current,description)
    if not d then
        dungeonInfo:SetText(T("Kein Dungeon zugeordnet","No dungeon assigned"));dungeonInfo:SetTextColor(.85,.75,.49);roleInfo:SetText("")
        return
    end
    local allowed,_,level=levelAllowed(current,description)
    local tag=source=="shared" and T(" (Gilde)"," (guild)") or source=="local" and T(" (lokal)"," (local)") or ""
    dungeonInfo:SetText(d[2]..tag.."  |  "..T("Ab Level ","From level ")..min.."  |  "..T("Du: ","You: ")..level)
    if allowed then dungeonInfo:SetTextColor(.85,.75,.49) else dungeonInfo:SetTextColor(1,.35,.3) end
    if list and capacity(current,description)==5 then
        local t,h,dd,u=F.DungeonGroupSlots(list,function(name) return F.Safe(F.RoleFor,name) end)
        roleInfo:SetText(T("Rollen: Tank ","Roles: Tank ")..t.."/1  |  "..T("Heiler ","Healer ")..h.."/1  |  DD "..dd.."/3"..(u>0 and ("  |  "..T("Ohne Rolle: ","Unknown: ")..u) or ""))
        if t==1 and h==1 and dd==3 then roleInfo:SetTextColor(.45,.85,.44) else roleInfo:SetTextColor(1,.82,.16) end
    else roleInfo:SetText("") end
end
function F.RefreshCalendarRoles()
    if panel and panel:IsShown() and detail and detail:IsShown() then
        setParticipants(lastParticipants)
        local e=info()
        updateDungeonInfo(lastParticipants,match(e,current) and str(e.description) or nil)
    end
end
local function actions(enabled)
    nativeBtn:SetEnabled(not F.demo and not pending)
    yesBtn:SetEnabled(false);maybeBtn:SetEnabled(false);noBtn:SetEnabled(false)
end
-- Keep event information separate from transient loading/response messages.
local function setDescription(value,reset)
    if not descriptionText or (not reset and descriptionValue==value) then return end
    descriptionValue=value
    local text=value
    if text==nil then text=T("Beschreibung wird geladen...","Loading description...")
    elseif text:match("^%s*$") then text=T("Keine Beschreibung hinterlegt.","No description provided.") end
    descriptionText:SetHeight(0)
    descriptionText:SetText(text)
    local height=math.max(1,math.ceil(descriptionText:GetStringHeight())+4)
    descriptionText:SetHeight(height)
    descriptionBody:SetHeight(math.max(descriptionScroll:GetHeight(),height))
    if descriptionScroll.UpdateScrollChildRect then F.Safe(descriptionScroll.UpdateScrollChildRect,descriptionScroll) end
    descriptionScroll:SetVerticalScroll(0)
end
-- Choose an action for the player's own invite only. Editing rights are not
-- evidence that the player created the event. Never use RemoveEvent here.
local function ownResponse(e,list)
    local status=num(e.inviteStatus,7)
    local own
    for _,v in ipairs(list) do
        if v.mine then
            if own then return status,nil end
            own=v;status=v.status
        end
    end
    return status,own
end
local function responseAction(e,list,which)
    local status,own=ownResponse(e,list)
    local sign=num(e.inviteType,1)==1
    local accepted=status==1 or status==3 or status==6
    local tentative=status==5 or status==8
    local declined=status==2 or status==4
    if which=="yes" and accepted or which=="maybe" and tentative or which=="no" and (declined or sign and not accepted and not tentative) then return nil end
    if which=="no" and own and own.mod=="CREATOR" then return nil end
    if which=="yes" and sign and (status==7 or status==0 or declined) then return C.EventSignUp,"EventSignUp" end
    -- A moderator can change their own invite only to a status offered by
    -- the calendar API. Re-read the invite index when the button is clicked.
    if own and own.index and F.Safe(C.EventCanEdit)==true and type(C.EventSetInviteStatus)=="function" then
        local options=tablevalue(F.Safe(C.EventGetStatusOptions,own.index))
        if options then
            local allowed={}
            for _,option in ipairs(options) do
                if tablevalue(option) then local id=num(option.status,nil);if id then allowed[id]=true end end
            end
            local choices=which=="yes" and {1,6,3} or which=="maybe" and {8,5} or {2,4}
            for _,id in ipairs(choices) do
                if allowed[id] then return C.EventSetInviteStatus,"EventSetInviteStatus",own.index,id end
            end
        end
    end
    -- These are response APIs, not event deletion APIs.
    if which=="yes" then
        return C.EventAvailable,"EventAvailable"
    elseif which=="maybe" then return C.EventTentative,"EventTentative"
    elseif which=="no" then return C.EventDecline,"EventDecline" end
end
local function render()
    if not panel or not panel:IsShown() or not detail:IsShown() or not current then return end
    header:SetText(current.title)
    if F.demo then
        local list={{name="Aelira",class="MAGE",status=6},{name="Thorgar",class="WARRIOR",status=3},{name="Mirella",class="PRIEST",status=8},{name="Veyron",class="ROGUE",status=2}}
        setDescription("");setParticipants(list);summary:SetText(current.date.."  |  "..T("Teilnehmer: 4 (Demo)","Participants: 4 (demo)"));actions(false);message(T("Demo: keine Kalenderänderungen.","Demo: no calendar changes."));return
    end
    if nativeOpen() then actions(false);message(T("Bitte den normalen WoW-Kalender schließen.","Please close the native WoW calendar."));return end
    local e=info()
    if not match(e,current) or not owned or not same(owned,current) then actions(false);message(T("Kalenderdetails nicht geöffnet. WoW-Kalender nutzen oder /fgl event.","Calendar details not open. Use WoW calendar or /fgl event."));return end
    local liveDescription=F.Value(e.description,"string",nil)
    if liveDescription~=nil then setDescription(liveDescription) end
    local list=readInvites(e)
    local cached=countCache[eventKey(current)]
    local inviteCount=num(F.Safe(C.GetNumInvites),nil) or num(F.Safe(C.EventGetNumInvites),nil)
    -- A reported invite count can include rows the client does not expose.
    -- Display every readable participant instead of discarding the whole list.
    if #list==0 and (inviteCount==nil or inviteCount>0 or GetTime()-detailOpenedAt<3) then
        local previous=cached and not cached.stale and cached.participants or {}
        setParticipants(previous)
        updateDungeonInfo(#previous>0 and previous or nil,str(e.description))
        actions(false)
        summary:SetText(current.date.."  |  "..T("Teilnehmer werden aktualisiert","Updating participants"))
        message(T("Warte auf vollständige Kalenderdaten.","Waiting for complete calendar data."))
        return
    end
    saveCount(current,list,e)
    setParticipants(list)
    updateDungeonInfo(list,str(e.description))
    if F.Refresh then F.Refresh() end
    local countYes,countMaybe,countNo=0,0,0
    for _,v in ipairs(list) do
        if v.status==1 or v.status==3 or v.status==6 then countYes=countYes+1 elseif v.status==8 or v.status==5 then countMaybe=countMaybe+1 elseif v.status==2 or v.status==4 then countNo=countNo+1 end
    end
    local locked=F.Public(e.isLocked) and e.isLocked==true
    local typ=str(e.calendarType)
    local currentTime=now();local nstamp=timeStamp(currentTime);local started=nstamp and current.sort<=nstamp
    local allowed=not pending and not writeBlocked and not locked and not started and typ=="GUILD_EVENT"
    nativeBtn:SetEnabled(not pending)
    local eligible,minLevel=levelAllowed(current,str(e.description))
    local yesAction=responseAction(e,list,"yes")
    local maybeAction,maybeAPI,maybeIndex,maybeStatus=responseAction(e,list,"maybe")
    local noAction=responseAction(e,list,"no")
    yesBtn:SetEnabled(allowed and eligible and type(yesAction)=="function")
    maybeBtn:SetText(maybeStatus==5 and T("Ersatz","Standby") or T("Vielleicht","Tentative"))
    maybeBtn:SetEnabled(allowed and eligible and type(maybeAction)=="function")
    noBtn:SetText(T("Absagen","Decline"))
    noBtn:SetEnabled(allowed and type(noAction)=="function")
    summary:SetText(current.date.."  |  "..T("Zusagen","Yes")..": "..countYes.."   "..T("Vielleicht/Ersatz","Maybe/standby")..": "..countMaybe.."   "..T("Absagen","No")..": "..countNo)
    if not pending then
        if writeBlocked then message(T("Anmeldung blockiert. Bitte den WoW-Kalender nutzen.","Response blocked. Please use WoW calendar."))
                elseif started then message(T("Termin hat bereits begonnen. WoW-Kalender nutzen.","Event has already started. Use WoW calendar."))
        elseif not eligible then message(T("Anmeldung in FGL erst ab Level ","FGL sign-up from level ")..minLevel..".")
        elseif inviteCount and #list<inviteCount then message(T("Teilnehmerdaten teilweise geladen.","Participant data partially loaded."))
        else message(T("Kalenderdaten geladen.","Calendar data loaded.")) end
    end
end
local function openItem(item)
    eventPerm={}
    if not guard() then return end
    closeOwned()
    item=liveItem(item)
    if not item then message(T("Termin nicht eindeutig gefunden. Bitte aktualisieren.","Event not uniquely found. Please refresh."));return end
    current=item
    local n=now()
    local m=tablevalue(F.Safe(C.GetMonthInfo,0))
    if n and m and (m.month~=n.month or m.year~=n.year) then call(C.SetAbsMonth,n.month,n.year) end
    item=liveItem(item)
    if not item then message(T("Termin nicht mehr gefunden.","Event no longer found."));return end
    current=item
    local sel= item.id and item.id~=0 and tablevalue(F.Safe(C.GetEventIndexInfo,item.id)) or nil
    if not sel then sel=tablevalue(F.Safe(C.GetGuildEventSelectionInfo,item.index)) end
    if not sel then message(T("Terminposition nicht verfügbar.","Event position unavailable."));return end
    local offset=num(sel.offsetMonths,num(sel.offsetMonth,0))
    local day,idx=num(sel.monthDay,nil),num(sel.eventIndex,nil)
    if not day or not idx then message(T("Terminposition ungültig.","Invalid event position."));return end
    eventPerm.edit=F.Value(F.Safe(C.ContextMenuEventCanEdit,offset,day,idx),"boolean",nil)
    eventPerm.remove=F.Value(F.Safe(C.ContextMenuEventCanRemove,offset,day,idx),"boolean",nil)
    eventPerm.position=true
    owned=item;detailOpenedAt=GetTime()
    if not call(C.OpenEvent,offset,day,idx) then owned=nil;message(T("Termin konnte nicht geöffnet werden.","Could not open event."));return end
    message(T("Teilnehmer werden geladen...","Loading participants..."))
    local requested=item
    for _,delay in ipairs({.3,1,3,6}) do
        C_Timer.After(delay,function()
            if not panel:IsShown() or not detail:IsShown() or current~=requested then return end
            if match(info(),requested) then render() elseif delay==6 then message(T("Keine Detaildaten. Termin erneut öffnen.","No event details. Reopen event.")) end
        end)
    end
end
local function answer(which)
    if not guard() or pending or writeBlocked or not owned or not same(current,owned) then return end
    local e=info()
    if not match(e,current) or str(e.calendarType)~="GUILD_EVENT" or (F.Public(e.isLocked) and e.isLocked==true) then return end
    if which~="no" then
        local eligible,min=levelAllowed(current,str(e.description))
        if not eligible then message(T("Anmeldung in FGL erst ab Level ","FGL sign-up from level ")..min..".");return end
    end
    local nstamp=timeStamp(now())
    if nstamp and current.sort<=nstamp then return end
    local list=readInvites(e)
    local fn,apiName,inviteIndex,targetStatus=responseAction(e,list,which)
    if not fn then message(T("Aktion wird vom Client nicht unterstützt.","Action not supported by client."));return end
    writeTrace={};writing=true;trace("BEGIN response")
    pending={kind="answer"};render();message(T("Antwort wird an den Kalender gesendet...","Sending response to calendar..."))
    local token=pending
    local ok
    if inviteIndex then ok=writeCall(apiName,fn,inviteIndex,targetStatus) else ok=writeCall(apiName,fn) end
    if not ok then pending=nil;writing=false;render();message(T("Anmeldung nicht bestätigt. /fgl write","Response not confirmed. /fgl write"));return end
    C_Timer.After(2,function()
        if pending~=token then return end
        pending=nil;writing=false
        if panel and not panel:IsShown() then
            closeOwned();current=nil;editing=false;dungeonContext=nil;F.MarkCalendarStale()
            if F.RefreshCalendarAfterNative then F.RefreshCalendarAfterNative() end
        else
            render();message(T("Aktuellen Status in der Teilnehmerliste prüfen.","Check current status in participant list."))
        end
    end)
end
local function setForm(dungeon)
    editing=false;dungeonContext=dungeon
    detail:Hide();form:Show()
    formKind=dungeon and 1 or 4
    local n=now()
    local dateText=n and string.format("%02d.%02d.%04d",n.monthDay,n.month,n.year) or ""
    local timeText="20:00"
    local titleText=dungeon and dungeon[2] or ""
    local description=""
    if dungeon then local a,b=F.Range(dungeon);description=F.DungeonMarker(dungeon).." "..T("Empfohlenes Level: ","Suggested level: ")..a.."-"..b end
    -- Byte length is limited by the WoW calendar. Avoid cutting UTF-8 characters.
    while #titleText>31 do local cut=titleText:gsub("[%z\1-\127\194-\244][\128-\191]*$",""); if cut==titleText then titleText=titleText:sub(1,31);break end;titleText=cut end
    titleBox:SetText(titleText);dateBox:SetText(dateText);timeBox:SetText(timeText);descBox:SetText(description)
    kindBtn:SetText(eventTypes[formKind] or eventTypes[4])
    if dungeon then local total,on=0,0;for _,member in ipairs(F.GetMembers()) do if F.Matches(member,dungeon,false) then total=total+1;if member.online then on=on+1 end end end;formHint:SetText(dungeon[2].." | "..total.." "..T("passende Gildenmitglieder, davon online: ","matching guild members, online: ")..on) else formHint:SetText(T("Aktivität anklicken, um den Typ zu wechseln.","Click activity to cycle event type.")) end
    header:SetText(T("Dungeon-Termin planen","Plan dungeon event"))
    saveBtn:SetText(T("WoW-Kalender öffnen","Open WoW calendar"));saveBtn:SetEnabled(not F.demo)
    message(F.demo and T("Demo: keine Kalenderänderungen.","Demo: no calendar changes.") or T("Diese Angaben sind eine Planungsvorlage. Termin manuell im WoW-Kalender anlegen.","These fields are a planning draft. Create the event manually in the WoW calendar."))
end
function F.CalendarEventDebug()
    if F.demo then print("FGL event: DEMO");return end
    local e=info()
    local nstamp=timeStamp(now())
    local sameEvent=match(e,current)
    local started=current and nstamp and current.sort<=nstamp
    local can=sameEvent and F.Value(F.Safe(C.EventCanEdit),"boolean",nil)
    local typ=e and str(e.calendarType,"?") or "-"
    print("FGL event: selected="..tostring(current~=nil)..", native="..tostring(nativeOpen()==true)..", opened="..tostring(sameEvent)..", started="..tostring(started))
    local cached=current and countCache[eventKey(current)]
    local visibleRows=0;for _,r in ipairs(rows or {}) do if r:IsShown() then visibleRows=visibleRows+1 end end
    print("FGL native frames: calendar="..tostring(CalendarFrame and F.Safe(CalendarFrame.IsVisible,CalendarFrame))..", create="..tostring(CalendarCreateEventFrame and F.Safe(CalendarCreateEventFrame.IsVisible,CalendarCreateEventFrame))..", view="..tostring(CalendarViewEventFrame and F.Safe(CalendarViewEventFrame.IsVisible,CalendarViewEventFrame)))
    print("FGL participants: cache="..tostring(cached and #(cached.participants or {}) or 0)..", displayed="..#lastParticipants..", rows="..visibleRows..", live="..tostring(C and (num(F.Safe(C.GetNumInvites),nil) or num(F.Safe(C.EventGetNumInvites),nil)) or "-"))
    if sameEvent then
        local list=readInvites(e)
        local status,own=ownResponse(e,list)
        local _,yesAPI=responseAction(e,list,"yes")
        local _,maybeAPI=responseAction(e,list,"maybe")
        local _,noAPI=responseAction(e,list,"no")
        print("FGL response: status="..tostring(status)..", inviteType="..tostring(num(e.inviteType,-1))..", own="..tostring(own~=nil)..", mod="..tostring(own and own.mod or "-")..", yes="..tostring(yesAPI)..", maybe="..tostring(maybeAPI)..", no="..tostring(noAPI))
    end
    print("FGL rights: edit="..tostring(can)..", contextEdit="..tostring(eventPerm.edit)..", contextRemove="..tostring(eventPerm.remove)..", position="..tostring(eventPerm.position)..", type="..typ..", blocked="..tostring(writeBlocked))
end
local function nativeManage()
    if F.demo or pending then return end
    F.CancelCalendarCounts()
    local selectedDate=current and current.date or ""
    local draft
    if form:IsShown() and dungeonContext then draft={titleBox:GetText(),dateBox:GetText(),timeBox:GetText(),descBox:GetText()} end
    local parent=panel:GetParent()
    panel:Hide()
    if parent then parent:Hide() end
    if not nativeOpen() then
        if type(ToggleCalendar)=="function" then F.Safe(ToggleCalendar)
        elseif GameTimeFrame then F.Safe(GameTimeFrame.Click,GameTimeFrame) end
    end
    if draft then
        print("FGL: "..T("Planungsvorlage (manuell im Kalender anlegen): ","Planning draft (create manually in calendar): ")..draft[1].." | "..draft[2].." "..draft[3])
        if draft[4]~="" then print("FGL: "..draft[4]) end
    end
    if selectedDate~="" then
        print("FGL: "..T("Termin im WoW-Kalender auswählen: ","Select the event in WoW calendar: ")..selectedDate)
        print("FGL: "..T("Dort kannst du mit entsprechender Berechtigung Datum, Uhrzeit ändern oder den Termin löschen.","There you can edit date/time or delete the event if authorized."))
    end
end
local function showDungeonPicker()
    if not current or pending or not F.guild then return end
    if not picker then
        picker=CreateFrame("Frame",nil,panel,"BackdropTemplate");picker:SetSize(510,410);picker:SetPoint("CENTER");picker:SetFrameLevel(panel:GetFrameLevel()+20);picker:EnableMouse(true)
        picker:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=20})
        local fill=picker:CreateTexture(nil,"BACKGROUND");fill:SetPoint("TOPLEFT",5,-5);fill:SetPoint("BOTTOMRIGHT",-5,5);fill:SetColorTexture(.085,.061,.045,1)
        makeLabel(picker,T("Dungeon zuordnen","Assign dungeon"),20,-12,440,28,true)
        button(picker,"X",465,-12,28,25,function() picker:Hide() end)
        local sc=CreateFrame("ScrollFrame",nil,picker,"UIPanelScrollFrameTemplate");sc:SetPoint("TOPLEFT",20,-46);sc:SetSize(455,205)
        local content=CreateFrame("Frame",nil,sc);content:SetSize(455,#F.dungeons*25);sc:SetScrollChild(content)
        local chosen
        local selectedText=makeLabel(picker,"",20,-258,470,21)
        local marker=edit(picker,20,-282,470,80)
        marker:SetScript("OnMouseUp",function(self) self:HighlightText() end)
        local hint=makeLabel(picker,T("Lokal zuordnen oder Marker in die WoW-Beschreibung kopieren. Der gemeinsame Marker hat Vorrang.","Assign locally or copy marker into the WoW description. The shared marker takes priority."),20,-311,470,45);hint:SetWordWrap(true)
        local function pick(d)
            chosen=d
            selectedText:SetText(d and d[2] or T("Kein Dungeon gewählt","No dungeon selected"))
            marker:SetText(F.DungeonMarker(d));marker:ClearFocus()
        end
        for i,d in ipairs(F.dungeons) do
            local dungeon=d
            button(content,d[2],0,-(i-1)*25,450,24,function() pick(dungeon) end)
        end
        local function apply(id)
            if current and not pending then assignDungeon(current,id);picker:Hide();render();if F.Refresh then F.Refresh() end end
        end
        button(picker,T("Automatisch","Automatic"),20,-367,115,26,function() apply(nil) end)
        button(picker,T("Kein Dungeon","No dungeon"),145,-367,130,26,function() apply("none") end)
        button(picker,T("Lokal übernehmen","Apply locally"),290,-367,200,26,function() if chosen then apply(chosen[1]) end end)
        picker:SetScript("OnShow",function() local d=F.EventDungeon(current);pick(d);sc:SetVerticalScroll(0) end)
        picker:Hide()
    end
    picker:Show()
end
local function build(parent)
    if panel then return end
    panel=CreateFrame("Frame",nil,parent,"BackdropTemplate");panel:SetSize(670,565);panel:SetPoint("CENTER");panel:SetFrameLevel(parent:GetFrameLevel()+30);panel:EnableMouse(true)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=6,right=6,top=6,bottom=6}});panel:SetBackdropColor(.20,.15,.10,1)
    local opaque=panel:CreateTexture(nil,"BACKGROUND",nil,-8);opaque:SetPoint("TOPLEFT",6,-6);opaque:SetPoint("BOTTOMRIGHT",-6,6);opaque:SetColorTexture(.085,.061,.045,1)
    header=makeLabel(panel,"",20,-15,595,27,true)
    button(panel,"X",625,-12,28,26,function() if not pending then panel:Hide() else message(T("Bitte auf die Kalenderantwort warten.","Please wait for calendar response.")) end end)
    notice=makeLabel(panel,"",20,-501,630,50);notice:SetWordWrap(true);notice:SetTextColor(.85,.75,.49)
    detail=CreateFrame("Frame",nil,panel);detail:SetAllPoints()
    form=CreateFrame("Frame",nil,panel);form:SetAllPoints()
    summary=makeLabel(detail,"",20,-47,630,25)
    dungeonInfo=makeLabel(detail,"",20,-77,442,22)
    dungeonBtn=button(detail,T("Dungeon zuordnen","Assign dungeon"),472,-75,178,24,showDungeonPicker)
    roleInfo=makeLabel(detail,"",20,-105,630,22)
    local descriptionLabel=makeLabel(detail,T("Beschreibung","Description"),20,-132,630,20)
    descriptionLabel:SetTextColor(.85,.75,.49)
    local descriptionBg=detail:CreateTexture(nil,"BACKGROUND")
    descriptionBg:SetPoint("TOPLEFT",20,-155);descriptionBg:SetSize(630,74);descriptionBg:SetColorTexture(.16,.12,.085,.85)
    descriptionScroll=CreateFrame("ScrollFrame",nil,detail,"UIPanelScrollFrameTemplate")
    descriptionScroll:SetPoint("TOPLEFT",27,-160);descriptionScroll:SetSize(605,62)
    descriptionBody=CreateFrame("Frame",nil,descriptionScroll);descriptionBody:SetSize(605,62);descriptionScroll:SetScrollChild(descriptionBody)
    descriptionText=descriptionBody:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    descriptionText:SetPoint("TOPLEFT",0,0);descriptionText:SetWidth(600);descriptionText:SetJustifyH("LEFT");descriptionText:SetJustifyV("TOP");descriptionText:SetWordWrap(true)
    makeLabel(detail,T("Charakter","Character"),25,-232,245,22)
    makeLabel(detail,T("Haupt / Zweitrolle","Main / Off role"),270,-232,205,22)
    makeLabel(detail,"Status",475,-232,150,22)
    scroll=CreateFrame("ScrollFrame",nil,detail,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",20,-256);scroll:SetSize(610,182)
    body=CreateFrame("Frame",nil,scroll);body:SetSize(610,1);scroll:SetScrollChild(body);rows={}
    yesBtn=button(detail,T("Zusagen","Accept"),20,-452,110,27,function() answer("yes") end)
    maybeBtn=button(detail,T("Vielleicht","Tentative"),137,-452,110,27,function() answer("maybe") end)
    noBtn=button(detail,T("Absagen","Decline"),254,-452,110,27,function() answer("no") end)
    nativeBtn=button(detail,T("WoW: Ändern/Löschen","WoW: Edit/Delete"),440,-452,210,27,nativeManage)
    makeLabel(form,T("Titel","Title"),22,-57,130,25);titleBox=edit(form,155,-57,476,31)
    makeLabel(form,T("Datum (TT.MM.JJJJ)","Date (DD.MM.YYYY)"),22,-102,130,25);dateBox=edit(form,155,-102,160,10)
    makeLabel(form,T("Serverzeit","Server time"),340,-102,120,25);timeBox=edit(form,465,-102,100,5)
    makeLabel(form,T("Aktivität","Activity"),22,-146,130,25)
    kindBtn=button(form,"",155,-146,180,25,function(s) formKind=(formKind+1)%5;s:SetText(eventTypes[formKind]) end)
    makeLabel(form,T("Beschreibung","Description"),22,-190,130,25);descBox=edit(form,155,-190,476,255)
    formHint=makeLabel(form,T("Typ anklicken, um zwischen Raid, Dungeon, PvP, Treffen und Sonstiges zu wechseln.","Click activity to cycle between raid, dungeon, PvP, meeting and other."),22,-236,605,55);formHint:SetWordWrap(true)
    saveBtn=button(form,T("WoW-Kalender öffnen","Open WoW calendar"),410,-452,230,30,nativeManage)
    button(form,T("Abbrechen","Cancel"),20,-452,130,30,function() if not pending then panel:Hide() end end)
    panel:SetScript("OnHide",function() if picker then picker:Hide() end;if not pending then closeOwned();current=nil;editing=false;dungeonContext=nil;if F.OnCalendarPanelClosed then F.OnCalendarPanelClosed() end end end)
    panel:Hide()
end
function F.ShowCalendarEvent(parent,item)
    F.RequestRoles()
    F.CancelCalendarCounts();build(parent);if pending then return end
    eventPerm={};current=item;editing=false;form:Hide();detail:Show();panel:Show()
    local cached=countCache[eventKey(item)]
    if cached and cached.stale then cached=nil end
    setDescription(cached and cached.description or nil,true)
    local list=cached and cached.participants or {}
    scroll:SetVerticalScroll(0);setParticipants(list);actions(false)
    summary:SetText(item.date..(cached and ("  |  "..T("Letzte Abfrage: Zusagen ","Last read: accepted ")..cached.count) or ""))
    header:SetText(item.title);updateDungeonInfo(#list>0 and list or nil)
    if F.demo then render() else openItem(item) end
end
function F.NewCalendarEvent(parent,dungeon)
    F.CancelCalendarCounts();build(parent);if pending then return end
    if not F.demo and not guard() then print("FGL: "..T("Bitte den normalen Kalender schließen und den Kampf beenden.","Close the native calendar and leave combat first."));return end
    closeOwned();current=nil;dungeonContext=nil
    if not dungeon and not F.demo then nativeManage();return end
    panel:Show();setForm(dungeon)
end
function F.CloseCalendarPanel(force)
    if pending and not force then return false end
    if panel then panel:Hide() end
    return true
end
-- Native calendar edits can change the participants without changing event title/date.
-- Invalidate the snapshots and wait until the native calendar is closed before reading again.
local function nativeChanged()
    F.MarkCalendarStale()
    if F.Refresh then F.Refresh() end
    if nativeRefreshPending then return end
    nativeRefreshPending=true
    local function afterClose()
        if nativeOpen() then C_Timer.After(.7,afterClose);return end
        nativeRefreshPending=false
        if F.RefreshCalendarAfterNative then F.RefreshCalendarAfterNative() end
    end
    C_Timer.After(.7,afterClose)
end
local e=CreateFrame("Frame")
for _,event in ipairs({"CALENDAR_OPEN_EVENT","CALENDAR_UPDATE_INVITE_LIST","CALENDAR_UPDATE_EVENT","CALENDAR_UPDATE_EVENT_LIST","CALENDAR_UPDATE_GUILD_EVENTS","CALENDAR_UPDATE_ERROR","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do pcall(e.RegisterEvent,e,event) end
e:SetScript("OnEvent",function(_,event,err,func)
    if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
        if batch then F.CancelCalendarCounts() end
        if writing or pending then
            writeBlocked=true;writing=false;pending=nil
            trace(event.." addon="..str(err,"?").." function="..str(func,"?").." last="..lastAPI)
            if yesBtn then yesBtn:SetEnabled(false);maybeBtn:SetEnabled(false);noBtn:SetEnabled(false) end
            message(T("WoW hat die Anmeldung blockiert. /fgl write; WoW-Kalender nutzen.","WoW blocked the response. /fgl write; use WoW calendar."))
        end
        return
    end
    if F.demo then return end
    if nativeOpen() and (event=="CALENDAR_UPDATE_INVITE_LIST" or event=="CALENDAR_UPDATE_EVENT" or event=="CALENDAR_UPDATE_EVENT_LIST" or event=="CALENDAR_UPDATE_GUILD_EVENTS") then
        nativeChanged();return
    end
    if not panel then return end
    if event=="CALENDAR_UPDATE_ERROR" and pending then trace("CALENDAR_UPDATE_ERROR "..str(err,"unknown"));pending=nil;writing=false;render();message(T("Kalenderfehler: ","Calendar error: ")..str(err,"unknown"));return end
    if panel:IsShown() and detail:IsShown() then
        if pending and pending.kind=="answer" and (event=="CALENDAR_UPDATE_INVITE_LIST" or event=="CALENDAR_UPDATE_EVENT") then pending=nil;writing=false end
        C_Timer.After(.2,render)
    end
end)








