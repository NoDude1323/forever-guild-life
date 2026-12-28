local _,F=...
local T=F.T
local panel,title,subtitle,resultIcon,scroll,content,info,rows
local current,orderID
local quantityBox,notesBox,orderBtn,claimBtn,releaseBtn,doneBtn,cancelBtn,closeBtn,statusText
local updating=false
local requested={}
local function label(parent,x,y,w,h,style)
    local f=parent:CreateFontString(nil,"OVERLAY",style or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",x,y);f:SetSize(w,h);f:SetJustifyH("LEFT");f:SetWordWrap(false)
    return f
end
local function button(parent,text,x,y,w,h,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,y);b:SetSize(w,h);b:SetText(text);b:SetScript("OnClick",click);return b
end
local function itemName(id)
    if not id then return nil end
    return F.Value(F.Safe(C_Item and C_Item.GetItemNameByID,id),"string",nil) or F.Value(F.Safe(GetItemInfo,id),"string",nil)
end
local function itemIcon(id)
    if not id then return nil end
    return F.Safe(C_Item and C_Item.GetItemIconByID,id) or F.Safe(GetItemIcon,id)
end
local function spellIcon(id)
    if not id then return nil end
    return F.Safe(C_Spell and C_Spell.GetSpellTexture,id) or F.Safe(GetSpellTexture,id)
end
local function request(id)
    if id and not requested[id] then requested[id]=true;F.Safe(C_Item and C_Item.RequestLoadItemDataByID,id);F.Safe(GetItemInfo,id) end
end
local function icon(parent,x,y,size)
    local b=CreateFrame("Button",nil,parent)
    b:SetPoint("TOPLEFT",x,y);b:SetSize(size,size)
    b.tex=b:CreateTexture(nil,"ARTWORK");b.tex:SetAllPoints();b.tex:SetTexCoord(.07,.93,.07,.93)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        local ok=false
        if self.itemID then
            ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"item:"..self.itemID)
        elseif self.spellID then
            ok=pcall(GameTooltip.SetHyperlink,GameTooltip,"spell:"..self.spellID)
        end
        if self.spellID and not self.itemID and (not ok or GameTooltip:NumLines()==0) and GameTooltip.SetSpellByID then
            ok=pcall(GameTooltip.SetSpellByID,GameTooltip,self.spellID)
        end
        if not ok or GameTooltip:NumLines()==0 then GameTooltip:SetText(self.label or T("Keine Gegenstandsdaten","No item data")) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return b
