-- Levelmate Bars: "Eigenes Design" – ein Baukasten
--  * startet von einer Vorlage (Klar, Segmentiert, Ringe, Gold) und laesst alles verstellen:
--    Leisten, Oberflaeche, Farben, Rahmen, Texte, Kopfzeile, Portraet, Plaketten, Erfahrung
--  * Einstellungen liegen in LevelmateBars_DB.custom (flache Tabelle, Farben als {r, g, b})
--  * Teilen: als Text-Code exportieren/importieren (eigener, sicherer Leser – kein loadstring)
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L

local C = {}
ns.Custom = C

---------------------------------------------------------------------------
-- Schema: jeder Schluessel mit Typ, Grenzen und Grundwert (= Vorlage "Klar")
---------------------------------------------------------------------------
local GOLD = { 0.95, 0.76, 0.31 }
local SCHEMA = {
    layout        = { "enum", { "bars", "ring" }, "bars" },
    border        = { "enum", { "none", "thin", "gold", "double", "classic" }, "none" },
    borderSize    = { "num", 1, 4, 1 },
    pad           = { "num", 0, 20, 0 },
    panelAlpha    = { "num", 0, 1, 0 },
    colPanel      = { "color", { 0.11, 0.10, 0.08 } },
    colBorder     = { "color", GOLD },
    texture       = { "enum", { "flat", "gradient", "gloss", "segments", "classic" }, "flat" },
    segCount      = { "num", 4, 40, 20 },
    hpH           = { "num", 8, 40, 20 },
    pwH           = { "num", 0, 30, 13 },
    gap           = { "num", 0, 16, 4 },
    barBorder     = { "bool", false },
    colBarBg      = { "color", { 0.15, 0.165, 0.19 } },
    colHp         = { "color", { 0.25, 0.75, 0.37 } },
    hpClass       = { "bool", false },
    targetReaction = { "bool", true },
    colPw         = { "color", { 0.24, 0.55, 0.99 } },
    pwAuto        = { "bool", true },
    colName       = { "color", { 0.92, 0.93, 0.95 } },
    nameClass     = { "bool", false },
    hpPos         = { "enum", { "left", "center", "right", "off" }, "right" },
    hpFmt         = { "enum", { "percent", "value", "both" }, "both" },
    pwPos         = { "enum", { "left", "center", "right", "off" }, "right" },
    pwFmt         = { "enum", { "percent", "value", "both" }, "value" },
    showName      = { "bool", true },
    showLevel     = { "bool", true },
    showClass     = { "bool", true },
    levelStyle    = { "enum", { "box", "circle", "text" }, "box" },
    portrait      = { "enum", { "off", "round", "square" }, "off" },
    portraitSide  = { "enum", { "left", "right" }, "left" },
    mirror        = { "bool", true },
    plateW        = { "num", 70, 220, 112 },
    plateH        = { "num", 4, 24, 11 },
    plateTexture  = { "enum", { "flat", "gradient", "gloss", "segments", "classic" }, "flat" },
    plateBorder   = { "bool", true },
    platePct      = { "enum", { "left", "center", "right", "off" }, "right" },
    plateColorCustom = { "bool", false },
    colPlate      = { "color", { 0.90, 0.28, 0.30 } },
    colPlateHL    = { "color", GOLD },
    xpH           = { "num", 2, 20, 6 },
    colXp         = { "color", { 0.61, 0.42, 1.0 } },
    colRested     = { "color", { 0.20, 0.27, 0.43 } },
    xpTicks       = { "num", 0, 20, 0 },
    xpTexture     = { "enum", { "flat", "gradient", "gloss", "classic" }, "flat" },
    xpBorder      = { "bool", false },
    xpText        = { "enum", { "above", "below", "inside", "off" }, "above" },
    colTarget     = { "color", { 0.90, 0.28, 0.30 } },
    ringCenter    = { "enum", { "portrait", "percent", "class", "none" }, "portrait" },
    -- Zielrahmen (Gegner) mit eigenen Einstellungen
    targetOwn     = { "bool", false },
    tWidth        = { "num", 60, 150, 100 },
    tHpH          = { "num", 8, 40, 20 },
    tPwH          = { "num", 0, 30, 13 },
    tHpPos        = { "enum", { "left", "center", "right", "off" }, "left" },
    tHpFmt        = { "enum", { "percent", "value", "both" }, "percent" },
    colTargetBorder = { "color", GOLD },
    tEliteEdge    = { "bool", true },
}
C.SCHEMA = SCHEMA

