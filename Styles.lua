-- Levelmate Bars: die fertigen Designs
--  klar     – Klar & flach
--  segmente – Segmentiert (Bloecke zu je 5 %)
--  ringe    – Ringe ums Portraet
-- Jedes Design baut: Unit (Spieler/Ziel), Plate (Gegner-Plakette), XP (Erfahrungsleiste).
-- Alle teilen dieselbe Aktualisierung (UpdateUnit/UpdatePlate/UpdateXP) – ein Design legt
-- nur fest, welche Teile es gibt und wo sie sitzen.
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L

local S = {}
ns.Styles = S
ns.STYLE_ORDER = { "klar", "segmente", "ringe", "gold", "klassisch" }

local BG_KLAR = { 0.086, 0.094, 0.114 }   -- #16181d
local BG_SEG  = { 0.063, 0.075, 0.090 }   -- #101317
local TRACK   = { 0.15, 0.165, 0.19 }
local G_NAME  = { 0.937, 0.902, 0.824 }

-- Luecken ueber eine Leiste legen -> Segmente (ohne zu rechnen: geheim-sicher)
local function Gaps(bar, n, gapW, color, width)
    bar.gaps = bar.gaps or {}
    for i = 1, n - 1 do
        local g = bar.gaps[i] or bar:CreateTexture(nil, "OVERLAY")
        g:SetTexture(ns.WHITE)
        g:SetVertexColor(color[1], color[2], color[3], 1)
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", bar, "TOPLEFT", width * i / n - gapW / 2, 0)
        g:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", width * i / n - gapW / 2, 0)
        g:SetWidth(gapW)
        bar.gaps[i] = g
    end
end

-- Kreis aus kleinen Leisten: jede deckt einen festen Abschnitt ab (z. B. 0–2,5 %).
-- Mit dem (evtl. geheimen) Prozentwert gefuellt -> Ring ohne Rechnen.
-- Ring aus vielen kleinen, runden, ueberlappenden Leisten -> wirkt wie ein glatter Kreis
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local MEDIA = "Interface\\AddOns\\LevelmateBars\\Media\\"
local DOT = MEDIA .. "Dot"
local function Ring(parent, cx, cy, radius, n, size)
    local dots = {}
    for i = 1, n do
        local a = math.rad(90 - (i - 0.5) * 360 / n)
        local d = CreateFrame("StatusBar", nil, parent)
        d:SetSize(size, size)
        d:SetStatusBarTexture(DOT)
        d:SetMinMaxValues(0, 1)
        d:SetValue(0)
        d:SetPoint("CENTER", parent, "TOPLEFT", cx + radius * math.cos(a), -cy + radius * math.sin(a))
        d.lo, d.hi = (i - 1) / n, i / n
        dots[i] = d
    end
    return dots
end
local function SetRing(dots, val, scale, r, g, b)
    for _, d in ipairs(dots) do
        d:SetStatusBarColor(r, g, b)
        if val == nil then
            pcall(d.SetMinMaxValues, d, 0, 1); pcall(d.SetValue, d, 0)
        else
            -- skala kann geheim sein (dann geht kein Rechnen): Punkt leer lassen
            local ok = pcall(function() d:SetMinMaxValues(d.lo * scale, d.hi * scale) end)
            if ok then pcall(d.SetValue, d, val)
            else pcall(d.SetMinMaxValues, d, 0, 1); pcall(d.SetValue, d, 0) end
        end
    end
end

-- Stufen-Abzeichen (Kasten mit Zahl)
local function Badge(parent, w, h, bg, fontSize)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.bg = ns.Tex(f, "BACKGROUND", bg[1], bg[2], bg[3], 1)
    f.bg:SetAllPoints()
    f.text = ns.Font(f, fontSize or 11, false, "")
    f.text:SetPoint("CENTER", 0, 0)
    return f
end

---------------------------------------------------------------------------
-- Gemeinsame Aktualisierung
---------------------------------------------------------------------------
function ns.UpdateUnit(w, unit)
    if not w or not unit then return end
    local db = ns.DB()
    -- eigene Rahmen (Spieler und Begleiter) nutzen deine Lebensfarbe, nur das Ziel die Gesinnung
    local isPlayer = (w.kind ~= "target")
    -- Name
    if w.name then
        if db.showName then
            local ok, n = pcall(UnitName, unit)
            ns.SafeText(w.name, ok and n or nil, "")
            if w.upper and ok and n and not ns.Secret(n) then w.name:SetText(string.upper(n)) end
        else
            w.name:SetText("")
        end
    end
    -- zu lange Namen kuerzen (Breite nur setzen, wenn der Text wirklich zu breit ist)
    if w.nameMax and w.name then
        pcall(function()
            w.name:SetWidth(0)
            local tw = w.name.GetUnboundedStringWidth and w.name:GetUnboundedStringWidth() or w.name:GetStringWidth()
            if tw and tw > w.nameMax then w.name:SetWidth(w.nameMax) end
        end)
    end
    if w.nameColor and w.name then
        local r, g, b
        if w.nameClass and ns.Plain(UnitIsPlayer, unit) then r, g, b = ns.ClassColor(unit) end
        if not r then r, g, b = w.nameColor[1], w.nameColor[2], w.nameColor[3] end
        w.name:SetTextColor(r, g, b)
    end
    if w.goldName and w.name then
        if isPlayer then w.name:SetTextColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3]) else w.name:SetTextColor(G_NAME[1], G_NAME[2], G_NAME[3]) end
    end
    -- Stufe
    if w.level then
        local txt, r, g, b = ns.LevelText(unit)
        if db.showLevel then
            w.level.text:SetText(((w.style == "gold" or w.levelPrefix) and txt ~= "") and string.format(L("Stufe %s"), txt) or txt)
            if w.levelDark then w.level.text:SetTextColor(0.1, 0.08, 0.02) else w.level.text:SetTextColor(r, g, b) end
            w.level:Show()
        else
            w.level:Hide()
        end
    end
    if w.sub then
        -- Klassenname bei Spielern abschaltbar; "Elite"/"Selten" bei NPCs bleibt
        if not db.showClass and ns.Plain(UnitIsPlayer, unit) then w.sub:SetText("")
        else w.sub:SetText(ns.Subtitle(unit)) end
    end
    -- Leben
    local hr, hg, hb = ns.HealthColor(unit, isPlayer)
    if w.hpColor then hr, hg, hb = w.hpColor(unit, w.kind, hr, hg, hb) end
    local val, scale, cur, max, secret = ns.Health(unit)
    if w.hp then
        w.hp:SetStatusBarColor(hr, hg, hb)
        ns.SetBar(w.hp, val, scale)
    end
    if w.hpDots then SetRing(w.hpDots, val, scale, hr, hg, hb) end
    local dead = ns.DeadText(unit)
    if w.hpText then
        if dead then w.hpText:SetText(dead)
        else ns.SetAmountText(w.hpText, w.hpFmt or db.text, val, scale, cur, max, secret) end
        if w.hpTextColored then w.hpText:SetTextColor(math.min(1, hr + 0.3), math.min(1, hg + 0.3), math.min(1, hb + 0.3)) end
    end
    -- Kraft (Mana/Wut/Energie)
    local pr, pg, pb = ns.PowerColor(unit)
    if w.pwColor then pr, pg, pb = w.pwColor(unit, w.kind, pr, pg, pb) end
    local pval, pscale, pcur, pmax, psecret = ns.Power(unit)
    local hasPower = pval ~= nil and not (pmax ~= nil and not ns.Secret(pmax) and pmax == 0)
    if w.pw then
        w.pw:SetStatusBarColor(pr, pg, pb)
        ns.SetBar(w.pw, hasPower and pval or nil, pscale)
        -- beim Ziel nur zeigen, wenn es wirklich Mana/Wut/Energie hat (geheim = unbekannt -> aus)
        if isPlayer or (hasPower and not psecret) then w.pw:Show() else w.pw:Hide() end
    end
    if w.pwDots then SetRing(w.pwDots, hasPower and pval or nil, pscale, pr, pg, pb) end
    if w.pwText then
        -- geheime Kraftwerte (fremde Einheiten) zeigen oft nur "0 / 0": dann lieber nichts
        if hasPower and not dead and (not psecret or w.kind ~= "target") then
            ns.SetAmountText(w.pwText, w.pwFmt or (db.text == "none" and "none" or (db.text == "percent" and "percent" or "value")), pval, pscale, pcur, pmax, psecret)
        else
            w.pwText:SetText("")
        end
        if w.pwTextColored then w.pwText:SetTextColor(math.min(1, pr + 0.35), math.min(1, pg + 0.35), math.min(1, pb + 0.35)) end
    end
    if w.pctText then
        if dead then w.pctText:SetText("")
        else ns.SetAmountText(w.pctText, "percent", val, scale, cur, max, secret) end
    end
    if w.pwPctText then
        if hasPower and not dead and (not psecret or w.kind ~= "target") then ns.SetAmountText(w.pwPctText, "percent", pval, pscale, pcur, pmax, psecret)
        else w.pwPctText:SetText("") end
    end
    if w.afterUpdate then pcall(w.afterUpdate, unit) end
    -- Portraet (vom Spiel schon rund)
    if w.portrait then
        pcall(SetPortraitTexture, w.portrait, unit)
    end
