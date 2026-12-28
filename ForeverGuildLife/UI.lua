local _, F=...
local T=F.T
local W,H=850,608
local icon="Interface\\Icons\\INV_Shirt_GuildTabard_01"
local win,scroll,content,rows={},nil,nil,{}
win=nil
local mode="members"
local selected,selectedProf,selectedRecipe
local recipeMode=false
local recipeProfession
local newEventBtn,dungeonEventBtn,recipeBtn,scanBtn,countsBtn,allRecipesBtn
local query=""
local onlyOnline=false
local includeHigher=false
local myLevel=false
local fields,tabs,heads,stats={}, {}, {}, {}
local search,online,higher,mine,back,action,heading,status,summary,lowBox,highBox,rangeSave
local sortKey,desc="name",false
local dashboardCards={}
local dashboardSignature,dashboardToken=nil,0
local cached={}
local function label(p,x,y,w,h,template,align)
    local s=p:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall")
    s:SetPoint("TOPLEFT",x,y); s:SetSize(w,h); s:SetJustifyH(align or "LEFT");s:SetWordWrap(false)
    return s
end
local function bg(p,r,g,b,a)
    local t=p:CreateTexture(nil,"BACKGROUND"); t:SetAllPoints();t:SetColorTexture(r,g,b,a or 1)
end
local function btn(p,text,x,y,w,h,fn)
    local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,h);b:SetText(text);b:SetScript("OnClick",fn);return b
end
local function edit(p,x,y,w)
    local e=CreateFrame("EditBox",nil,p,"InputBoxTemplate");e:SetPoint("TOPLEFT",x,y);e:SetSize(w,23);e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(s) s:ClearFocus() end);e:SetScript("OnEnterPressed",function(s) s:ClearFocus() end)
    return e
end
local function openCalendar()
    if F.demo then return end
    F.CancelCalendarCounts()
    if type(ToggleCalendar)=="function" then F.Safe(ToggleCalendar)
    elseif GameTimeFrame then F.Safe(GameTimeFrame.Click,GameTimeFrame)
    else print("Forever Guild Life: "..T("Bitte den WoW-Kalender öffnen.","Please open the WoW calendar.")) end
end
local function memberClick(m,right)
    if F.demo or not m.online then return end
    if right then
        if InCombatLockdown and InCombatLockdown() then return end
        F.Safe(C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit,m.name)
    else F.Safe(ChatFrame_SendTell,m.name) end