local TEMPLATES = {
    klar = {},
    segmente = {
        texture = "segments", segCount = 10, hpH = 16, pwH = 6, gap = 2, barBorder = true,
        colHp = { 0.30, 0.78, 0.25 }, colBarBg = { 0.07, 0.08, 0.09 }, colPw = { 0.30, 0.55, 1.0 },
        hpFmt = "percent", pwFmt = "percent", plateTexture = "segments", plateH = 9,
        xpTicks = 20, colXp = { 0.63, 0.48, 1.0 },
    },
    ringe = { layout = "ring", plateH = 8, levelStyle = "circle", xpH = 4 },
    gold = {
        border = "gold", pad = 12, panelAlpha = 0.2, texture = "gradient", barBorder = true,
        colBarBg = { 0.051, 0.047, 0.039 }, colHp = { 0.25, 0.64, 0.35 }, colPw = { 0.23, 0.45, 0.85 },
        hpH = 16, pwH = 9, gap = 5, hpPos = "center", pwPos = "off", levelStyle = "text", colName = GOLD,
        plateTexture = "gradient", plateH = 10, xpH = 12, colXp = GOLD, colRested = { 0.23, 0.20, 0.125 }, xpTicks = 10,
        xpTexture = "gradient", xpBorder = true,
    },
}
TEMPLATES.klassisch = {
    border = "classic", pad = 7, panelAlpha = 0.88, colPanel = { 0.04, 0.04, 0.06 }, colBorder = { 0.78, 0.78, 0.82 },
    texture = "classic", hpH = 14, pwH = 10, gap = 2, colHp = { 0.15, 0.80, 0.15 },
    targetReaction = false, colTarget = { 0.15, 0.80, 0.15 }, colBarBg = { 0.06, 0.06, 0.07 },
    hpPos = "center", hpFmt = "value", pwPos = "center", portrait = "round", levelStyle = "circle",
    plateTexture = "classic", plateH = 10, xpTexture = "classic", xpH = 10, xpText = "inside", xpTicks = 20, xpBorder = true,
    colXp = { 0.58, 0.0, 0.55 }, colRested = { 0.0, 0.39, 0.88 },
    tHpPos = "center", tHpFmt = "value", tHpH = 14, tPwH = 10, colTargetBorder = { 0.78, 0.78, 0.82 },
}
C.TEMPLATES = TEMPLATES
C.TEMPLATE_ORDER = { "klar", "segmente", "ringe", "gold", "klassisch" }

local function Copy(v)
    if type(v) == "table" then return { v[1], v[2], v[3] } end
    return v
end