end

---------------------------------------------------------------------------
-- 1) Klar & flach
---------------------------------------------------------------------------
S.klar = { name = "Klar & flach", desc = "Schlicht und modern, Werte gut lesbar." }

function S.klar.Unit(parent, kind)
    local db = ns.DB()
    local W = db.width or 220
    local k = ns.FS()
    local target = (kind == "target")
    local w = { kind = kind, style = "klar" }
    local f = CreateFrame("Frame", nil, parent)
    w.frame = f
    local headH = math.ceil(16 * k)
    local hpH = math.max(20, math.ceil(13 * k + 6))
    local pwH = math.max(13, math.ceil(10 * k + 3))
    -- Kopfzeile: Stufe, Name, Klasse (Klasse wird gekuerzt, wenn kein Platz)
    w.level = Badge(f, math.ceil(24 * k), headH, { 0.165, 0.18, 0.21 }, 11)
    w.level.text:SetFont(ns.FONT, math.floor(11 * k + 0.5), "")
    w.name = ns.Font(f, 13, false, "OUTLINE")
    w.sub = ns.Font(f, 11, false, "OUTLINE")
    w.sub:SetTextColor(0.55, 0.58, 0.63)
    w.nameMax = W - math.ceil(24 * k) - 10
    if target then
        w.level:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        w.name:SetPoint("RIGHT", w.level, "LEFT", -6, 0)
        w.sub:SetPoint("RIGHT", w.name, "LEFT", -6, 0)
        w.sub:SetPoint("LEFT", f, "LEFT", 0, 0)
        w.sub:SetJustifyH("RIGHT")
    else
        w.level:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        w.name:SetPoint("LEFT", w.level, "RIGHT", 6, 0)
        w.sub:SetPoint("LEFT", w.name, "RIGHT", 6, 0)
        w.sub:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        w.sub:SetJustifyH("LEFT")
    end
    -- Leben
    w.hp = ns.Bar(f, W, hpH, TRACK)
    w.hp:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(headH + 6))
    w.hpText = ns.Font(w.hp, 12, false, "OUTLINE")
    if target then w.hpText:SetPoint("LEFT", w.hp, "LEFT", 8, 0) else w.hpText:SetPoint("RIGHT", w.hp, "RIGHT", -8, 0) end
    -- Kraft
    w.pw = ns.Bar(f, W, pwH, TRACK)
    w.pw:SetPoint("TOPLEFT", w.hp, "BOTTOMLEFT", 0, -4)
    w.pwText = ns.Font(w.pw, 10, false, "OUTLINE")
    if target then w.pwText:SetPoint("LEFT", w.pw, "LEFT", 6, 0) else w.pwText:SetPoint("RIGHT", w.pw, "RIGHT", -6, 0) end
    local H = headH + 6 + hpH + 4 + pwH
    f:SetSize(W, H)
    w.width, w.height = W, H
    return w
end

function S.klar.Plate(parent)
    local p = { style = "klar" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(136, 26)
    p.frame = f
    -- Leiste mit schwarzem Rand und feinem Lichtstreifen oben
    p.hp = ns.Bar(f, 112, 11, { 0.08, 0.085, 0.10, 0.92 })
    p.hp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 1)
    ns.Border(p.hp, 1, 0, 0, 0, 1, 1)
    local hi = ns.Tex(p.hp, "OVERLAY", 1, 1, 1, 0.18)
    hi:SetPoint("TOPLEFT"); hi:SetPoint("TOPRIGHT"); hi:SetHeight(1)
    local lo = ns.Tex(p.hp, "OVERLAY", 0, 0, 0, 0.22)
    lo:SetPoint("BOTTOMLEFT"); lo:SetPoint("BOTTOMRIGHT"); lo:SetHeight(4)
    p.pctText = ns.Font(p.hp, 8, false, "OUTLINE")
    p.pctText:SetPoint("RIGHT", p.hp, "RIGHT", -3, 0)
    -- Stufe als kleines Kaestchen links neben der Leiste
    local badge = CreateFrame("Frame", nil, f)
    badge:SetSize(22, 13)
    badge:SetPoint("RIGHT", p.hp, "LEFT", -3, 0)
    local bb = ns.Tex(badge, "BACKGROUND", 0.08, 0.085, 0.10, 0.92)
    bb:SetAllPoints()
    ns.Border(badge, 1, 0, 0, 0, 1, 1)
    p.level = ns.Font(badge, 9, false, "OUTLINE")
    p.level:SetPoint("CENTER", 0, 0)
    -- Name einzeilig ueber der Leiste
    p.name = ns.Font(f, 10, false, "OUTLINE")
    p.name:SetPoint("BOTTOM", p.hp, "TOP", 0, 3)
    p.name:SetWidth(130)
    return p
