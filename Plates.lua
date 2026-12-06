-- Levelmate Bars: Gegner-Plaketten im gewählten Design
--  * Lebensleiste, Name und Stufe im Stil (Blizzards Leiste wird nur unsichtbar gemacht,
--    Zauberleiste und Questsymbole bleiben).
--  * Ziel hervorheben: goldener Rahmen, Pfeil darüber, etwas größer; andere Plaketten
--    werden etwas blasser, solange du etwas anvisiert hast.
--  * Gegner, die dich angreifen: orangefarbener Rahmen.
local _, ns = ...
ns = ns or LevelmateBars

local P = {}
ns.Plates = P
local holders = {}      -- plate -> holder
local byUnit = {}       -- "nameplate3" -> holder

local function DB() return ns.DB() end

local function GetPlate(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or not plate then return nil end
    if plate.IsForbidden then
        local okf, forb = pcall(plate.IsForbidden, plate)
        if not okf or forb then return nil end
    end
    return plate
end

-- Blizzards Leiste/Name unsichtbar machen bzw. zurückholen
-- Alles von Blizzards Plakette ausblenden (Leiste, Name, Stufen-Kasten …) –
-- nur die Zauberleiste und die Schlachtzugsmarkierung bleiben sichtbar.
-- Auren-Anzeige von Blizzard bleibt: Addons duerfen Gegner-Auren nicht lesen, Blizzard schon
local KEEP = { "castBar", "CastBar", "RaidTargetFrame", "raidTargetIcon", "BuffFrame", "AurasFrame", "aurasFrame", "DebuffFrame", "buffFrame" }
local function BlizzAlpha(plate, a)
    local uf = plate and plate.UnitFrame
    if not uf then return end
    local keep = {}
    for _, k in ipairs(KEEP) do if uf[k] then keep[uf[k]] = true end end
    if uf.GetChildren then
        for _, c in ipairs({ uf:GetChildren() }) do
            if not keep[c] and c.SetAlpha then pcall(c.SetAlpha, c, a) end
        end
    end
    if uf.GetRegions then
        for _, r in ipairs({ uf:GetRegions() }) do
            if not keep[r] and r.SetAlpha then pcall(r.SetAlpha, r, a) end
        end
    end
end

-- Blizzards Auren-Anzeige auf der Plakette: an/aus und Groesse
local AURA_KEYS = { "BuffFrame", "AurasFrame", "aurasFrame", "DebuffFrame", "buffFrame" }
local function PlateAuras(plate)
    local uf = plate and plate.UnitFrame
    if not uf then return end
    local db = DB()
    for _, k in ipairs(AURA_KEYS) do
        local a = uf[k]
        if a then
            if a.SetAlpha then pcall(a.SetAlpha, a, db.plateDots and 1 or 0) end
            if a.SetScale then pcall(a.SetScale, a, db.plateAuraScale or 1) end
        end
    end
end

local ARROW = "Interface\\BUTTONS\\UI-MicroStream-Yellow"

local function Holder(plate)
    local h = holders[plate]
    if h then return h end
    h = CreateFrame("Frame", nil, plate)
    h:SetSize(130, 30)
    h:SetPoint("CENTER", plate, "CENTER", 0, 0)
    h:SetFrameLevel((plate:GetFrameLevel() or 1) + 5)
    h.arrow = h:CreateTexture(nil, "OVERLAY")
    h.arrow:SetTexture(ARROW)
    h.arrow:SetSize(18, 18)
    h.arrow:Hide()
    h.raid = h:CreateTexture(nil, "OVERLAY")
    h.raid:SetSize(16, 16)
    pcall(h.raid.SetTexture, h.raid, "Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    h.raid:Hide()
    holders[plate] = h
    return h
end

-- welches Design die Plaketten nutzen: eigenes Plaketten-Aussehen oder wie das Design
function P.PlateKey()
    local k = DB().plateStyle
    if k and k ~= "auto" and k ~= "ringe" and ns.Styles[k] and ns.Styles[k].Plate then return k end
    local s = ns.Frames and ns.Frames.StyleKey() or "klar"
    -- Ringe passen nicht auf eine Plakette: dann die schlichte Leiste
    if s == "ringe" then s = "klar" end
    if s == "custom" and ns.Custom and ns.Custom.Get().layout == "ring" then
        -- eigenes Design mit Ringen: Plakette trotzdem als Leiste (das Baukasten-Plakat ist immer eine Leiste)
        return "custom"
    end
    return s
end

-- Farbe, Name und Stufe nach den Gegner-Einstellungen anpassen (nach dem normalen Update)
function P.Tweak(w, unit)
    local db = DB()
    if db.plateColor == "reaction" then
        local r = unit and ns.Plain(UnitReaction, unit, "player")
        if r and r >= 5 then w.hp:SetStatusBarColor(0.26, 0.78, 0.32)
        elseif r == 4 then w.hp:SetStatusBarColor(0.95, 0.78, 0.22)
        else w.hp:SetStatusBarColor(0.86, 0.24, 0.26) end
    elseif db.plateColor == "own" then
        local c = db.plateCol or { 0.86, 0.24, 0.26 }
        w.hp:SetStatusBarColor(c[1], c[2], c[3])
    end
    if w.name and db.plateName == false then w.name:SetText("") end
    if w.level then
        local hideLv = (db.plateLevel == false)
        if hideLv then w.level:SetText("") end
        local par = w.level:GetParent()
        if par and par ~= w.frame and par ~= w.hp and par.SetShown then par:SetShown(not hideLv) end
    end
end

local function Build(h)
    local key = P.PlateKey()
    if h.widget and h.styleKey == key and h.rev == ns.rev then return h.widget end
    if h.widget then h.widget.frame:Hide() end
    local w = ns.Styles[key].Plate(h)
    ns.NameFonts(w)
    -- lange Namen nie umbrechen (sonst ueberlappen zwei Zeilen die Leiste)
    if w.name then
        if w.name.SetWordWrap then w.name:SetWordWrap(false) end
        if w.name.SetMaxLines then w.name:SetMaxLines(1) end
    end
    w.frame:SetPoint("CENTER", h, "CENTER", 0, 0)
    local hl = w.highlight or ns.GOLD
    w.border = ns.Border(w.hp, 2, hl[1], hl[2], hl[3], 1, 2)
    w.border:Hide()
    w.aggro = ns.Border(w.hp, 1, 1, 0.55, 0.15, 1, 1)
    w.aggro:Hide()
    h.arrow:ClearAllPoints()
    h.arrow:SetPoint("BOTTOM", w.hp, "TOP", 0, 38)
    h.raid:ClearAllPoints()
    h.raid:SetPoint("RIGHT", w.hp, "LEFT", -4, 0)
    -- deine DoTs ueber dem Namen
    if not h.dots then
        h.dots = {}
        for i = 1, 5 do h.dots[i] = ns.AuraIcon(h, 18) end
    end
    for i = 1, 5 do
        h.dots[i]:ClearAllPoints()
        h.dots[i]:SetPoint("BOTTOMLEFT", w.hp, "TOPLEFT", (i - 1) * 20, 18)
    end
    h.widget, h.styleKey, h.rev = w, key, ns.rev
    return w
end

local function IsTarget(unit)
    return ns.Plain(UnitIsUnit, unit, "target") == true
end
local function HasAggro(unit)
    local s = ns.Plain(UnitThreatSituation, "player", unit)
    if s and s >= 2 then return true end
    return ns.Plain(UnitIsUnit, unit .. "target", "player") == true
end

local function Emphasis(h)
    local w, unit = h.widget, h.unit
    if not w or not unit then return end
    local db = DB()
    local isT = db.highlight and IsTarget(unit)
    local base = db.plateScale or 1
    if isT then
        w.border:Show(); w.aggro:Hide(); h.arrow:Show()
        h:SetScale(base * 1.18)
        h:SetAlpha(1)
        h:SetFrameLevel((h:GetParent():GetFrameLevel() or 1) + 15)
    else
        w.border:Hide(); h.arrow:Hide()
        if db.aggro and HasAggro(unit) then w.aggro:Show() else w.aggro:Hide() end
        h:SetScale(base)
        local anyTarget = db.highlight and db.dimOthers and UnitExists("target")
        h:SetAlpha(anyTarget and 0.72 or 1)
        h:SetFrameLevel((h:GetParent():GetFrameLevel() or 1) + 5)
    end
    -- Schlachtzugsmarkierung
    local idx = ns.Plain(GetRaidTargetIndex, unit)
    if idx and SetRaidTargetIconTexture then
        pcall(SetRaidTargetIconTexture, h.raid, idx); h.raid:Show()
    else
        h.raid:Hide()
    end
end

local function UpdateDots(h)
    if not h.dots then return end
    -- Blizzard zeigt deine DoTs auf der Plakette selbst an (Addons duerfen Gegner-Auren nicht lesen);
    -- eigene Symbole hier wuerden nur doppelt erscheinen
    local list = {}
    for i = 1, 5 do
        if list[i] then ns.SetAuraIcon(h.dots[i], list[i]) else h.dots[i]:Hide() end
    end
end

local function Update(h)
    if not h or not h.unit or not h.widget then return end
    ns.UpdatePlate(h.widget, h.unit)
    P.Tweak(h.widget, h.unit)
    Emphasis(h)
    UpdateDots(h)
end

local function Added(unit)
    if not DB().plates then return end
    local plate = GetPlate(unit)
    if not plate then return end
    local h = Holder(plate)
    h.unit = unit
    byUnit[unit] = h
    Build(h)
    BlizzAlpha(plate, 0)
    PlateAuras(plate)
    h:Show()
    Update(h)
end

local function Removed(unit)
    local h = byUnit[unit]
    byUnit[unit] = nil
    if h then h.unit = nil; h:Hide() end
end

function P.Rebuild()
    for unit, h in pairs(byUnit) do
        local plate = h:GetParent()
        if DB().plates then
            Build(h); BlizzAlpha(plate, 0); PlateAuras(plate); h:Show(); Update(h)
        else
            BlizzAlpha(plate, 1); h:Hide()
        end
    end
    if DB().plates and C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, list = pcall(C_NamePlate.GetNamePlates)
        for _, plate in ipairs(ok and list or {}) do
            local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            if unit and not byUnit[unit] then pcall(Added, unit) end
        end
    end
end

function P.Init()
    P.ready = true
    P.Rebuild()
end

ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit) Added(unit) end)
ns.On("NAME_PLATE_UNIT_REMOVED", function(_, unit) Removed(unit) end)
for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_FLAGS",
    "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "UNIT_TARGET", "UNIT_HEALTH_FREQUENT" }) do
    ns.On(ev, function(_, unit)
        local h = unit and byUnit[unit]
        if h then Update(h) end
    end)
end
ns.On("UNIT_AURA", function(_, unit)
    local h = unit and byUnit[unit]
    if h then UpdateDots(h) end
end)
ns.On("PLAYER_TARGET_CHANGED", function() for _, h in pairs(byUnit) do Emphasis(h) end end)
ns.On("RAID_TARGET_UPDATE", function() for _, h in pairs(byUnit) do Emphasis(h) end end)