function C.FromTemplate(key)
    local t = {}
    for k, def in pairs(SCHEMA) do t[k] = Copy(def[#def]) end
    for k, v in pairs(TEMPLATES[key] or {}) do t[k] = Copy(v) end
    t.template = key
    return t
end

-- Einstellungen holen und Luecken/kaputte Werte reparieren
function C.Get()
    local db = ns.DB()
    if type(db.custom) ~= "table" then
        local base = (db.style and TEMPLATES[db.style]) and db.style or "klar"
        db.custom = C.FromTemplate(base)
    end
    local c = db.custom
    for k, def in pairs(SCHEMA) do
        local v, typ = c[k], def[1]
        local ok = (typ == "num" and type(v) == "number")
            or (typ == "bool" and type(v) == "boolean")
            or (typ == "color" and type(v) == "table" and type(v[1]) == "number")
        if typ == "enum" then
            ok = false
            for _, e in ipairs(def[2]) do if e == v then ok = true end end
        end
        if not ok then c[k] = Copy(def[#def]) end
    end
    return c
end

function C.Set(key, value)
    local c = C.Get()
    c[key] = value
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
local CL_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local function Surface(bar, texture, h, segCount, bgColor, width)
    if texture == "classic" then
        pcall(bar.SetStatusBarTexture, bar, CL_BAR)
    elseif texture == "gradient" then
        local hi = ns.Tex(bar, "OVERLAY", 1, 1, 1, 0.16)
        hi:SetPoint("TOPLEFT"); hi:SetPoint("TOPRIGHT"); hi:SetHeight(1)
        local lo = ns.Tex(bar, "OVERLAY", 0, 0, 0, 0.28)
        lo:SetPoint("BOTTOMLEFT"); lo:SetPoint("BOTTOMRIGHT"); lo:SetHeight(math.max(2, math.floor(h * 0.38)))
    elseif texture == "gloss" then
        local top = ns.Tex(bar, "OVERLAY", 1, 1, 1, 0.20)
        top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(math.max(1, math.floor(h * 0.45)))
        local lo = ns.Tex(bar, "OVERLAY", 0, 0, 0, 0.15)
        lo:SetPoint("BOTTOMLEFT"); lo:SetPoint("BOTTOMRIGHT"); lo:SetHeight(math.max(1, math.floor(h * 0.25)))
    elseif texture == "segments" then
        -- feine dunkle Striche auf einer Leiste mit leichtem Verlauf (wie "Segmentiert")
        local top = ns.Tex(bar, "OVERLAY", 1, 1, 1, 0.20)
        top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(math.max(1, math.floor(h * 0.42)))
        local lo = ns.Tex(bar, "OVERLAY", 0, 0, 0, 0.22)
        lo:SetPoint("BOTTOMLEFT"); lo:SetPoint("BOTTOMRIGHT"); lo:SetHeight(math.max(1, math.floor(h * 0.30)))
        local host = CreateFrame("Frame", nil, bar)
        host:SetAllPoints(bar)
        host:SetFrameLevel((bar:GetFrameLevel() or 1) + 1)
        ns.Gaps(host, segCount, 1, { 0.02, 0.025, 0.03 }, width)
    end
end

local function PlaceText(fs, bar, pos)
    if pos == "left" then fs:SetPoint("LEFT", bar, "LEFT", 6, 0)
    elseif pos == "center" then fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
    else fs:SetPoint("RIGHT", bar, "RIGHT", -6, 0) end
end

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local function Frame(f, c)
    if c.border == "classic" then
        local bd = CreateFrame("Frame", nil, f, "BackdropTemplate")
        bd:SetAllPoints(f)
        bd:SetFrameLevel(f:GetFrameLevel() or 1)
        if bd.SetBackdrop then
            bd:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 12 + 2 * c.borderSize, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            bd:SetBackdropColor(c.colPanel[1], c.colPanel[2], c.colPanel[3], c.panelAlpha)
            bd:SetBackdropBorderColor(c.colBorder[1], c.colBorder[2], c.colBorder[3], 1)
        end
        return { SetColor = function(_, r, g, b, a) if bd.SetBackdropBorderColor then bd:SetBackdropBorderColor(r, g, b, a or 1) end end }
    end
    local bg = ns.Tex(f, "BACKGROUND", c.colPanel[1], c.colPanel[2], c.colPanel[3], c.panelAlpha)
    bg:SetAllPoints()
    local b, s = c.colBorder, c.borderSize
    local outer
    if c.border == "thin" then
        outer = ns.Border(f, s, b[1], b[2], b[3], 1)
    elseif c.border == "gold" then
        outer = ns.Border(f, s, b[1], b[2], b[3], 1)
        ns.Border(f, 1, b[1] * 0.38, b[2] * 0.38, b[3] * 0.48, 1, -(s + 2))
    elseif c.border == "double" then
        outer = ns.Border(f, s, b[1], b[2], b[3], 1)
        ns.Border(f, s, b[1], b[2], b[3], 0.8, -(s + 3))
    end
    return outer
end

-- Fuer das Ziel: Einstellungen mit den Ziel-Werten ueberlagern
local function TargetView(c)
    local t = setmetatable({}, { __index = c })
    t.hpH, t.pwH = c.tHpH, c.tPwH
    t.hpPos, t.hpFmt = c.tHpPos, c.tHpFmt
    t.colBorder = c.colTargetBorder
    return t
end

-- Farb-Haken fuer die gemeinsame Aktualisierung
local function Hooks(w, c)
    w.hpColor = function(unit, kind, r, g, b)
        if kind == "target" then
            -- Freunde gruen, Neutrale gelb, Spieler in Klassenfarbe bleiben immer so;
            -- nur Feinde bekommen deine Gegnerfarbe
            if ns.IsHostileNPC(unit) then return c.colTarget[1], c.colTarget[2], c.colTarget[3] end
            return r, g, b
        elseif c.hpClass and (kind == "pet" or ns.Plain(UnitIsPlayer, unit)) then
            local cr, cg, cb = ns.ClassColor(kind == "pet" and "player" or unit)
            if cr then return cr, cg, cb end
        end
        return c.colHp[1], c.colHp[2], c.colHp[3]
    end
    w.pwColor = function(unit, kind, r, g, b)
        if c.pwAuto then return r, g, b end
        return c.colPw[1], c.colPw[2], c.colPw[3]
    end
    w.nameColor = c.colName
    w.nameClass = c.nameClass
end

---------------------------------------------------------------------------
-- Spieler / Ziel / Begleiter
---------------------------------------------------------------------------
local function UnitRing(parent, kind, c)
    local w = ns.Styles.ringe.Unit(parent, kind)
    w.style = "custom"
    Hooks(w, c)
    w.hpTextColored, w.pwTextColored = false, false
    w.hpFmt, w.pwFmt = c.hpFmt, c.pwFmt
    if not c.showClass and w.sub then w.sub:Hide() end
    -- Mitte der Ringe: Portraet, grosse Prozentzahl, Klassensymbol oder leer
    local pt = w.portrait
    if pt and c.ringCenter ~= "portrait" then
        w.portrait = nil
        pt:Hide()
        if c.ringCenter == "percent" then
            local host = CreateFrame("Frame", nil, w.frame)
            host:SetAllPoints(w.frame); host:SetFrameLevel((w.frame:GetFrameLevel() or 1) + 6)
            w.pctText = ns.Font(host, 22, false, "OUTLINE")
            w.pctText:SetPoint("CENTER", pt, "CENTER", 0, 0)
        elseif c.ringCenter == "class" then
            local icon = pt:GetParent():CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(pt)
            w.afterUpdate = function(unit)
                local ok, _, token = pcall(UnitClass, unit)
                local tc = ok and token and not ns.Secret(token) and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[token]
                if tc and ns.Plain(UnitIsPlayer, unit) then
                    icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
                    icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
                    icon:Show()
                else
                    -- NPCs haben keine Klasse: dann doch das Portraet
                    icon:SetTexCoord(0, 1, 0, 1)
                    if not pcall(SetPortraitTexture, icon, unit) then icon:Hide() end
                end
            end
        end
    end
    return w
end

function C.Unit(parent, kind)
    local c = C.Get()
    if c.layout == "ring" then return UnitRing(parent, kind, c) end
    local own = (kind == "target") and c.targetOwn
    if own then c = TargetView(c) end
    local db = ns.DB()
    local k = ns.FS()
    local W = math.floor((db.width or 220) * (own and (c.tWidth / 100) or 1) + 0.5)
    local mirrored = (kind == "target") and c.mirror
    local w = { kind = kind, style = "custom" }
    local f = CreateFrame("Frame", nil, parent)
    w.frame = f
    local outer = Frame(f, c)
    -- Elite/Selten am Rahmen des Ziels zeigen
    if kind == "target" and c.tEliteEdge and outer then
        local base = c.colBorder
        w.afterUpdate = function(unit)
            local cl = ns.Plain(UnitClassification, unit)
            if cl == "elite" or cl == "worldboss" then outer:SetColor(1, 0.82, 0.25, 1)
            elseif cl == "rare" or cl == "rareelite" then outer:SetColor(0.65, 0.80, 1.0, 1)
            else outer:SetColor(base[1], base[2], base[3], 1) end
        end
    end
    local pad = (c.border == "none" and c.panelAlpha < 0.05) and c.pad or math.max(c.pad, c.borderSize + 4)
    local headOn = c.showName or c.showLevel or c.showClass
    local headH = headOn and math.ceil(16 * k) or 0
    local headGap = headOn and 6 or 0
    local hpH, pwH, gap = c.hpH, c.pwH, c.gap
    local barsH = hpH + (pwH > 0 and (gap + pwH) or 0)
    -- Portraet
    local pSize = (c.portrait ~= "off") and (headH + headGap + barsH) or 0
    local side = c.portraitSide
    if mirrored then side = (side == "left") and "right" or "left" end
    local barX = pad + ((pSize > 0 and side == "left") and (pSize + 8) or 0)
    local barW = W - 2 * pad - (pSize > 0 and (pSize + 8) or 0)
    if pSize > 0 then
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetSize(pSize, pSize)
        if side == "left" then t:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -pad)
        else t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -pad, -pad) end
        if c.portrait == "square" then t:SetTexCoord(0.15, 0.85, 0.15, 0.85) end
        local back = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        back:SetAllPoints(t)
        if c.portrait == "round" then back:SetTexture(CIRCLE) else back:SetTexture(ns.WHITE) end
        back:SetVertexColor(c.colBarBg[1], c.colBarBg[2], c.colBarBg[3], 1)
        w.portrait = t
    end
    -- Kopfzeile
    local top = -pad
    if headOn then
        local hostL = CreateFrame("Frame", nil, f)
        hostL:SetPoint("TOPLEFT", f, "TOPLEFT", barX, top)
        hostL:SetSize(barW, headH)
        w.name = ns.Font(hostL, 13, false, "OUTLINE")
        w.sub = ns.Font(hostL, 11, false, "OUTLINE")
        w.sub:SetTextColor(0.6, 0.62, 0.67)
        if not c.showName then w.name:Hide() end
        if not c.showClass then w.sub:Hide() end
        -- Stufe
        local lv
        if c.levelStyle == "circle" then
            lv = CreateFrame("Frame", nil, hostL)
            lv:SetSize(headH + 2, headH + 2)
            local circ = lv:CreateTexture(nil, "BACKGROUND")
            circ:SetAllPoints(); circ:SetTexture(CIRCLE)
            circ:SetVertexColor(c.colBorder[1], c.colBorder[2], c.colBorder[3], 1)
            lv.text = lv:CreateFontString(nil, "OVERLAY")
            lv.text:SetFont(ns.FONT, math.max(8, math.floor(10 * k)), "")
            lv.text:SetPoint("CENTER", 0, 0)
            w.levelDark = true
        elseif c.levelStyle == "text" then
            lv = CreateFrame("Frame", nil, hostL)
            lv:SetSize(math.ceil(60 * k), headH)
            lv.text = ns.Font(lv, 12, false, "OUTLINE")
            w.levelPrefix = true
        else
            lv = ns.Badge(hostL, math.ceil(24 * k), headH, c.colBarBg, 11)
            lv.text:SetFont(ns.FONT, math.floor(11 * k + 0.5), "")
        end
        if not c.showLevel then lv:Hide() end
        w.level = lv
        local levelOn = c.showLevel
        if c.levelStyle == "text" then
            -- Name auf einer Seite, "Stufe 45" auf der anderen
            if mirrored then
                lv:SetPoint("LEFT", hostL, "LEFT", 0, 0); lv.text:SetPoint("LEFT", 0, 0)
                w.name:SetPoint("RIGHT", hostL, "RIGHT", 0, 0)
                w.sub:SetPoint("LEFT", lv.text, "RIGHT", 6, 0); w.sub:SetPoint("RIGHT", w.name, "LEFT", -6, 0)
                w.sub:SetJustifyH("LEFT")
            else
                w.name:SetPoint("LEFT", hostL, "LEFT", 0, 0)
                lv:SetPoint("RIGHT", hostL, "RIGHT", 0, 0); lv.text:SetPoint("RIGHT", 0, 0)
                w.sub:SetPoint("LEFT", w.name, "RIGHT", 6, 0); w.sub:SetPoint("RIGHT", lv.text, "LEFT", -6, 0)
                w.sub:SetJustifyH("LEFT")
            end
        else
            if mirrored then
                lv:SetPoint("RIGHT", hostL, "RIGHT", 0, 0)
                w.name:SetPoint("RIGHT", levelOn and lv or hostL, levelOn and "LEFT" or "RIGHT", levelOn and -6 or 0, 0)
                w.sub:SetPoint("RIGHT", w.name, "LEFT", -6, 0); w.sub:SetPoint("LEFT", hostL, "LEFT", 0, 0)
                w.sub:SetJustifyH("RIGHT")
            else
                lv:SetPoint("LEFT", hostL, "LEFT", 0, 0)
                w.name:SetPoint("LEFT", levelOn and lv or hostL, levelOn and "RIGHT" or "LEFT", levelOn and 6 or 0, 0)
                w.sub:SetPoint("LEFT", w.name, "RIGHT", 6, 0); w.sub:SetPoint("RIGHT", hostL, "RIGHT", 0, 0)
                w.sub:SetJustifyH("LEFT")
            end
        end
        w.nameMax = barW - math.ceil(70 * k)
        top = top - headH - headGap
    end
    -- Leben
    w.hp = ns.Bar(f, barW, hpH, c.colBarBg)
    w.hp:SetPoint("TOPLEFT", f, "TOPLEFT", barX, top)
    Surface(w.hp, c.texture, hpH, c.segCount, c.colBarBg, barW)
    if c.barBorder then ns.Border(w.hp, 1, 0, 0, 0, 1, 1) end
    if c.hpPos ~= "off" then
        local host = CreateFrame("Frame", nil, w.hp)
        host:SetAllPoints(w.hp); host:SetFrameLevel((w.hp:GetFrameLevel() or 1) + 3)
        w.hpText = ns.Font(host, math.max(8, math.min(14, hpH - 6)), false, "OUTLINE")
        PlaceText(w.hpText, w.hp, c.hpPos)
    end
    w.hpFmt = c.hpFmt
    top = top - hpH
    -- Kraft
    if pwH > 0 then
        w.pw = ns.Bar(f, barW, pwH, c.colBarBg)
        w.pw:SetPoint("TOPLEFT", f, "TOPLEFT", barX, top - gap)
        Surface(w.pw, c.texture, pwH, c.segCount, c.colBarBg, barW)
        if c.barBorder then ns.Border(w.pw, 1, 0, 0, 0, 1, 1) end
        if c.pwPos ~= "off" and pwH >= 8 then
            local host = CreateFrame("Frame", nil, w.pw)
            host:SetAllPoints(w.pw); host:SetFrameLevel((w.pw:GetFrameLevel() or 1) + 3)
            w.pwText = ns.Font(host, math.max(7, math.min(12, pwH - 2)), false, "OUTLINE")
            PlaceText(w.pwText, w.pw, c.pwPos)
        end
        w.pwFmt = c.pwFmt
    end
    Hooks(w, c)
    local H = math.max(2 * pad + headH + headGap + barsH, pSize + 2 * pad)
    f:SetSize(W, H)
    w.width, w.height = W, H
    return w
end

---------------------------------------------------------------------------
-- Gegner-Plakette
---------------------------------------------------------------------------
function C.Plate(parent)
    local c = C.Get()
    local W, H = c.plateW, c.plateH
    local p = { style = "custom" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W + 30, H + 18)
    p.frame = f
    p.hp = ns.Bar(f, W, H, { c.colBarBg[1], c.colBarBg[2], c.colBarBg[3], 0.92 })
    p.hp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 1)
    Surface(p.hp, c.plateTexture, H, math.max(4, math.floor(c.segCount / 2)), c.colBarBg, W)
    if c.plateBorder then ns.Border(p.hp, 1, 0, 0, 0, 1, 1) end
    if c.platePct ~= "off" and H >= 7 then
        local host = CreateFrame("Frame", nil, p.hp)
        host:SetAllPoints(p.hp); host:SetFrameLevel((p.hp:GetFrameLevel() or 1) + 3)
        p.pctText = ns.Font(host, math.max(7, math.min(11, H - 2)), false, "OUTLINE")
        PlaceText(p.pctText, p.hp, c.platePct)
    end
    -- Stufe links neben der Leiste
    if c.levelStyle == "circle" then
        local b = CreateFrame("Frame", nil, f)
        b:SetSize(16, 16)
        b:SetPoint("RIGHT", p.hp, "LEFT", -3, 0)
        local circ = b:CreateTexture(nil, "BACKGROUND"); circ:SetAllPoints(); circ:SetTexture(CIRCLE)
        circ:SetVertexColor(c.colBorder[1], c.colBorder[2], c.colBorder[3], 1)
        p.level = ns.Font(b, 8, false, ""); p.level:SetPoint("CENTER", 0, 0)
        p.levelDark = true
    else
        local b = CreateFrame("Frame", nil, f)
        b:SetSize(22, math.max(11, H + 2))
        b:SetPoint("RIGHT", p.hp, "LEFT", -3, 0)
        if c.levelStyle == "box" then
            local bb = ns.Tex(b, "BACKGROUND", c.colBarBg[1], c.colBarBg[2], c.colBarBg[3], 0.92); bb:SetAllPoints()
            ns.Border(b, 1, 0, 0, 0, 1, 1)
        end
        p.level = ns.Font(b, 9, false, "OUTLINE"); p.level:SetPoint("CENTER", 0, 0)
    end
    p.name = ns.Font(f, 10, false, "OUTLINE")
    p.name:SetPoint("BOTTOM", p.hp, "TOP", 0, 3)
    p.name:SetWidth(W + 20)
    p.name:SetTextColor(c.colName[1], c.colName[2], c.colName[3])
    if c.plateColorCustom then
        p.hpColor = function(unit, r, g, b)
            if ns.IsHostileNPC(unit) then return c.colPlate[1], c.colPlate[2], c.colPlate[3] end
            return r, g, b
        end
    end
    p.highlight = c.colPlateHL
    return p
end

---------------------------------------------------------------------------
-- Erfahrungsleiste
---------------------------------------------------------------------------
function C.XP(parent)
    local c = C.Get()
    local db = ns.DB()
    local W = (db.xpWidth and db.xpWidth > 0) and db.xpWidth or math.max(360, (db.width or 220) * 2)
    local H = c.xpH
    local textH = (c.xpText == "above" or c.xpText == "below") and 18 or 0
    local x = { style = "custom" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, H + textH + 1)
    x.frame = f
    x.rest = ns.Bar(f, W, H, c.colBarBg)
    if c.xpText == "below" then x.rest:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -1)
    else x.rest:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 1) end
    x.rest:SetStatusBarColor(c.colRested[1], c.colRested[2], c.colRested[3])
    x.bar = CreateFrame("StatusBar", nil, x.rest)
    x.bar:SetAllPoints(x.rest)
    x.bar:SetStatusBarTexture(ns.WHITE)
    x.bar:SetStatusBarColor(c.colXp[1], c.colXp[2], c.colXp[3])
    if c.xpBorder then ns.Border(x.rest, 1, 0, 0, 0, 1, 1) end
    Surface(x.bar, c.xpTexture, H, 1, c.colBarBg, W)
    if c.xpTexture == "classic" then pcall(x.rest.SetStatusBarTexture, x.rest, CL_BAR) end
    if c.xpTicks and c.xpTicks >= 2 then
        local host = CreateFrame("Frame", nil, x.bar)
        host:SetAllPoints(x.bar); host:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 2)
        ns.Gaps(host, math.floor(c.xpTicks), 1, { 0.06, 0.06, 0.07 }, W)
    end
    -- Texte: ueber, unter oder in der Leiste (oder aus)
    local host = CreateFrame("Frame", nil, f)
    host:SetAllPoints(f); host:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 4)
    local size = (c.xpText == "inside") and math.max(8, math.min(12, H - 2)) or 11
    x.left = ns.Font(host, size, false, "OUTLINE")
    x.mid = ns.Font(host, size, false, "OUTLINE")
    x.right = ns.Font(host, size, false, "OUTLINE")
    if c.xpText == "above" then
        x.left:SetPoint("BOTTOMLEFT", x.rest, "TOPLEFT", 0, 4)
        x.mid:SetPoint("BOTTOM", x.rest, "TOP", 0, 4)
        x.right:SetPoint("BOTTOMRIGHT", x.rest, "TOPRIGHT", 0, 4)
    elseif c.xpText == "below" then
        x.left:SetPoint("TOPLEFT", x.rest, "BOTTOMLEFT", 0, -4)
        x.mid:SetPoint("TOP", x.rest, "BOTTOM", 0, -4)
        x.right:SetPoint("TOPRIGHT", x.rest, "BOTTOMRIGHT", 0, -4)
    else
        x.left:SetPoint("LEFT", x.rest, "LEFT", 6, 0)
        x.mid:SetPoint("CENTER", x.rest, "CENTER", 0, 0)
        x.right:SetPoint("RIGHT", x.rest, "RIGHT", -6, 0)
        if c.xpText == "off" then x.left:Hide(); x.mid:Hide(); x.right:Hide() end
    end
    x.left:SetTextColor(c.colName[1], c.colName[2], c.colName[3])
    x.mid:SetTextColor(math.min(1, c.colXp[1] + 0.2), math.min(1, c.colXp[2] + 0.2), math.min(1, c.colXp[3] + 0.2))
    x.right:SetTextColor(0.75, 0.77, 0.82)
    x.width, x.height = W, H + textH + 1
    return x