end

function S.klar.XP(parent)
    local db = ns.DB()
    local W = (db.xpWidth and db.xpWidth > 0) and db.xpWidth or math.max(360, (db.width or 220) * 2)
    local x = { style = "klar" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, 22)
    x.frame = f
    x.rest = ns.Bar(f, W, 6, TRACK)
    x.rest:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    x.rest:SetStatusBarColor(0.20, 0.27, 0.43)
    x.bar = CreateFrame("StatusBar", nil, x.rest)
    x.bar:SetAllPoints(x.rest)
    x.bar:SetStatusBarTexture(ns.WHITE)
    x.bar:SetStatusBarColor(0.61, 0.42, 1.0)
    x.left = ns.Font(f, 11, false, "OUTLINE"); x.left:SetPoint("BOTTOMLEFT", x.rest, "TOPLEFT", 0, 4)
    x.mid = ns.Font(f, 11, false, "OUTLINE"); x.mid:SetPoint("BOTTOM", x.rest, "TOP", 0, 4); x.mid:SetTextColor(0.48, 0.65, 1)
    x.right = ns.Font(f, 11, false, "OUTLINE"); x.right:SetPoint("BOTTOMRIGHT", x.rest, "TOPRIGHT", 0, 4)
    x.left:SetTextColor(0.6, 0.63, 0.68); x.right:SetTextColor(0.6, 0.63, 0.68)
    x.width, x.height = W, 22
    return x
end

---------------------------------------------------------------------------
-- 2) Segmentiert
---------------------------------------------------------------------------
S.segmente = { name = "Segmentiert", desc = "Feine Unterteilung alle 10 % – Werte auf einen Blick schätzen." }

local SEG_LINE = { 0.02, 0.025, 0.03 }
-- Leiste im Segment-Stil: Verlauf (oben heller), feine dunkle Striche, schwarzer Rand
local function SegBar(parent, w, h, n)
    local bar = ns.Bar(parent, w, h, { 0.07, 0.08, 0.09 })
    local top = ns.Tex(bar, "OVERLAY", 1, 1, 1, 0.20)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(math.max(1, math.floor(h * 0.42)))
    local bot = ns.Tex(bar, "OVERLAY", 0, 0, 0, 0.22)
    bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(math.max(1, math.floor(h * 0.30)))
    if n and n > 1 then
        local host = CreateFrame("Frame", nil, bar)
        host:SetAllPoints(bar)
        host:SetFrameLevel((bar:GetFrameLevel() or 1) + 1)
        Gaps(host, n, 1, SEG_LINE, w)
    end
    ns.Border(bar, 1, 0, 0, 0, 1, 1)
    return bar
end
ns.SegBar = SegBar

function S.segmente.Unit(parent, kind)
    local db = ns.DB()
    local W = db.width or 220
    local k = ns.FS()
    local target = (kind == "target")
    local w = { kind = kind, style = "segmente" }
    local f = CreateFrame("Frame", nil, parent)
    w.frame = f
    local headH = math.ceil(15 * k)
    local hpH = math.max(16, math.ceil(12 * k + 5))
    local pwH = math.max(6, math.ceil(4 * k + 2))
    local gap = 2
    local box = hpH + gap + pwH + 2            -- Stufen-Kaestchen so hoch wie beide Leisten
    local barW = W - box - 4
    w.nameMax = W - math.ceil(70 * k)
    -- Kopfzeile: Name, auf der anderen Seite die Klasse
    w.name = ns.Font(f, 12, true, "OUTLINE")
    w.sub = ns.Font(f, 11, true, "OUTLINE")
    w.sub:SetTextColor(0.55, 0.58, 0.62)
    if target then
        w.name:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        w.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        w.sub:SetPoint("RIGHT", w.name, "LEFT", -8, 0)
        w.sub:SetJustifyH("LEFT")
    else
        w.name:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        w.sub:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        w.sub:SetPoint("LEFT", w.name, "RIGHT", 8, 0)
        w.sub:SetJustifyH("RIGHT")
    end
    -- Stufe im dunklen Kaestchen neben den Leisten
    w.level = Badge(f, box, box, { 0.07, 0.08, 0.09 }, 12)
    ns.Border(w.level, 1, 0, 0, 0, 1, 1)
    local hl = ns.Tex(w.level, "BORDER", 1, 1, 1, 0.06)
    hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("TOPRIGHT", -1, -1); hl:SetHeight(math.floor(box / 2))
    w.level.text:SetFont(ns.FONT_NARROW, math.floor(13 * k + 0.5), "OUTLINE")
    if target then w.level:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -(headH + 4))
    else w.level:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(headH + 4)) end
    -- Leben
    w.hp = SegBar(f, barW, hpH, 10)
    if target then w.hp:SetPoint("TOPRIGHT", w.level, "TOPLEFT", -4, -1)
    else w.hp:SetPoint("TOPLEFT", w.level, "TOPRIGHT", 4, -1) end
    local tl = CreateFrame("Frame", nil, w.hp)
    tl:SetAllPoints(w.hp); tl:SetFrameLevel((w.hp:GetFrameLevel() or 1) + 3)
    w.hpText = ns.Font(tl, 11, true, "OUTLINE")
    w.hpText:SetPoint("RIGHT", w.hp, "RIGHT", -4, 0)
    -- Kraft (schmal, ohne Striche)
    w.pw = SegBar(f, barW, pwH, nil)
    w.pw:SetPoint("TOPLEFT", w.hp, "BOTTOMLEFT", 0, -gap)
    local H = headH + 4 + box
    f:SetSize(W, H)
    w.width, w.height = W, H
    return w
end