end
local function makeRow(i)
    local b=CreateFrame("Button",nil,content);b:SetPoint("TOPLEFT",0,-(i-1)*25);b:SetSize(798,25)
    if i%2==0 then bg(b,.16,.12,.085,.90) else bg(b,.105,.081,.060,.86) end
    local hi=b:CreateTexture(nil,"HIGHLIGHT");hi:SetAllPoints();hi:SetColorTexture(.85,.65,.25,.2)
    b.cells={}
    for j=1,6 do b.cells[j]=label(b,0,0,1,25) end
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(self,button)
        local entry=self.entry
        if not entry then return end
        if mode=="workshop" then F.ShowWorkshopOrder(win,entry)
        elseif mode=="calendar" then F.ShowCalendarEvent(win,entry)
        elseif mode=="dungeons" and not selected then
            selected=entry; local a,z=F.Range(selected);lowBox:SetText(tostring(a));highBox:SetText(tostring(z));search:SetText("");search:ClearFocus();F.Refresh(true)
        elseif mode=="professions" and recipeMode and not selectedRecipe then
            if button=="RightButton" then F.ShowRecipeDetails(win,entry);return end
            selectedRecipe=entry;sortKey="name";desc=false;search:SetText("");search:ClearFocus();F.Refresh(true)
        elseif mode=="professions" and not recipeMode and not selectedProf then selectedProf=entry;sortKey="name";desc=false;search:SetText("");search:ClearFocus();F.Refresh(true)
        elseif mode=="members" or (mode=="dungeons" and selected) or (mode=="professions" and (selectedProf or selectedRecipe)) then memberClick(entry,button=="RightButton") end
    end)
    b:SetScript("OnEnter",function(self)
        local e=self.entry
        if not e then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if mode=="members" or (mode=="dungeons" and selected) or (mode=="professions" and (selectedProf or selectedRecipe)) then
            GameTooltip:SetText(e.name);GameTooltip:AddLine(e.rank.." | "..e.zone,1,1,1);local role=F.RoleText(e.name);if role~="-" then GameTooltip:AddLine(T("Haupt / Zweitrolle: ","Main / Off role: ")..role,.85,.75,.49) end
            if e.online and not F.demo then GameTooltip:AddLine(T("Links: Flüstern | Rechts: Einladen","Left: Whisper | Right: Invite"),.85,.75,.49) end
        elseif mode=="workshop" then GameTooltip:SetText(e.name);GameTooltip:AddLine(e.statusText.." | "..e.requester,1,1,1);if e.notes and e.notes~="" then GameTooltip:AddLine(e.notes,.85,.75,.49,true) end
        elseif mode=="dungeons" then GameTooltip:SetText(e[2]);GameTooltip:AddLine(T("Klicken: passende Mitglieder anzeigen","Click: show matching members"),.85,.75,.49)
        elseif mode=="professions" then GameTooltip:SetText(e.name);if e.recipeName and e.recipeName~=e.name then GameTooltip:AddLine(e.recipeName,1,1,1) end;GameTooltip:AddLine(recipeMode and T("Links: Handwerker | Rechts: Rezeptdetails","Left: crafters | Right: recipe details") or T("Klicken: Handwerker anzeigen","Click: show crafters"),.85,.75,.49)
        else GameTooltip:SetText(e.title or e.name or "") end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    rows[i]=b;return b
end
local colsMember={{"name",T("Name","Name"),190},{"level","Level",50},{"class",T("Klasse","Class"),105},{"role",T("Haupt / Zweitrolle","Main / Off role"),155},{"zone",T("Gebiet","Zone"),190},{"online","Status",108}}
local colsDun={{"name","Dungeon",350},{"range",T("Levelbereich","Level range"),130},{"on",T("Online","Online"),100},{"total",T("Passend","Matching"),160}}
local colsCal={{"title",T("Termin","Event"),425},{"date",T("Serverzeit","Server time"),245},{"yes",T("Zusagen","Accepted"),128}}
local colsProf={{"name",T("Beruf","Profession"),420},{"on","Online",170},{"total",T("Handwerker","Crafters"),208}}
local colsRecipe={{"name",T("Rezept / Gegenstand","Recipe / Item"),350},{"profession",T("Beruf","Profession"),190},{"on","Online",108},{"total",T("Handwerker","Crafters"),150}}
local colsWorkshop={{"name",T("Auftrag","Order"),245},{"qty",T("Herst.","Crafts"),65},{"requester",T("Auftraggeber","Requester"),165},{"assignee",T("Handwerker","Crafter"),165},{"statusText","Status",158}}
local colsCrafter={{"name",T("Name","Name"),260},{"level","Level",70},{"class",T("Klasse","Class"),160},{"skill","Skill",180},{"online","Status",128}}
local function resetDashboard()
    dashboardSignature=nil;dashboardToken=dashboardToken+1
end
function F.OnCalendarPanelClosed()
    if mode=="members" then resetDashboard() end
    if F.Refresh then F.Refresh() end
end
function F.RefreshCalendarAfterNative()
    resetDashboard()
    if not win or not win:IsShown() then return end
    if mode=="members" or mode=="calendar" then F.RequestCalendar(true) end
    F.Refresh(true)
    if mode=="calendar" then C_Timer.After(.8,function() if F.CalendarListVisible(false) then F.StartCalendarCounts() end end) end
end
local function refreshDashboard(count,total)
    stats[1]:SetText(count.." / "..total)
    local events=F.UpcomingEvents()
    for i,card in ipairs(dashboardCards) do
        local e=events[i];card.event=e
        if e then
            card.title:SetText(e.title);card.date:SetText(e.date)
            local yes,cap=F.CalendarYesCount(e),F.CalendarCapacity(e)
            local text,color
            if yes==nil then text=T("Zusagen laden","Load responses");color={1,.82,.16}
            elseif cap and yes>=cap then text=T("Voll","Full").." ("..yes.."/"..cap..")";color={.45,.85,.44}
            elseif cap then text=(cap-yes).." "..T("frei","open").." ("..yes.."/"..cap..")";color={1,.82,.16}
            else text=yes.." "..T("Zusagen","Accepted");color={1,.82,.16} end
            card.button:SetEnabled(true);card.button:SetText(text);card.button:GetFontString():SetTextColor(unpack(color))
        else
            card.title:SetText(T("Kein weiterer Termin","No upcoming event"));card.date:SetText("")
            card.button:SetText("-");card.button:SetEnabled(false)
        end
    end
    if mode=="members" and not F.demo and #events>0 then
        local parts={}
        for _,e in ipairs(events) do parts[#parts+1]=tostring(e.id or "")..":"..tostring(e.sort or e.date)..":"..e.title end
        local signature=table.concat(parts,"|")
        if signature~=dashboardSignature then
            dashboardSignature=signature;dashboardToken=dashboardToken+1
            local token=dashboardToken
            C_Timer.After(.5,function()
                if token~=dashboardToken or not win or not win:IsShown() or mode~="members" or F.demo then return end
                if not F.StartCalendarCounts(true) then dashboardSignature=nil end
            end)
        end
    end
end
local function setMode(m)
    if F.CloseCalendarPanel and not F.CloseCalendarPanel() then return end
    if F.CancelCalendarCounts then F.CancelCalendarCounts() end
    resetDashboard()
    mode=m;selected=nil;selectedProf=nil;selectedRecipe=nil;recipeProfession=nil;recipeMode=false;query="";sortKey="name";desc=false
    search:SetText("");search:ClearFocus()
    if m=="calendar" or m=="members" then F.RequestCalendar() end
    if m=="calendar" or m=="members" or m=="dungeons" or m=="professions" or m=="workshop" then F.SyncGuild() end
    F.Refresh(true)
    if m=="calendar" and F.StartCalendarCounts then F.StartCalendarCounts() end
end
function F.OpenWorkshop() if win and win:IsShown() then setMode("workshop") end end
function F.CalendarListVisible(overview) return win and win:IsShown() and mode==(overview and "members" or "calendar") end
-- Reflow only visible footer controls; hidden back/range actions leave no gaps.
local function layoutFooter()
    local x=18
    for _,control in ipairs({back,lowBox,highBox,rangeSave,dungeonEventBtn,recipeBtn,scanBtn,allRecipesBtn,countsBtn}) do
        if control:IsShown() then
            control:ClearAllPoints();control:SetPoint("TOPLEFT",win,"TOPLEFT",x,-524)
            x=x+control:GetWidth()+8
        end
    end
end
function F.Refresh(reset)
    if not win or not win:IsShown() then return end
    if reset then scroll:SetVerticalScroll(0) end
    local all=F.GetMembers();local count=0
    for _,m in ipairs(all) do if m.online then count=count+1 end end
    refreshDashboard(count,#all)
    heading:SetText(F.guild or T("Keine Gilde","No guild"))
    for k,b in pairs(tabs) do b:SetEnabled(k~=mode) end
    local profDetail=mode=="professions" and (selectedProf~=nil or selectedRecipe~=nil)
    local memberView=mode=="members" or mode=="dungeons" and selected~=nil or profDetail
    if profDetail then
        local old=selectedRecipe or selectedProf;local found
        for _,p in ipairs(selectedRecipe and F.RecipeDirectory() or F.ProfessionDirectory()) do if p.id==old.id then found=p;break end end
        if selectedRecipe then selectedRecipe=found or {id=old.id,name=old.name,characters={}} else selectedProf=found or {id=old.id,name=old.name,characters={}} end
    end
    online:SetShown(memberView);higher:SetShown(mode=="dungeons");mine:SetShown(mode=="dungeons" and not selected)
    back:SetShown(mode=="dungeons" and selected~=nil or profDetail or mode=="professions" and recipeMode and recipeProfession~=nil)
    recipeBtn:SetShown(mode=="professions");scanBtn:SetShown(mode=="professions");countsBtn:SetShown(mode=="calendar")
    allRecipesBtn:SetShown(mode=="professions" and recipeMode and recipeProfession~=nil)
    recipeBtn:SetText(recipeMode and T("Berufe","Professions") or T("Rezepte","Recipes"));scanBtn:SetEnabled(not F.demo);countsBtn:SetEnabled(not F.demo)
    lowBox:SetShown(mode=="dungeons" and selected~=nil);highBox:SetShown(mode=="dungeons" and selected~=nil);rangeSave:SetShown(mode=="dungeons" and selected~=nil)
    action:SetShown(mode=="calendar")
    newEventBtn:SetShown(mode=="calendar");dungeonEventBtn:SetShown(mode=="dungeons" and selected~=nil)
    layoutFooter()
    newEventBtn:SetEnabled(F.demo or F.guild~=nil);dungeonEventBtn:SetEnabled(F.demo or F.guild~=nil)
    action:SetEnabled(not F.demo)
    local list={};local cols;local msg
    local q=query:lower()
    local function hit(v) return q=="" or tostring(v):lower():find(q,1,true)~=nil end
    if memberView then
        cols=profDetail and colsCrafter or colsMember
        if selectedRecipe then cols={{"name",T("Name","Name"),260},{"level","Level",70},{"class",T("Klasse","Class"),160},{"skill",T("Rezept","Recipe"),180},{"online","Status",128}} end
        for _,m in ipairs(profDetail and F.ProfessionMembers() or all) do
            local skill=profDetail and (selectedRecipe or selectedProf).characters[m.name:lower()]
            if (not onlyOnline or m.online) and (not selected or F.Matches(m,selected,includeHigher)) and (not profDetail or skill) and (hit(m.name) or hit(m.class) or hit(m.zone)) then
                if profDetail then local copy={};for k,v in pairs(m) do copy[k]=v end;copy.skill=skill;list[#list+1]=copy else local copy={};for k,v in pairs(m) do copy[k]=v end;copy.role=F.RoleText(m.name);list[#list+1]=copy end
            end
        end
        table.sort(list,function(a,b)
            local x,y=a[sortKey],b[sortKey]
            if type(x)=="boolean" then x=x and 1 or 0;y=y and 1 or 0 end
            if x==nil or y==nil or x==y then return a.name<b.name end
            if desc then return x>y else return x<y end
        end)
        summary:SetText(profDetail and (selectedRecipe or selectedProf).name.."  |  "..#list.." "..T("Handwerker","crafters") or selected and selected[2].."  |  "..#list.." "..T("passende Charaktere","matching characters") or #list.." "..T("Mitglieder","members"))
        msg=F.demo and T("Fiktive Daten – keine Einladungen oder Nachrichten.","Fictional data – no invites or messages.") or (F.guild and T("Linksklick: Flüstern | Rechtsklick: Einladen","Left: Whisper | Right: Invite") or T("Keine Gilde oder Gildendaten noch nicht geladen.","No guild or roster not loaded yet."))
    elseif mode=="dungeons" then
        cols=colsDun
        local level=F.demo and 45 or F.Value(UnitLevel("player"),"number",0)
        for _,d in ipairs(F.dungeons) do
            local a,z=F.Range(d)
            if hit(d[2]) and (not myLevel or level>=a and (includeHigher or level<=z)) then
                local n,on=0,0
                for _,m in ipairs(all) do if F.Matches(m,d,includeHigher) then n=n+1;if m.online then on=on+1 end end end
                list[#list+1]={d[1],d[2],d[3],d[4],name=d[2],range=a.."–"..z,on=on,total=n,low=a}
            end
        end
        if sortKey=="on" or sortKey=="total" or sortKey=="range" then
            table.sort(list,function(a,b) local k=sortKey=="range" and "low" or sortKey;if a[k]==b[k] then return a.name<b.name end;if desc then return a[k]>b[k] else return a[k]<b[k] end end)
        end
        summary:SetText(#list.." "..T("Dungeons","dungeons"))
        msg=T("Empfohlene Levelbereiche, keine garantierte Zutrittsberechtigung.","Suggested levels, not guaranteed entry eligibility.")
    elseif mode=="calendar" then
        cols=colsCal;local events,err=F.Calendar()
        for _,e in ipairs(events) do if hit(e.title) then local n=F.CalendarYesCount(e);e.yes=n==nil and "-" or tostring(n);list[#list+1]=e end end
        summary:SetText(#list.." "..T("Gildentermine","guild events")); msg=err or T("Termin anklicken für Teilnehmer; Neuer Termin öffnet den WoW-Kalender.","Click an event for participants; New event opens the WoW calendar.")
    elseif mode=="workshop" then
        cols=colsWorkshop
        local open,taken=0,0
        for _,o in ipairs(F.WorkshopOrders()) do
            if o.state=="OPEN" then open=open+1 elseif o.state=="TAKEN" then taken=taken+1 end
            if hit(o.name) or hit(o.requester) or hit(o.assignee) or hit(o.statusText) then list[#list+1]=o end
        end
        summary:SetText(T("Offen: ","Open: ")..open.."  |  "..T("Übernommen: ","Claimed: ")..taken)
        msg=T("Rezepte per Rechtsklick beauftragen. Auftrag anklicken für Material und Bearbeitung.","Right-click recipes to request crafting. Click an order for materials and actions.")
    else
        if recipeMode then
            cols=colsRecipe
            for _,e in ipairs(F.RecipeDirectory()) do
                local matches=not recipeProfession or (e.professionKey and e.professionKey==recipeProfession.id) or e.profession==recipeProfession.name
                if matches and (hit(e.name) or hit(e.recipeName) or hit(e.profession)) then list[#list+1]=e end
            end
            local total=#list
            summary:SetText((recipeProfession and recipeProfession.name.."  |  " or "")..T("Rezepte: ","Recipes: ")..total)
            if total>250 then for i=total,251,-1 do list[i]=nil end;msg=T("Erste 250 Treffer. Suche eingrenzen; alle Rezepte bleiben gespeichert.","First 250 results. Narrow the search; all recipes remain stored.")
            else msg=T("Links: Handwerker | Rechts: Rezeptdetails | Berufsfenster öffnen, um Materialdaten zu erfassen.","Left: crafters | Right: recipe details | Open profession to capture materials.") end
        else
            cols=colsProf;for _,e in ipairs(F.ProfessionDirectory()) do if hit(e.name) then list[#list+1]=e end end
            summary:SetText(T("Gildenberufe - ","Guild professions - ")..#list)
            msg=T("Klick: Handwerker | Gildenabgleich automatisch.","Click: crafters | Automatic guild sync.")
        end
    end
    status:SetText(msg or "")
    local x=0
    for j,c in ipairs(cols) do
        local h=heads[j];h:Show();h:ClearAllPoints();h:SetPoint("TOPLEFT",win,"TOPLEFT",18+x,-236);h:SetSize(c[3],22);h:SetText(c[2]);h.key=c[1];h:SetEnabled(memberView or mode=="dungeons");x=x+c[3]
    end
    for j=#cols+1,#heads do heads[j]:Hide() end
    for i,e in ipairs(list) do
        local r=rows[i] or makeRow(i);r.entry=e;r:Show()
        x=0
        for j,c in ipairs(cols) do
            local s=r.cells[j];s:Show();s:ClearAllPoints();s:SetPoint("TOPLEFT",x+5,0);s:SetSize(c[3]-10,25);s:SetTextColor(1,1,1)
            local v=e[c[1]]
            if c[1]=="online" then
                v=e.online and "Online" or "Offline"; if e.online then s:SetTextColor(.45,.83,.44) else s:SetTextColor(.55,.55,.55) end
            elseif mode=="workshop" and c[1]=="statusText" then
                if e.state=="DONE" then s:SetTextColor(.45,.83,.44) elseif e.state=="TAKEN" then s:SetTextColor(.4,.75,1) elseif e.state=="CANCELLED" then s:SetTextColor(.6,.6,.6) else s:SetTextColor(1,.82,.16) end
            elseif memberView and c[1]=="name" then
                local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.classFile]
                if color then s:SetTextColor(color.r,color.g,color.b) end
            end
            s:SetText(tostring(v or "-"));x=x+c[3]
        end
        for j=#cols+1,6 do r.cells[j]:Hide() end
    end
    for i=#list+1,#rows do rows[i].entry=nil;rows[i]:Hide() end
    content:SetHeight(math.max(1,#list*25))
end
local help
local function showHelp()
    if not help then
        help=CreateFrame("Frame",nil,win,"BackdropTemplate");help:SetSize(590,320);help:SetPoint("CENTER");help:SetFrameLevel(win:GetFrameLevel()+20)
        help:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=20,insets={left=5,right=5,top=5,bottom=5}});help:SetBackdropColor(.20,.15,.10,1);help:EnableMouse(true)
        local fill=help:CreateTexture(nil,"BACKGROUND",nil,-8);fill:SetPoint("TOPLEFT",5,-5);fill:SetPoint("BOTTOMRIGHT",-5,5);fill:SetColorTexture(.085,.061,.045,1)
        local title=label(help,18,-15,550,25,"GameFontNormalLarge");title:SetText("Forever Guild Life "..F.version)
        local body=label(help,18,-85,550,205,"GameFontHighlight");body:SetWordWrap(true);body:SetJustifyV("TOP")
        local function setHelp() body:SetText(T("Mitglieder: Gildenliste filtern und sortieren. Linksklick flüstert, Rechtsklick lädt ein.\n\nDungeons: Instanz wählen, passende Charaktere ansehen; Levelbereiche sind anpassbar.\n\nTermine: Gildentermine und Zusagen; Änderungen im WoW-Kalender.\n\nBerufe: Eigenes Berufsfenster öffnen, Rezepte werden erfasst. Rollen, Berufe und Rezepte werden automatisch ausschließlich im Gilden-Addon-Kanal mit FGL-Nutzern abgeglichen. Fremde Berufsdaten bleiben in der Sitzung. Werkstatt: Rezept per Rechtsklick beauftragen, Aufträge übernehmen und erledigen. Aufträge bleiben gespeichert; Materialdaten werden bei Bedarf abgefragt.","Members: filter and sort roster. Left click whispers, right click invites.\n\nDungeons: choose an instance, view matching characters; level ranges are editable.\n\nEvents: guild events and responses; edit in native calendar.\n\nProfessions: open own trade window to scan recipes. Roles, skills and recipes sync automatically exclusively via the guild addon channel with FGL users. Remote profession data is session-only. Workshop: right-click a recipe to request crafting, claim and complete orders. Orders persist; reagent data is requested on demand.")) end
        btn(help,T("Hilfe","Help"),18,-47,102,24,setHelp)
        btn(help,"Patchnotes",126,-47,102,24,function() body:SetText(T("0.8.2 - Terminantworten und Fenster schließen\n\n0.8.1 - Eigenes Beschreibungsfeld bei Terminen\n\n0.8.0 - Gildenwerkstatt\n\n0.7.4 - Rezeptdetails und Materialtooltips\n\n0.7.3 - Kalenderabruf wiederherstellen\n\n0.7.2 - Kalenderänderungen und Teilnehmer aktualisieren\n\n0.7.1 - Teilnehmeranzeige stabilisiert\n\n0.7.0 - Dungeon-Zuordnung, Level und Gruppenrollen\n\n0.6.1 - Gildentab, Buttons und Terminbeschreibung\n\n0.6.0 - Gildenabgleich und Gildenfenster-Tab\n\n0.5.0 - Terminübersicht und deckende Hilfe\n\n0.4.1 - Automatischer Rezeptscan\n\n0.4.0 - Haupt- und Zweitrolle\n\n0.3.3 - Rezepte nach Beruf filtern\n\n0.3.2 - Charakterzuordnung und Gildentitel\n\n0.3.1 - Classic-Berufserfassung\n\n0.3.0 - Berufe und Termine\n- Rezeptsuche und lokale Twink-Erfassung\n- Zusagen in der Terminübersicht\n- Deckendes Termindetailfenster\n\n0.2.3 - Nativer Kalender für Änderungen\n0.2.2 - Diagnose von Kalenderrechten","0.8.2 - Event responses and close behavior\n\n0.8.1 - Dedicated event description\n\n0.8.0 - Guild workshop\n\n0.7.4 - Recipe details and reagent tooltips\n\n0.7.3 - Restore calendar loading\n\n0.7.2 - Refresh participants after calendar edits\n\n0.7.1 - Stabilize participants view\n\n0.7.0 - Dungeon mapping, level and group roles\n\n0.6.1 - Guild tab, buttons and event description\n\n0.6.0 - Guild sync and guild window tab\n\n0.5.0 - Upcoming events and opaque help\n\n0.4.1 - Automatic recipe scan\n\n0.4.0 - Main and off roles\n\n0.3.3 - Filter recipes by profession\n\n0.3.2 - Character mapping and guild title\n\n0.3.1 - Classic profession scanning\n\n0.3.0 - Professions and events\n- Recipe search and local alt collection\n- Accepted count in event overview\n- Opaque event detail window\n\n0.2.3 - Native calendar for changes\n0.2.2 - Calendar rights diagnostics")) end)
        btn(help,"X",550,-12,28,24,function() help:Hide() end)
        help:SetScript("OnShow",setHelp);help:Hide()
    end
    help:Hide();help:Show()
end
local rolePanel
local function showRoles()
    if not F.CanSetRoles() then print("FGL: "..T("Rollen nur mit eigenem Gildencharakter vergeben.","Roles require your own guild character."));return end
    if not rolePanel then
        rolePanel=CreateFrame("Frame",nil,win,"BackdropTemplate");rolePanel:SetSize(470,270);rolePanel:SetPoint("CENTER");rolePanel:SetFrameLevel(win:GetFrameLevel()+40);rolePanel:EnableMouse(true)
        rolePanel:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=20})
        local fill=rolePanel:CreateTexture(nil,"BACKGROUND");fill:SetPoint("TOPLEFT",5,-5);fill:SetPoint("BOTTOMRIGHT",-5,5);fill:SetColorTexture(.085,.061,.045,1)
        label(rolePanel,20,-14,400,28,"GameFontNormalLarge"):SetText(T("Meine Rollen","My roles"))
        btn(rolePanel,"X",425,-12,28,24,function() rolePanel:Hide() end)
        label(rolePanel,20,-58,150,26):SetText(T("Hauptrolle","Main role"))
        label(rolePanel,20,-98,150,26):SetText(T("Zweitrolle (optional)","Off role (optional)"))
        local options={"-","TANK","HEALER","DAMAGER"}
        local a,b
        local main,off
        local function nextRole(v,skip)
            local pos=1
            for i,k in ipairs(options) do if k==v then pos=i;break end end
            repeat pos=pos%#options+1 until options[pos]~=skip
            return options[pos]
        end
        local function refresh()
            main:SetText(F.RoleLabel(a));off:SetText(F.RoleLabel(b))
            off:SetEnabled(a~="-")
        end
        main=btn(rolePanel,"",185,-58,245,26,function() a=nextRole(a);if a=="-" or b==a then b="-" end;refresh() end)
        off=btn(rolePanel,"",185,-98,245,26,function() b=nextRole(b,a);refresh() end)
        local hint=label(rolePanel,20,-145,430,58);hint:SetWordWrap(true);hint:SetText(T("Rolle anklicken zum Wechseln. Haupt- und Zweitrolle werden automatisch mit FGL-Gildenmitgliedern geteilt.","Click roles to cycle. Main and off roles are automatically shared with FGL guild members."))
        btn(rolePanel,T("Speichern","Save"),310,-232,120,26,function() if F.SetOwnRoles(a,b) then rolePanel:Hide() end end)
        btn(rolePanel,T("Abbrechen","Cancel"),20,-232,120,26,function() rolePanel:Hide() end)
        rolePanel:SetScript("OnShow",function() a,b=F.GetOwnRoles();a=a or "-";b=b or "-";refresh() end)
        rolePanel:Hide()
    end
    rolePanel:Show()
end
local function create()
    local ok,f=pcall(CreateFrame,"Frame","ForeverGuildLifeWindow",UIParent,"PortraitFrameTemplate")
    if not ok then ok,f=pcall(CreateFrame,"Frame","ForeverGuildLifeWindow",UIParent,"BasicFrameTemplateWithInset") end
    if not ok then f=CreateFrame("Frame","ForeverGuildLifeWindow",UIParent,"BackdropTemplate");f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=24,insets={left=6,right=6,top=6,bottom=6}});f:SetBackdropColor(.20,.15,.10,.98) end
    win=f;win:SetSize(W,H);win:SetPoint("CENTER");win:SetFrameStrata("DIALOG");win:SetClampedToScreen(true);win:SetMovable(true);win:EnableMouse(true)
    local title=win.TitleText or (win.TitleContainer and win.TitleContainer.TitleText)
    if title then title:SetText("Forever Guild Life") elseif win.SetTitle then win:SetTitle("Forever Guild Life") else label(win,70,-8,W-140,26,"GameFontNormalLarge","CENTER"):SetText("Forever Guild Life") end
    if win.SetPortraitToAsset then pcall(win.SetPortraitToAsset,win,icon) else
        local portrait=win.PortraitContainer and win.PortraitContainer.portrait
        if portrait then portrait:SetTexture(icon) else local t=win:CreateTexture(nil,"OVERLAY");t:SetPoint("TOPLEFT",8,-7);t:SetSize(46,46);t:SetTexture(icon) end
    end
    local close=win.CloseButton
    if not close then close=CreateFrame("Button",nil,win,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",-4,-4) end
    close:SetScript("OnClick",function() win:Hide() end)
    local drag=CreateFrame("Frame",nil,win);drag:SetPoint("TOPLEFT",68,-2);drag:SetSize(W-115,31);drag:EnableMouse(true);drag:RegisterForDrag("LeftButton");drag:SetScript("OnDragStart",function() win:StartMoving() end);drag:SetScript("OnDragStop",function() win:StopMovingOrSizing() end)
    local body=win:CreateTexture(nil,"ARTWORK",nil,-2);body:SetPoint("TOPLEFT",7,-66);body:SetPoint("BOTTOMRIGHT",-7,7);body:SetColorTexture(.085,.061,.045,.92)
    for i,a in ipairs({{"members",T("Mitglieder","Members")},{"dungeons","Dungeons"},{"calendar",T("Termine","Events")},{"professions",T("Berufe","Professions")},{"workshop",T("Werkstatt","Workshop")}}) do
        local key=a[1];tabs[key]=btn(win,a[2],18+(i-1)*109,-81,103,24,function() setMode(key) end)
    end
    btn(win,T("Aktualisieren","Refresh"),702,-81,130,24,function() F.Request();F.Scan();F.SyncGuild();resetDashboard();F.MarkCalendarStale();if mode=="calendar" or mode=="members" then F.RequestCalendar(true) end;F.Refresh(true);if mode=="calendar" then F.StartCalendarCounts() end end)
    btn(win,T("Meine Rollen","My roles"),575,-81,116,24,showRoles)
    heading=label(win,70,-34,W-140,29,"GameFontNormalLarge","CENTER");heading:SetTextColor(1,.82,.16)
    local box=CreateFrame("Frame",nil,win);box:SetPoint("TOPLEFT",20,-137);box:SetSize(128,54);bg(box,.155,.112,.073,.96)
    label(box,5,-3,118,18,nil,"CENTER"):SetText(T("Online / Mitglieder","Online / members"))
    stats[1]=label(box,5,-20,118,29,"GameFontNormalLarge","CENTER")
    for i=1,2 do
        local card=CreateFrame("Frame",nil,win);card:SetPoint("TOPLEFT",160+(i-1)*341,-137);card:SetSize(329,54);bg(card,.155,.112,.073,.96)
        card.title=label(card,8,-2,313,20,"GameFontHighlight");card.title:SetTextColor(1,.82,.16)
        card.date=label(card,8,-26,155,22)
        card.button=btn(card,"-",167,-25,154,24,function() if card.event then F.ShowCalendarEvent(win,card.event) end end)
        dashboardCards[i]=card
    end
    summary=label(win,20,-197,355,25,"GameFontHighlight")
    search=edit(win,650,-199,145);search:SetMaxLetters(80);search:SetScript("OnTextChanged",function(s) query=s:GetText();F.Refresh(true) end)
    btn(win,"X",798,-199,32,23,function() search:SetText("");search:ClearFocus() end)
    online=btn(win,T("Alle","All"),393,-200,80,22,function(s) onlyOnline=not onlyOnline;s:SetText(onlyOnline and "Online" or T("Alle","All"));F.Refresh(true) end)
    higher=btn(win,T("Höhere: Aus","Higher: Off"),477,-200,85,22,function(s) includeHigher=not includeHigher;s:SetText(includeHigher and T("Höhere: An","Higher: On") or T("Höhere: Aus","Higher: Off"));F.Refresh(true) end)
    mine=btn(win,T("Mein Level","My level"),566,-200,80,22,function(s) myLevel=not myLevel;s:SetText(myLevel and T("Mein: An","Mine: On") or T("Mein Level","My level"));F.Refresh(true) end)
    back=btn(win,T("Zurück","Back"),18,-524,100,24,function()
        if mode=="professions" and recipeMode then
            if selectedRecipe then selectedRecipe=nil
            elseif recipeProfession then selectedProf=recipeProfession;recipeProfession=nil;recipeMode=false end
        else selected=nil;selectedProf=nil;selectedRecipe=nil;recipeProfession=nil end
        sortKey="name";desc=false;search:SetText("");search:ClearFocus();F.Refresh(true)
    end)
    action=btn(win,T("WoW-Kalender","WoW calendar"),510,-200,135,23,openCalendar)
    newEventBtn=btn(win,T("Neuer Termin","New event"),380,-200,125,23,function() F.NewCalendarEvent(win) end)
    dungeonEventBtn=btn(win,T("Termin planen","Plan event"),432,-524,175,24,function() if selected then F.NewCalendarEvent(win,selected) end end)
    recipeBtn=btn(win,T("Rezepte","Recipes"),145,-524,120,24,function()
        if recipeMode then
            selectedProf=recipeProfession;recipeProfession=nil;recipeMode=false
        else
            recipeProfession=selectedProf;selectedProf=nil;recipeMode=true
        end
        selectedRecipe=nil;search:SetText("");search:ClearFocus();sortKey="name";desc=false;F.Refresh(true)
    end)
    allRecipesBtn=btn(win,T("Alle Rezepte","All recipes"),425,-524,145,24,function()
        recipeProfession=nil;selectedRecipe=nil;search:SetText("");search:ClearFocus();sortKey="name";desc=false;F.Refresh(true)
    end)
    scanBtn=btn(win,T("Beruf scannen","Scan profession"),272,-524,145,24,function() F.ScanRecipes(true);F.Refresh(true) end)
    countsBtn=btn(win,T("Zusagen laden","Load responses"),18,-524,145,24,function() F.StartCalendarCounts() end)
    lowBox=edit(win,145,-524,42);lowBox:SetNumeric(true);lowBox:SetMaxLetters(2)
    highBox=edit(win,196,-524,42);highBox:SetNumeric(true);highBox:SetMaxLetters(2)
    rangeSave=btn(win,T("Levelbereich speichern","Save level range"),246,-524,180,24,function()
        if not selected then return end
        local a,z=tonumber(lowBox:GetText()),tonumber(highBox:GetText())
        if not a or not z or a<1 or z>60 or a>z then print("Forever Guild Life: "..T("Ungültiger Levelbereich (1–60).","Invalid level range (1–60)."));return end
        if not F.demo then local db=F.DB();db.ranges=db.ranges or {};db.ranges[selected[1]]={a,z};F.Refresh(true)
        else print("Forever Guild Life: "..T("Demo-Modus speichert keine Änderungen.","Demo mode does not save changes.")) end
    end)
    for j=1,6 do heads[j]=btn(win,"",18,-236,50,22,function(s) if sortKey==s.key then desc=not desc else sortKey=s.key;desc=s.key~="name" and s.key~="class" and s.key~="zone" end;F.Refresh(true) end) end
    scroll=CreateFrame("ScrollFrame",nil,win,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",18,-262);scroll:SetPoint("BOTTOMRIGHT",-33,91)
    content=CreateFrame("Frame",nil,scroll);content:SetSize(798,1);scroll:SetScrollChild(content)
    status=label(win,20,-H+47,W-40,18);status:SetTextColor(.85,.75,.49)
    label(win,20,-H+23,620,16,"GameFontDisableSmall"):SetText("Forever Guild Life "..F.version.."  |  "..T("Testversion","Test build"))
    btn(win,"Minimap",W-151,-H+31,100,24,function(s) if F.ToggleMinimap then s:SetText(F.ToggleMinimap() and "Minimap: On" or "Minimap: Off") end end)
    btn(win,"?",W-45,-H+31,27,24,showHelp)
    table.insert(UISpecialFrames,"ForeverGuildLifeWindow")
    win:SetScript("OnShow",function() F.Scan();resetDashboard();if mode=="members" or mode=="calendar" then F.RequestCalendar() end;F.Refresh(true);F.SyncGuild();if mode=="calendar" then F.StartCalendarCounts() end end);win:SetScript("OnHide",function() resetDashboard();F.CancelCalendarCounts();if F.CloseCalendarPanel then F.CloseCalendarPanel(true) end end);win:Hide()
end
function F.Open()
    if not win then create() end
    if not win:IsShown() then F.Request();win:Show() end
    if win.Raise then win:Raise() end
end
function F.Toggle()
    if win and win:IsShown() then win:Hide() else F.Open() end
end
SLASH_FOREVERGUILDLIFE1="/fgl"
SLASH_FOREVERGUILDLIFE2="/foreverguildlife"
SlashCmdList.FOREVERGUILDLIFE=function(msg)
    if msg=="calendar" then F.CalendarDebug()
    elseif msg=="event" then F.CalendarEventDebug()
    elseif msg=="write" then F.CalendarWriteTrace()
    elseif msg=="scan" then F.ScanRecipes(true)
    elseif msg=="sync" then F.ProfessionDebug()
    else F.Toggle() end
end