end

ns.Styles.custom = { name = "Eigenes Design", desc = "Dein eigener Look aus dem Baukasten.",
    Unit = C.Unit, Plate = C.Plate, XP = C.XP }

---------------------------------------------------------------------------
-- Teilen: Text-Code
--   LMB1;layout=bars;hpH=20;colHp=0.25,0.75,0.37;...
-- Gelesen wird nur, was im Schema steht, mit Typ- und Grenzpruefung.
---------------------------------------------------------------------------
local function Num(v)
    local s = string.format("%.3f", v)
    s = s:gsub("0+$", ""):gsub("%.$", "")
    return s
end

function C.Export()
    local c = C.Get()
    local keys = {}
    for k in pairs(SCHEMA) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts = { "LMB1" }
    for _, k in ipairs(keys) do
        local def, v = SCHEMA[k], c[k]
        local s
        if def[1] == "num" then s = Num(v)
        elseif def[1] == "bool" then s = v and "1" or "0"
        elseif def[1] == "color" then s = Num(v[1]) .. "," .. Num(v[2]) .. "," .. Num(v[3])
        else s = tostring(v) end
        parts[#parts + 1] = k .. "=" .. s
    end
    return table.concat(parts, ";")
end

-- gibt (true, anzahl) oder (false, fehlertext) zurueck
function C.Import(code)
    if type(code) ~= "string" then return false, L("Kein Code.") end
    code = code:gsub("%s", "")
    if code:sub(1, 5) ~= "LMB1;" then return false, L("Das ist kein Levelmate-Bars-Code.") end
    if #code > 4000 then return false, L("Code ist zu lang.") end
    local new = {}
    local count = 0
    for pair in code:sub(6):gmatch("[^;]+") do
        local k, v = pair:match("^([%a]+)=(.+)$")
        local def = k and SCHEMA[k]
        if def then
            local typ = def[1]
            local val
            if typ == "num" then
                local n = tonumber(v)
                if n and n == n then val = math.max(def[2], math.min(def[3], n)) end
            elseif typ == "bool" then
                if v == "1" then val = true elseif v == "0" then val = false end
            elseif typ == "color" then
                local r, g, b = v:match("^([%d%.]+),([%d%.]+),([%d%.]+)$")
                r, g, b = tonumber(r), tonumber(g), tonumber(b)
                if r and g and b then val = { math.min(1, r), math.min(1, g), math.min(1, b) } end
            elseif typ == "enum" then
                for _, e in ipairs(def[2]) do if e == v then val = v end end
            end
            if val ~= nil then new[k] = val; count = count + 1 end
        end
    end
    if count == 0 then return false, L("Im Code war nichts Brauchbares.") end
    local c = C.Get()
    for k, v in pairs(new) do c[k] = v end
    c.template = nil
    return true, count
end