function S.segmente.Plate(parent)
    local p = { style = "segmente" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(124, 28)
    p.frame = f
    local box = 15
    local badge = CreateFrame("Frame", nil, f)
    badge:SetSize(box, box)
    badge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    ns.Tex(badge, "BACKGROUND", 0.07, 0.08, 0.09, 1):SetAllPoints()
    ns.Border(badge, 1, 0, 0, 0, 1, 1)
    p.level = ns.Font(badge, 9, true, "OUTLINE")
    p.level:SetPoint("CENTER", 0, 0)
    p.hp = SegBar(f, 124 - box - 3, box - 2, 10)
    p.hp:SetPoint("LEFT", badge, "RIGHT", 3, 0)
    local tl = CreateFrame("Frame", nil, p.hp)
    tl:SetAllPoints(p.hp); tl:SetFrameLevel((p.hp:GetFrameLevel() or 1) + 3)
    p.pctText = ns.Font(tl, 8, true, "OUTLINE")
    p.pctText:SetPoint("RIGHT", p.hp, "RIGHT", -3, 0)
    p.name = ns.Font(f, 10, true, "OUTLINE")
    p.name:SetPoint("BOTTOM", p.hp, "TOP", 0, 3)
    p.name:SetWidth(124)
    return p
end

function S.segmente.XP(parent)
    local db = ns.DB()
    local W = (db.xpWidth and db.xpWidth > 0) and db.xpWidth or math.max(360, (db.width or 220) * 2)
    local x = { style = "segmente" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, 22)
    x.frame = f
    x.rest = ns.Bar(f, W, 6, { 0.11, 0.13, 0.16 })
    x.rest:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    x.rest:SetStatusBarColor(0.20, 0.25, 0.42)
    x.bar = CreateFrame("StatusBar", nil, x.rest)
    x.bar:SetAllPoints(x.rest)
    x.bar:SetStatusBarTexture(ns.WHITE)
    x.bar:SetStatusBarColor(0.63, 0.48, 1.0)
    local gapHost = CreateFrame("Frame", nil, x.bar)
    gapHost:SetAllPoints(x.bar)
    gapHost:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 2)
    Gaps(gapHost, 20, 2, BG_SEG, W)
    x.left = ns.Font(f, 10, true, "OUTLINE"); x.left:SetPoint("TOPLEFT", x.rest, "BOTTOMLEFT", 0, -4)
    x.mid = ns.Font(f, 10, true, "OUTLINE"); x.mid:SetPoint("TOP", x.rest, "BOTTOM", 0, -4); x.mid:SetTextColor(0.37, 0.70, 1)
    x.right = ns.Font(f, 10, true, "OUTLINE"); x.right:SetPoint("TOPRIGHT", x.rest, "BOTTOMRIGHT", 0, -4)
    x.left:SetTextColor(0.49, 0.54, 0.58); x.right:SetTextColor(0.49, 0.54, 0.58)
    x.upper = true
    x.width, x.height = W, 22
    return x
end

---------------------------------------------------------------------------
-- 3) Ringe ums Portraet
---------------------------------------------------------------------------
S.ringe = { name = "Ringe", desc = "Leben und Mana als Ringe ums Porträt." }

local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function RoundPortrait(f, size, x, y)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("CENTER", f, "TOPLEFT", x, -y)
    -- Portraets vom Spiel sind schon rund; Klassen-Symbole auch -> keine Maske noetig
    local back = f:CreateTexture(nil, "BACKGROUND")
    back:SetSize(size, size); back:SetPoint("CENTER", t, "CENTER")
    pcall(back.SetTexture, back, MASK)
    back:SetVertexColor(0.17, 0.15, 0.19, 1)
    return t
end

function S.ringe.Unit(parent, kind)
    local target = (kind == "target")
    local w = { kind = kind, style = "ringe", hpTextColored = true, pwTextColored = true, levelDark = true }
    local P = 132           -- Portraet-Bereich
    local TW = 150          -- Textspalte
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(P + 12 + TW, P)
    w.frame = f
    local ring = CreateFrame("Frame", nil, f)
    ring:SetSize(P, P)
    if target then ring:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) else ring:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0) end
    -- dunkle Scheibe hinter den Ringen fuer Kontrast
    local disc = ring:CreateTexture(nil, "BACKGROUND", nil, -8)
    disc:SetSize(P, P)
    disc:SetPoint("CENTER", ring, "TOPLEFT", P / 2, -P / 2)
    disc:SetTexture(CIRCLE)
    disc:SetVertexColor(0.04, 0.045, 0.055, 0.75)
    -- glatte Spur (dunkle Ringe) aus einer eigenen, kantengeglaetteten Grafik
    local track = ring:CreateTexture(nil, "BACKGROUND", nil, -6)
    track:SetSize(P, P)
    track:SetPoint("CENTER", ring, "TOPLEFT", P / 2, -P / 2)
    track:SetTexture(MEDIA .. "RingTrack")
    track:SetVertexColor(0.11, 0.12, 0.14, 1)
    w.portrait = RoundPortrait(ring, 84, P / 2, P / 2)
    -- viele weiche, stark ueberlappende Punkte = durchgehende Fuellung
    w.hpDots = Ring(ring, P / 2, P / 2, 58, 200, 8)
    w.pwDots = Ring(ring, P / 2, P / 2, 48, 160, 6)
    -- feine Kanten oben drauf: schneiden die Fuellung sauber rund ab
    local rimHost = CreateFrame("Frame", nil, ring)
    rimHost:SetAllPoints(ring)
    rimHost:SetFrameLevel((ring:GetFrameLevel() or 1) + 4)
    local rims = rimHost:CreateTexture(nil, "OVERLAY")
    rims:SetSize(P, P)
    rims:SetPoint("CENTER", ring, "TOPLEFT", P / 2, -P / 2)
    rims:SetTexture(MEDIA .. "RingRims")
    rims:SetVertexColor(0.04, 0.045, 0.055, 1)
    -- rundes goldenes Stufen-Abzeichen
    local lv = CreateFrame("Frame", nil, ring)
    lv:SetSize(28, 28)
    lv:SetPoint("CENTER", ring, "BOTTOM", 0, 10)
    lv:SetFrameLevel((ring:GetFrameLevel() or 1) + 10)
    local edge = lv:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(); edge:SetTexture(CIRCLE); edge:SetVertexColor(0.05, 0.05, 0.06, 1)
    local fill = lv:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetTexture(CIRCLE); fill:SetVertexColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3], 1)
    lv.text = lv:CreateFontString(nil, "OVERLAY")
    lv.text:SetFont(ns.FONT, 11, "")
    lv.text:SetPoint("CENTER", 0, 0)
    w.level = lv
    -- Textspalte
    local col = CreateFrame("Frame", nil, f)
    col:SetSize(TW, P)
    if target then col:SetPoint("TOPRIGHT", ring, "TOPLEFT", -12, 0) else col:SetPoint("TOPLEFT", ring, "TOPRIGHT", 12, 0) end
    local just = target and "RIGHT" or "LEFT"
    local anchor = target and "TOPRIGHT" or "TOPLEFT"
    w.name = ns.Font(col, 15, false, "OUTLINE"); w.name:SetPoint(anchor, col, anchor, 0, -34)
    w.sub = ns.Font(col, 11, false, "OUTLINE"); w.sub:SetPoint(anchor, w.name, target and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -4)
    w.sub:SetTextColor(0.55, 0.54, 0.6)
    w.hpText = ns.Font(col, 12, false, "OUTLINE"); w.hpText:SetPoint(anchor, w.sub, target and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -6)
    w.pwText = ns.Font(col, 12, false, "OUTLINE"); w.pwText:SetPoint(anchor, w.hpText, target and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, -3)
    for _, fs in ipairs({ w.name, w.sub, w.hpText, w.pwText }) do fs:SetJustifyH(just); fs:SetWidth(TW) end
    w.width, w.height = P + 12 + TW, P
    return w