end
local function setIcon(b,item,spell,texture,name)
    b.itemID=item;b.spellID=spell;b.label=name
    b.tex:SetTexture(itemIcon(item) or spellIcon(spell) or texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    request(item)
end
local function quantity()
    local n=tonumber(quantityBox and quantityBox:GetText()) or 0
    return n>=1 and n<=999 and n==math.floor(n) and n or nil
end
local function render()
    if not panel or not panel:IsShown() or not current then return end
    local r=current
    if orderID then r=F.WorkshopGet(orderID) end
    if not r then panel:Hide();return end
    if not orderID and type(r.materials)~="table" then
        local remote=F.WorkshopMaterial(r.id)
        if remote then r.materials=remote.materials;r.outputMin=remote.outputMin;r.outputMax=remote.outputMax end
    end
    local qty=orderID and r.qty or quantity() or 1
    local name=itemName(r.itemID) or r.name
    title:SetText(name)
    local detail=r.profession or ""
    if r.recipeName and r.recipeName~=name then detail=detail.."  |  "..r.recipeName end
    if r.outputMin and r.outputMin>1 then detail=detail.."  |  "..T("Ergebnis: ","Yield: ")..r.outputMin..(r.outputMax and r.outputMax>r.outputMin and ("-"..r.outputMax) or "") end
    subtitle:SetText(detail)
    setIcon(resultIcon,r.itemID,r.spellID,nil,name)
    local materials=r.materials
    if type(materials)~="table" then
        info:SetText(T("Materialdaten fehlen. Gildenabfrage gestartet; eigenes Berufsfenster ggf. erneut öffnen.","Reagent data missing. Guild request started; reopen your own profession if needed."))
        materials={}
    elseif #materials==0 then info:SetText(T("Die Berufs-API meldet keine benötigten Materialien.","The profession API reports no required reagents."))
    else info:SetText(T("Materialbedarf für ","Reagents for ")..qty.." "..T("Herstellungen. Mouseover zeigt den WoW-Tooltip.","crafts. Hover for the WoW tooltip.")) end
    content:SetHeight(math.max(1,#materials*35))
    for i,m in ipairs(materials) do
        local row=rows[i]
        if not row then
            row=CreateFrame("Frame",nil,content);row:SetPoint("TOPLEFT",0,-(i-1)*35);row:SetSize(495,35)
            local bg=row:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints();bg:SetColorTexture(.16,.12,.085,i%2==0 and .9 or .6)
            row.icon=icon(row,4,-3,28)
            row.name=label(row,42,0,350,35)
            row.qty=label(row,395,0,92,35,"GameFontNormal");row.qty:SetJustifyH("RIGHT")
            rows[i]=row
        end
        local labelText=itemName(m.itemID) or m.name or (m.itemID and ("Item #"..m.itemID)) or T("Unbekanntes Material","Unknown reagent")
        setIcon(row.icon,m.itemID,nil,m.icon,labelText)
        local tags=m.alternative and ("  ("..T("Alternative","Alternative").." "..tostring(m.slot)..")") or ""
        if m.optional then tags=tags.."  ("..T("optional","optional")..")" end
        row.name:SetText(labelText..tags);row.qty:SetText(m.quantity*qty.."×");row:Show()
    end
    for i=#materials+1,#rows do rows[i]:Hide() end
    if scroll.UpdateScrollChildRect then F.Safe(scroll.UpdateScrollChildRect,scroll) end
    if orderID then
        statusText:SetText(F.WorkshopStatus(r).."  |  "..T("Auftraggeber: ","Requester: ")..r.requester..(r.assignee~="" and ("  |  "..T("Handwerker: ","Crafter: ")..r.assignee) or ""))
        local claim,release,done,cancel=F.WorkshopActions(r)
        orderBtn:Hide();claimBtn:SetShown(claim);releaseBtn:SetShown(release);doneBtn:SetShown(done);cancelBtn:SetShown(cancel)
        updating=true;quantityBox:SetText(tostring(r.qty));notesBox:SetText(r.notes or "");updating=false
        quantityBox:Disable();notesBox:Disable();closeBtn:SetText(T("Schließen","Close"))
    else
        statusText:SetText(T("Neuer Werkstattauftrag","New workshop order"))
        claimBtn:Hide();releaseBtn:Hide();doneBtn:Hide();cancelBtn:Hide()
        orderBtn:Show();orderBtn:SetEnabled(type(r.materials)=="table" and quantity()~=nil)
        quantityBox:Enable();notesBox:Enable();closeBtn:SetText(T("Abbrechen","Cancel"))
    end
end
local function edit(parent,x,y,w,max,numeric)
    local box=CreateFrame("EditBox",nil,parent,"InputBoxTemplate");box:SetPoint("TOPLEFT",x,y);box:SetSize(w,25);box:SetAutoFocus(false);box:SetMaxLetters(max)
    if numeric then box:SetNumeric(true) end
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    return box
end
local function build(parent)
    if not panel then
        panel=CreateFrame("Frame",nil,parent,"BackdropTemplate");panel:SetSize(550,500);panel:SetPoint("CENTER");panel:SetFrameLevel(parent:GetFrameLevel()+45);panel:EnableMouse(true)
        panel:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=20})
        local fill=panel:CreateTexture(nil,"BACKGROUND",nil,-8);fill:SetPoint("TOPLEFT",5,-5);fill:SetPoint("BOTTOMRIGHT",-5,5);fill:SetColorTexture(.085,.061,.045,1)
        resultIcon=icon(panel,19,-18,45)
        title=label(panel,76,-14,420,28,"GameFontNormalLarge")
        subtitle=label(panel,76,-43,420,23)
        button(panel,"X",507,-12,28,25,function() panel:Hide() end)
        label(panel,20,-79,490,24,"GameFontNormal"):SetText(T("Benötigte Materialien","Required reagents"))
        scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate");scroll:SetPoint("TOPLEFT",20,-110);scroll:SetSize(495,210)
        content=CreateFrame("Frame",nil,scroll);content:SetSize(495,1);scroll:SetScrollChild(content);rows={}
        info=label(panel,20,-326,510,43);info:SetWordWrap(true);info:SetTextColor(.85,.75,.49)
        statusText=label(panel,20,-372,510,24,"GameFontNormalSmall")
        label(panel,20,-399,120,23):SetText(T("Herstellungen","Crafts"))
        quantityBox=edit(panel,148,-398,58,3,true)
        label(panel,224,-399,88,23):SetText(T("Bemerkung","Note"))
        notesBox=edit(panel,310,-398,210,160,false)
        quantityBox:SetScript("OnTextChanged",function() if not updating then render() end end)
        orderBtn=button(panel,T("Auftrag hinzufügen","Add order"),20,-458,210,27,function()
            if orderID or not current then return end
            local ok,msg=F.CreateWorkshopOrder(current,quantity(),notesBox:GetText())
            if ok then panel:Hide();if F.OpenWorkshop then F.OpenWorkshop() end else info:SetText(msg or T("Auftrag nicht erstellt.","Order not created.")) end
        end)
        claimBtn=button(panel,T("Übernehmen","Claim"),20,-458,120,27,function() F.WorkshopAction(orderID,"claim") end)
        releaseBtn=button(panel,T("Freigeben","Release"),20,-458,120,27,function() F.WorkshopAction(orderID,"release") end)
        doneBtn=button(panel,T("Erledigt","Done"),148,-458,120,27,function() F.WorkshopAction(orderID,"done") end)
        cancelBtn=button(panel,T("Stornieren","Cancel order"),276,-458,120,27,function() F.WorkshopAction(orderID,"cancel") end)
        closeBtn=button(panel,T("Abbrechen","Cancel"),405,-458,124,27,function() panel:Hide() end)
        panel:SetScript("OnHide",function() GameTooltip:Hide() end)
        panel:Hide()
    end
end
function F.ShowRecipeDetails(parent,recipe)
    build(parent);orderID=nil;current=recipe
    updating=true;quantityBox:Enable();notesBox:Enable();quantityBox:SetText("1");notesBox:SetText("");updating=false
    panel:Show();scroll:SetVerticalScroll(0);render()
    if type(recipe.materials)~="table" then F.RequestWorkshopMaterial(recipe.id) end
end
function F.ShowWorkshopOrder(parent,order)
    build(parent);orderID=order.id;current=order
    panel:Show();scroll:SetVerticalScroll(0);render()
end
function F.RefreshRecipeDetails() if panel and panel:IsShown() then render() end end
local evt=CreateFrame("Frame")
for _,e in ipairs({"GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT"}) do pcall(evt.RegisterEvent,evt,e) end
evt:SetScript("OnEvent",function() if panel and panel:IsShown() then render() end end)
