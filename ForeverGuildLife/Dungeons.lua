local _, F=...
local T=F.T
-- Suggested Classic-era group ranges, not hard entry requirements.
F.dungeons={
 {"rfc",T("Flammenschlund","Ragefire Chasm"),13,18},
 {"wc",T("Höhlen des Wehklagens","Wailing Caverns"),17,24},
 {"dm",T("Todesminen","Deadmines"),17,26},
 {"sfk",T("Burg Schattenfang","Shadowfang Keep"),22,30},
 {"bfd",T("Tiefschwarze Grotte","Blackfathom Deeps"),24,32},
 {"stocks",T("Verlies","The Stockade"),23,32},
 {"gnomer",T("Gnomeregan","Gnomeregan"),29,38},
 {"rfk",T("Kral der Klingenhauer","Razorfen Kraul"),30,40},
 {"smg",T("Scharlachrotes Kloster: Friedhof","Scarlet Monastery: Graveyard"),30,38},
 {"sml",T("Scharlachrotes Kloster: Bibliothek","Scarlet Monastery: Library"),33,42},
 {"sma",T("Scharlachrotes Kloster: Waffenkammer","Scarlet Monastery: Armory"),36,44},
 {"smc",T("Scharlachrotes Kloster: Kathedrale","Scarlet Monastery: Cathedral"),39,46},
 {"rfd",T("Hügel der Klingenhauer","Razorfen Downs"),36,46},
 {"ulda",T("Uldaman","Uldaman"),40,50},
 {"zf",T("Zul'Farrak","Zul'Farrak"),44,54},
 {"mara",T("Maraudon","Maraudon"),46,55},
 {"st",T("Versunkener Tempel","Sunken Temple"),50,60},
 {"brd",T("Schwarzfelstiefen","Blackrock Depths"),52,60},
 {"lbrs",T("Untere Schwarzfelsspitze","Lower Blackrock Spire"),55,60},
 {"ubrs",T("Obere Schwarzfelsspitze","Upper Blackrock Spire"),58,60},
 {"dm_e",T("Düsterbruch: Ost","Dire Maul: East"),55,60},
 {"dm_w",T("Düsterbruch: West","Dire Maul: West"),58,60},
 {"dm_n",T("Düsterbruch: Nord","Dire Maul: North"),58,60},
 {"strat",T("Stratholme","Stratholme"),58,60},
 {"scholo",T("Scholomance","Scholomance"),58,60},
}
function F.Range(d)
    local ranges=F.DB().ranges
    local r=type(ranges)=="table" and ranges[d[1]]
    if type(r)=="table" and type(r[1])=="number" and type(r[2])=="number" and r[1]>=1 and r[2]<=60 and r[1]<=r[2] then return r[1],r[2] end
    return d[3],d[4]
end
function F.Matches(m,d,includeHigher)
    local low,high=F.Range(d)
    return m.level>=low and (includeHigher or m.level<=high)
end


function F.DungeonByID(id)
    for _,d in ipairs(F.dungeons) do if d[1]==id then return d end end
end
local function normalizedTitle(s)
    return (tostring(s or ""):lower():gsub("%[fgl:[^%]]+%]",""):gsub("%[%d+%]",""):gsub("[%s%p]",""))
end
function F.DungeonByTitle(title)
    local key=normalizedTitle(title)
    for _,d in ipairs(F.dungeons) do if normalizedTitle(d[2])==key then return d end end
end
function F.DungeonMarker(d)
    if not d then return "" end
    local low=F.Range(d)
    return "[FGL:"..d[1]..":"..low.."]"
end
function F.DungeonFromMarker(text)
    if type(text)~="string" then return nil end
    local id,min=text:lower():match("%[fgl:([%w_]+):(%d+)%]")
    local d=F.DungeonByID(id);min=tonumber(min)
    if d and min and min>=1 and min<=60 then return d,min end
    id=text:lower():match("%[fgl:([%w_]+)%]")
    d=F.DungeonByID(id)
    if d then return d,F.Range(d) end
end
-- Maximum coverage of a standard five-player group, preferring primary roles.
-- Each accepted participant can contribute to at most one slot.
function F.DungeonGroupSlots(list,roleFor)
    local roles={TANK=1,HEALER=2,DAMAGER=3}
    local limits={1,1,3}
    local states={[0]={0,0,0,0}}
    local unknown=0
    for _,v in ipairs(list) do
        if v.status==1 or v.status==3 or v.status==6 then
            local a,b=roleFor(v.name)
            if not roles[a] then unknown=unknown+1
            else
                local nextStates={}
                for k,st in pairs(states) do nextStates[k]=st end
                for _,st in pairs(states) do
                    for i,role in ipairs({a,b or "-"}) do
                        local r=roles[role]
                        if r and st[r]<limits[r] then
                            local n={st[1],st[2],st[3],st[4]+(i==1 and 1 or 0)}
                            n[r]=n[r]+1
                            local k=n[1]*100+n[2]*10+n[3]
                            if not nextStates[k] or n[4]>nextStates[k][4] then nextStates[k]=n end
                        end
                    end
                end
                states=nextStates
            end
        end
    end
    local best,bestCount,bestKey={0,0,0,0},0,0
    for k,st in pairs(states) do
        local count=st[1]+st[2]+st[3]
        if count>bestCount or count==bestCount and (st[4]>best[4] or st[4]==best[4] and k>bestKey) then
            best,bestCount,bestKey=st,count,k
        end
    end
    return best[1],best[2],best[3],unknown
end