end

function S.ringe.Plate(parent)
    local p = { style = "ringe" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(124, 24)
    p.frame = f
    -- rundes Stufen-Abzeichen links
    local badge = CreateFrame("Frame", nil, f)
    badge:SetSize(16, 16)
    badge:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, -4)
    badge:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
    local circ = badge:CreateTexture(nil, "BACKGROUND")
    circ:SetAllPoints(); pcall(circ.SetTexture, circ, MASK)
    circ:SetVertexColor(0.95, 0.76, 0.31, 1)
    p.level = ns.Font(badge, 9, false, "")
    p.level:SetPoint("CENTER", 0, 0)
    p.levelDark = true
    p.hp = ns.Bar(f, 106, 8, { 0.10, 0.11, 0.13, 0.9 })
    p.hp:SetPoint("BOTTOMLEFT", badge, "BOTTOMRIGHT", 4, 4)
    p.name = ns.Font(f, 10, false, "OUTLINE")
    p.name:SetPoint("BOTTOMLEFT", p.hp, "TOPLEFT", 0, 3)
    p.name:SetPoint("BOTTOMRIGHT", p.hp, "TOPRIGHT", 0, 3)
    p.name:SetJustifyH("LEFT")
    return p
end

function S.ringe.XP(parent)
    local x = S.klar.XP(parent)
    x.style = "ringe"
    x.rest:SetHeight(4)
    return x
end


---------------------------------------------------------------------------
-- 4) Levelmate-Gold
---------------------------------------------------------------------------
S.gold = { name = "Levelmate-Gold", desc = "Edler Rahmen im Levelmate-Gold, Leisten mit Tiefe." }

local G_PANEL = { 0.114, 0.102, 0.082 }   -- #1d1a15
local G_DARK  = { 0.051, 0.047, 0.039 }   -- #0d0c0a
local G_EDGE  = { 0.353, 0.290, 0.149 }   -- #5a4a26
local G_TEXT  = { 0.937, 0.902, 0.824 }   -- #efe6d2
local G_SOFT  = { 0.796, 0.725, 0.561 }   -- #cbb98f

-- Leiste mit dunklem Grund, feinem Rand und Licht/Schatten (wirkt plastisch)
local function DeepBar(parent, w, h, edge)
    local b = ns.Bar(parent, w, h, G_DARK)
    local e = edge or { 0.29, 0.243, 0.133 }
    b.edge = ns.Border(b, 1, e[1], e[2], e[3], 1, 1)
    local hi = ns.Tex(b, "OVERLAY", 1, 1, 1, 0.16)
    hi:SetPoint("TOPLEFT"); hi:SetPoint("TOPRIGHT"); hi:SetHeight(1)
    local lo = ns.Tex(b, "OVERLAY", 0, 0, 0, 0.28)
    lo:SetPoint("BOTTOMLEFT"); lo:SetPoint("BOTTOMRIGHT"); lo:SetHeight(math.max(2, math.floor(h * 0.35)))
    return b
end

local function GoldPanel(f, borderColor)
    local bg = ns.Tex(f, "BACKGROUND", G_PANEL[1], G_PANEL[2], G_PANEL[3], ns.DB().panelAlpha or 0.2)
    bg:SetAllPoints()
    local c = borderColor or ns.GOLD
    ns.Border(f, 1, c[1], c[2], c[3], 1)
    ns.Border(f, 1, G_EDGE[1], G_EDGE[2], G_EDGE[3], 1, -3)
end

function S.gold.Unit(parent, kind)
    local db = ns.DB()
    local W = db.width or 220
    local k = ns.FS()
    local target = (kind == "target")
    local w = { kind = kind, style = "gold" }
    local f = CreateFrame("Frame", nil, parent)
    w.frame = f
    GoldPanel(f, target and { 0.54, 0.23, 0.17 } or nil)
    local inner = W - 24
    local headH = math.ceil(16 * k)
    local hpH = math.max(16, math.ceil(11 * k + 5))
    local pwH = math.max(9, math.ceil(6 * k + 3))
    -- Kopfzeile: Name, Stufe auf der anderen Seite, Klasse dazwischen (gekuerzt)
    w.name = ns.Font(f, 14, false, "OUTLINE")
    w.level = CreateFrame("Frame", nil, f)
    w.level:SetSize(math.ceil(60 * k), headH)
    w.level.text = ns.Font(w.level, 12, false, "OUTLINE")
    w.sub = ns.Font(f, 11, false, "OUTLINE")
    w.sub:SetTextColor(0.88, 0.55, 0.44)
    if target then
        w.level:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
        w.level.text:SetPoint("LEFT", 0, 0)
        w.sub:SetPoint("LEFT", w.level.text, "RIGHT", 6, 0)
        w.sub:SetJustifyH("LEFT")
        -- Name fuellt den Rest bis zum rechten Rand und wird notfalls gekuerzt
        w.name:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -10)
        w.name:SetPoint("LEFT", w.sub, "RIGHT", 8, 0)
        w.name:SetJustifyH("RIGHT")
    else
        w.name:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
        w.nameMax = inner - math.ceil(64 * k)
        w.level:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -10)
        w.level.text:SetPoint("RIGHT", 0, 0)
        w.sub:SetPoint("LEFT", w.name, "RIGHT", 8, 0)
        w.sub:SetPoint("RIGHT", w.level.text, "LEFT", -8, 0)
        w.sub:SetJustifyH("LEFT")
        w.sub:SetTextColor(G_SOFT[1], G_SOFT[2], G_SOFT[3])
    end
    w.goldName = true
    -- Leben
    w.hp = DeepBar(f, inner, hpH)
    w.hp:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -(10 + headH + 6))
    w.hpText = ns.Font(w.hp, 11, false, "OUTLINE")
    w.hpText:SetPoint("CENTER", w.hp, "CENTER", 0, 0)
    -- Kraft
    w.pw = DeepBar(f, inner, pwH)
    w.pw:SetPoint("TOPLEFT", w.hp, "BOTTOMLEFT", 0, -5)
    local H = 10 + headH + 6 + hpH + 5 + pwH + 11
    f:SetSize(W, H)
    w.width, w.height = W, H
    return w
end

function S.gold.Plate(parent)
    local p = { style = "gold" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(112, 24)
    p.frame = f
    p.hp = DeepBar(f, 110, 10, G_EDGE)
    p.hp:SetPoint("BOTTOM", f, "BOTTOM", 0, 1)
    p.name = ns.Font(f, 10, false, "OUTLINE")
    p.name:SetPoint("BOTTOMLEFT", p.hp, "TOPLEFT", 0, 4)
    p.name:SetPoint("BOTTOMRIGHT", p.hp, "TOPRIGHT", -22, 4)
    p.name:SetJustifyH("LEFT")
    p.name:SetTextColor(G_TEXT[1], G_TEXT[2], G_TEXT[3])
    p.level = ns.Font(f, 10, false, "OUTLINE")
    p.level:SetPoint("BOTTOMRIGHT", p.hp, "TOPRIGHT", 0, 4)
    return p
end

function S.gold.XP(parent)
    local db = ns.DB()
    local W = (db.xpWidth and db.xpWidth > 0) and db.xpWidth or math.max(360, (db.width or 220) * 2)
    local x = { style = "gold" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, 30)
    x.frame = f
    x.rest = DeepBar(f, W, 12, G_EDGE)
    x.rest:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 1)
    x.rest:SetStatusBarColor(0.23, 0.20, 0.125)
    x.bar = CreateFrame("StatusBar", nil, x.rest)
    x.bar:SetAllPoints(x.rest)
    x.bar:SetStatusBarTexture(ns.WHITE)
    x.bar:SetStatusBarColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3])
    local ticks = CreateFrame("Frame", nil, x.bar)
    ticks:SetAllPoints(x.bar)
    ticks:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 2)
    Gaps(ticks, 10, 1, { 0.08, 0.07, 0.06 }, W)
    x.left = ns.Font(f, 11, false, "OUTLINE"); x.left:SetPoint("BOTTOMLEFT", x.rest, "TOPLEFT", 0, 5)
    x.left:SetTextColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3])
    x.mid = ns.Font(f, 11, false, "OUTLINE"); x.mid:SetPoint("BOTTOM", x.rest, "TOP", 0, 5)
    x.mid:SetTextColor(G_SOFT[1], G_SOFT[2], G_SOFT[3])
    x.right = ns.Font(f, 11, false, "OUTLINE"); x.right:SetPoint("BOTTOMRIGHT", x.rest, "TOPRIGHT", 0, 5)
    x.right:SetTextColor(G_SOFT[1], G_SOFT[2], G_SOFT[3])
    x.width, x.height = W, 30
    return x
end


---------------------------------------------------------------------------
-- 5) Klassisch – angelehnt an die alten WoW-Rahmen, etwas aufgeraeumt
---------------------------------------------------------------------------
S.klassisch = { name = "Klassisch", desc = "Wie die alten WoW-Rahmen – rundes Porträt, Silberrand, aufgeräumt." }

local CL_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local CL_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local CL_SILVER = { 0.78, 0.78, 0.82 }

local function ClassicBar(parent, w, h)
    local b = ns.Bar(parent, w, h, { 0.06, 0.06, 0.07, 0.9 })
    pcall(b.SetStatusBarTexture, b, CL_BAR)
    return b
end

-- Rand je nach Gegner: Elite gold, Selten silber-blau, sonst silber
local function ClassicEdge(unit)
    local c = ns.Plain(UnitClassification, unit)
    if c == "elite" or c == "worldboss" then return ns.GOLD end
    if c == "rare" or c == "rareelite" then return { 0.65, 0.80, 1.0 } end
    return CL_SILVER
end

function S.klassisch.Unit(parent, kind)
    local db = ns.DB()
    local target = (kind == "target")
    local k = ns.FS()
    local w = { kind = kind, style = "klassisch" }
    local P = 60                                     -- Portraet
    local BW = db.width or 220                       -- Breite des Leistenteils
    local W = BW + P / 2 + 12
    local H = 74
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, H)
    w.frame = f
    -- Tafel mit klassischem Tooltip-Rand
    local panel = CreateFrame("Frame", nil, f, "BackdropTemplate")
    panel:SetSize(W - P / 2, 58)
    if target then panel:SetPoint("LEFT", f, "LEFT", 0, 0) else panel:SetPoint("RIGHT", f, "RIGHT", 0, 0) end
    if panel.SetBackdrop then
        panel:SetBackdrop(CL_BACKDROP)
        panel:SetBackdropColor(0.04, 0.04, 0.06, db.classicAlpha or 0.88)
        panel:SetBackdropBorderColor(CL_SILVER[1], CL_SILVER[2], CL_SILVER[3], 1)
    end
    -- rundes Portraet mit Goldring, ragt ueber den Tafelrand
    local ring = CreateFrame("Frame", nil, f)
    ring:SetSize(P + 8, P + 8)
    if target then ring:SetPoint("RIGHT", f, "RIGHT", 4, 0) else ring:SetPoint("LEFT", f, "LEFT", -4, 0) end
    ring:SetFrameLevel((panel:GetFrameLevel() or 1) + 3)
    local gold = ring:CreateTexture(nil, "BACKGROUND", nil, 1)
    gold:SetAllPoints(); gold:SetTexture(CIRCLE)
    gold:SetVertexColor(0.80, 0.66, 0.30, 1)
    local dark = ring:CreateTexture(nil, "BACKGROUND", nil, 2)
    dark:SetPoint("TOPLEFT", 3, -3); dark:SetPoint("BOTTOMRIGHT", -3, 3)
    dark:SetTexture(CIRCLE); dark:SetVertexColor(0.05, 0.05, 0.06, 1)
    w.portrait = ring:CreateTexture(nil, "ARTWORK")
    w.portrait:SetPoint("TOPLEFT", 4, -4); w.portrait:SetPoint("BOTTOMRIGHT", -4, 4)
    -- Stufe in kleinem Kreis unten am Portraet
    local lv = CreateFrame("Frame", nil, ring)
    lv:SetSize(24, 24)
    lv:SetPoint("CENTER", ring, target and "BOTTOMRIGHT" or "BOTTOMLEFT", target and -6 or 6, 8)
    lv:SetFrameLevel((ring:GetFrameLevel() or 1) + 3)
    local lr = lv:CreateTexture(nil, "BACKGROUND", nil, 1); lr:SetAllPoints(); lr:SetTexture(CIRCLE); lr:SetVertexColor(0.80, 0.66, 0.30, 1)
    local ld = lv:CreateTexture(nil, "BACKGROUND", nil, 2); ld:SetPoint("TOPLEFT", 2, -2); ld:SetPoint("BOTTOMRIGHT", -2, 2)
    ld:SetTexture(CIRCLE); ld:SetVertexColor(0.08, 0.07, 0.06, 1)
    lv.text = ns.Font(lv, 11, false, "OUTLINE")
    lv.text:SetPoint("CENTER", 0, 0)
    w.level = lv
    -- Namensstreifen (beim Ziel in Gesinnungsfarbe, wie frueher)
    local inner = W - P / 2 - 12 - P / 2 - 4
    local x0 = target and 8 or (P / 2 + 8 + 4)
    local strip = ns.Tex(panel, "ARTWORK", 0.2, 0.2, 0.22, 0.75)
    strip:SetSize(inner, math.ceil(15 * k))
    strip:SetPoint("TOPLEFT", panel, "TOPLEFT", target and 6 or (P / 2 + 6), -6)
    w.name = ns.Font(panel, 12, false, "OUTLINE")
    w.name:SetPoint("CENTER", strip, "CENTER", 0, 0)
    w.name:SetWidth(inner - 8)
    w.nameStrip = strip
    w.sub = ns.Font(panel, 10, false, "OUTLINE")
    w.sub:SetPoint("TOP", panel, "BOTTOM", 0, -1)
    w.sub:SetTextColor(0.75, 0.75, 0.8)
    -- Leisten
    w.hp = ClassicBar(panel, inner, 14)
    w.hp:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -3)
    w.hpText = ns.Font(w.hp, 11, false, "OUTLINE")
    w.hpText:SetPoint("CENTER", w.hp, "CENTER", 0, 0)
    w.pw = ClassicBar(panel, inner, 10)
    w.pw:SetPoint("TOPLEFT", w.hp, "BOTTOMLEFT", 0, -2)
    w.pwText = ns.Font(w.pw, 9, false, "OUTLINE")
    w.pwText:SetPoint("CENTER", w.pw, "CENTER", 0, 0)
    -- Farben wie frueher: Leben gruen, Ziel-Gesinnung im Namensstreifen, Rand zeigt Elite
    w.hpColor = function(unit, kindArg, r, g, b)
        if kindArg ~= "target" then return r, g, b end
        return 0.15, 0.80, 0.15
    end
    w.afterUpdate = function(unit)
        if target then
            local r, g, b = ns.HealthColor(unit, false)
            strip:SetVertexColor(r * 0.7, g * 0.7, b * 0.7, 0.85)
            local e = ClassicEdge(unit)
            if panel.SetBackdropBorderColor then panel:SetBackdropBorderColor(e[1], e[2], e[3], 1) end
            gold:SetVertexColor(e[1] * 0.9, e[2] * 0.85, e[3] * 0.6 + 0.1, 1)
        else
            strip:SetVertexColor(0.16, 0.16, 0.19, 0.8)
        end
    end
    w.width, w.height = W, H
    return w
end

function S.klassisch.Plate(parent)
    local p = { style = "klassisch" }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(130, 26)
    p.frame = f
    local holder = CreateFrame("Frame", nil, f, "BackdropTemplate")
    holder:SetSize(114, 16)
    holder:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    if holder.SetBackdrop then
        holder:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 } })
        holder:SetBackdropBorderColor(CL_SILVER[1], CL_SILVER[2], CL_SILVER[3], 1)
    end
    p.hp = ClassicBar(holder, 108, 10)
    p.hp:SetPoint("CENTER", holder, "CENTER", 0, 0)
    p.name = ns.Font(f, 10, false, "OUTLINE")
    p.name:SetPoint("BOTTOM", holder, "TOP", 0, 1)
    p.name:SetWidth(124)
    p.level = ns.Font(f, 10, false, "OUTLINE")
    p.level:SetPoint("LEFT", holder, "RIGHT", 3, 0)
    return p
end

function S.klassisch.XP(parent)
    local db = ns.DB()
    local W = (db.xpWidth and db.xpWidth > 0) and db.xpWidth or math.max(360, (db.width or 220) * 2)
    local x = { style = "klassisch" }
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(W, 16)
    x.frame = f
    if f.SetBackdrop then
        f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8,
            insets = { left = 2, right = 2, top = 2, bottom = 2 } })
        f:SetBackdropBorderColor(CL_SILVER[1], CL_SILVER[2], CL_SILVER[3], 1)
    end
    x.rest = ClassicBar(f, W - 6, 10)
    x.rest:SetPoint("CENTER", f, "CENTER", 0, 0)
    x.rest:SetStatusBarColor(0.0, 0.39, 0.88, 0.6)
    x.bar = CreateFrame("StatusBar", nil, x.rest)
    x.bar:SetAllPoints(x.rest)
    pcall(x.bar.SetStatusBarTexture, x.bar, CL_BAR)
    x.bar:SetStatusBarColor(0.58, 0.0, 0.55)
    -- 20 Abschnitte wie die alte Erfahrungsleiste
    local host = CreateFrame("Frame", nil, x.bar)
    host:SetAllPoints(x.bar); host:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 2)
    Gaps(host, 20, 1, { 0.25, 0.25, 0.28 }, W - 6)
    local th = CreateFrame("Frame", nil, f)
    th:SetAllPoints(f); th:SetFrameLevel((x.bar:GetFrameLevel() or 1) + 4)
    x.left = ns.Font(th, 10, false, "OUTLINE"); x.left:SetPoint("LEFT", x.rest, "LEFT", 4, 0)
    x.mid = ns.Font(th, 10, false, "OUTLINE"); x.mid:SetPoint("CENTER", x.rest, "CENTER", 0, 0)
    x.mid:SetTextColor(0.6, 0.8, 1)
    x.right = ns.Font(th, 10, false, "OUTLINE"); x.right:SetPoint("RIGHT", x.rest, "RIGHT", -4, 0)
    x.width, x.height = W, 16
    return x
end

---------------------------------------------------------------------------
-- Plakette und Erfahrung aktualisieren
---------------------------------------------------------------------------
function ns.UpdatePlate(p, unit)
    if not p or not unit then return end
    local db = ns.DB()
    if p.name then
        if db.showName then
            local ok, n = pcall(UnitName, unit)
            ns.SafeText(p.name, ok and n or nil, "")
            if p.upper and ok and n and not ns.Secret(n) then p.name:SetText(string.upper(n)) end
        else
            p.name:SetText("")
        end
    end
    if p.level then
        local txt, r, g, b = ns.LevelText(unit)
        local c = ns.Plain(UnitClassification, unit)
        if c == "elite" or c == "rareelite" or c == "worldboss" then txt = txt .. "+" end
        p.level:SetText(db.showLevel and txt or "")
        if p.levelDark then p.level:SetTextColor(0.1, 0.08, 0.02) else p.level:SetTextColor(r, g, b) end
    end
    local r, g, b = ns.HealthColor(unit, false)
    if p.hpColor then r, g, b = p.hpColor(unit, r, g, b) end
    local val, scale, cur, max, secret = ns.Health(unit)
    p.hp:SetStatusBarColor(r, g, b)
    ns.SetBar(p.hp, val, scale)
    if p.pctText then ns.SetAmountText(p.pctText, p.textMode or "percent", val, scale, cur, max, secret) end
end

-- Erfahrung: eigene Rate dieser Sitzung -> "ca. 25 Min. bis Stufe 46"
local session = { start = nil, gained = 0, lastXP = nil, lastMax = nil }
ns.xpSession = session
function ns.TrackXP()
    local xp, max = ns.Plain(UnitXP, "player"), ns.Plain(UnitXPMax, "player")
    if not xp or not max then return end
    local now = GetTime and GetTime() or 0
    if not session.start then session.start = now end
    if session.lastXP then
        local d = xp - session.lastXP
        if d < 0 and session.lastMax then d = (session.lastMax - session.lastXP) + xp end  -- Stufenaufstieg
        if d > 0 then session.gained = session.gained + d end
    end
    session.lastXP, session.lastMax = xp, max
end

local function Duration(sec)
    local m = math.floor(sec / 60 + 0.5)
    if m < 60 then return string.format(L("%d Min."), math.max(1, m)) end
    return string.format(L("%d Std. %d Min."), math.floor(m / 60), m % 60)
end

function ns.UpdateXP(x)
    if not x then return end
    local lvl = ns.Plain(UnitLevel, "player") or 1
    local xp, max = ns.Plain(UnitXP, "player"), ns.Plain(UnitXPMax, "player")
    if not xp or not max or max <= 0 then return end
    local db = ns.DB()
    local rested = db.xpRested and (ns.Plain(GetXPExhaustion) or 0) or 0
    x.bar:SetMinMaxValues(0, max); x.bar:SetValue(xp)
    x.rest:SetMinMaxValues(0, max); x.rest:SetValue(math.min(max, xp + rested))
    local pct = math.floor(xp / max * 100)
    local left = string.format(L("Stufe %d · %d %%"), lvl, pct)
    local mid = rested > 0 and string.format(L("Ruhebonus %d %%"), math.floor(rested / max * 100)) or ""
    local right = string.format(L("noch %s EP"), ns.Short(max - xp))
    local now = GetTime and GetTime() or 0
    if db.xpEta and session.start and session.gained > 0 and now - session.start >= 300 then
        local rate = session.gained / (now - session.start)
        if rate > 0 then right = string.format(L("ca. %s bis Stufe %d"), Duration((max - xp) / rate), lvl + 1) end
    end
    if x.upper then left, mid, right = string.upper(left), string.upper(mid), string.upper(right) end
    x.left:SetText(left); x.mid:SetText(mid); x.right:SetText(right)
end

-- fuer das eigene Design (Custom.lua)
---------------------------------------------------------------------------
-- Nur fuer Gegner-Plaketten: "Kompakt" -- dicke Leiste mit Lebenswert,
-- darunter ein dunkler Streifen mit dem Namen, Stufe als kleines Abzeichen
---------------------------------------------------------------------------
S.block = { name = "Kompakt", desc = "Dicke Leiste mit Lebenswert, Name darunter.", plateOnly = true }
function S.block.Plate(parent)
    local p = { style = "block", textMode = "value" }
    local W, HB, HS = 128, 17, 12
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, HB + HS + 4)
    p.frame = f
    local back = ns.Tex(f, "BACKGROUND", 0, 0, 0, 0.85)
    p.hp = ns.Bar(f, W, HB, { 0.16, 0.06, 0.08, 0.95 })
    p.hp:SetPoint("TOP", f, "TOP", 0, -1)
    local top = ns.Tex(p.hp, "OVERLAY", 1, 1, 1, 0.14)
    top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(math.floor(HB * 0.45))
    local strip = CreateFrame("Frame", nil, f)
    strip:SetSize(W, HS)
    strip:SetPoint("TOP", p.hp, "BOTTOM", 0, -1)
    ns.Tex(strip, "BACKGROUND", 0.07, 0.08, 0.10, 0.95):SetAllPoints()
    back:SetPoint("TOPLEFT", p.hp, "TOPLEFT", -1, 1); back:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 1, -1)
    local tl = CreateFrame("Frame", nil, p.hp)
    tl:SetAllPoints(p.hp); tl:SetFrameLevel((p.hp:GetFrameLevel() or 1) + 3)
    p.pctText = ns.Font(tl, 13, true, "OUTLINE")
    p.pctText:SetPoint("RIGHT", p.hp, "RIGHT", -4, 0)
    p.name = ns.Font(strip, 9, false, "OUTLINE")
    p.name:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
    p.name:SetPoint("LEFT", strip, "LEFT", 4, 0)
    p.name:SetJustifyH("RIGHT")
    -- Stufe als kleines rundes Abzeichen oben links an der Leiste
    local lv = CreateFrame("Frame", nil, f)
    lv:SetSize(18, 18)
    -- links neben der Leiste (oben drueber sitzen Blizzards DoT-Symbole)
    lv:SetPoint("RIGHT", p.hp, "LEFT", -3, -((12 + 1) / 2))
    lv:SetFrameLevel((p.hp:GetFrameLevel() or 1) + 4)
    local ring = lv:CreateTexture(nil, "BACKGROUND"); ring:SetAllPoints(); ring:SetTexture(CIRCLE); ring:SetVertexColor(0.80, 0.66, 0.30, 1)
    local dk = lv:CreateTexture(nil, "BORDER"); dk:SetPoint("TOPLEFT", 1.5, -1.5); dk:SetPoint("BOTTOMRIGHT", -1.5, 1.5); dk:SetTexture(CIRCLE); dk:SetVertexColor(0.07, 0.07, 0.08, 1)
    p.level = ns.Font(lv, 8, true, "OUTLINE")
    p.level:SetPoint("CENTER", 0, 0)
    return p
end

ns.Gaps = Gaps
ns.Badge = Badge
ns.RingDots, ns.SetRingDots = Ring, SetRing
