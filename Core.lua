-- Levelmate Bars: Grundlagen
--  * Einstellungen (LevelmateBars_DB) mit Standardwerten
--  * sichere Abfragen: Das Spiel liefert manche Werte (Leben von Gegnern, Namen) im Kampf
--    oder in Instanzen als "geheime Werte". Damit darf ein Addon nicht rechnen. Leisten
--    (StatusBar) duerfen sie aber anzeigen - darum laeuft alles ueber Leisten mit festen
--    Grenzen und pcall.
--  * Ereignis-Verteiler, Befehl /lmb
local ADDON, ns = ...
ns = ns or LevelmateBars or {}
LevelmateBars = ns
local L = ns.L or function(s) return s end

ns.version = "0.2.0"
ns.WHITE = "Interface\\Buttons\\WHITE8X8"
ns.FONT = (STANDARD_TEXT_FONT) or "Fonts\\FRIZQT__.TTF"
ns.FONT_NARROW = "Fonts\\ARIALN.TTF"
ns.GOLD = { 0.95, 0.76, 0.31 }

local DEFAULTS = {
    style = nil,          -- nil = noch nicht gewaehlt -> Auswahl beim ersten Start
    scale = 1,
    width = 220,
    plateScale = 1,
    plateStyle = "auto",  -- Aussehen der Gegner-Plaketten: "auto" = wie das Design, sonst ein Design-Schluessel
    plateColor = "design",-- design / reaction (Gesinnung) / own (eigene Farbe)
    plateCol = { 0.86, 0.24, 0.26 },
    plateName = true,
    plateLevel = true,
    hpColor = "green",
    text = "both",        -- percent / value / both / none
    showName = true,
    showLevel = true,
    showClass = true,
    petScale = 0.75,
    panelAlpha = 0.2,     -- Hintergrund im Gold-Rahmen (0 = durchsichtig)
    classicAlpha = 0.88,  -- dunkle Tafel beim Design "Klassisch"
    xpBar = true,
    plates = true,
    highlight = true,
    hideBlizzard = true,
    xpWidth = 0,          -- 0 = automatisch (doppelte Rahmenbreite)
    xpRested = true,
    xpEta = true,
    hideBlizzXP = false,
    dimOthers = true,
    aggro = true,
    selfAuras = true,     -- eigene Buffs/Debuffs ueber dem Spielerrahmen
    selfBuffs = true,
    selfDebuffs = true,
    selfAuraScale = 1,
    targetAuras = true,   -- Buffs/Debuffs (DoTs) am Zielrahmen
    threat = true,        -- Bedrohung in % ueber dem Zielrahmen
    plateDots = true,
    plateAuraScale = 1,
    font = "design",      -- design / friz / arial / poppins / mix
    fontScale = 1,
    outline = "OUTLINE",  -- "" / OUTLINE / THICKOUTLINE
    minimapHidden = false,
    minimapAngle = 200,
    pos = {},
}
-- Startpositionen: mittig unter dem Charakter, damit man sie sofort sieht und verschiebt
ns.DEFAULT_POS = {
    player = { "CENTER", "CENTER", -230, -190 },
    target = { "CENTER", "CENTER", 230, -190 },
    xp     = { "CENTER", "CENTER", 0, -290 },
    pet    = { "CENTER", "CENTER", -470, -190 },
}

function ns.DB()
    LevelmateBars_DB = LevelmateBars_DB or {}
    local db = LevelmateBars_DB
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil and v ~= nil then db[k] = (type(v) == "table") and {} or v end
    end
    return db
end

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cfff2c14eLevelmate Bars|r: " .. tostring(msg)) end
end

---------------------------------------------------------------------------
-- Sichere Abfragen
---------------------------------------------------------------------------
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
ns.Secret = Secret

-- Wert nur zurueckgeben, wenn er lesbar (nicht geheim) ist
function ns.Plain(f, ...)
    if not f then return nil end
    local ok, v = pcall(f, ...)
    if ok and v ~= nil and not Secret(v) then return v end
    return nil
end

-- Leben/Kraft als Leistenwert: wert, skala, aktuell, max, geheim?
-- wert kann geheim sein (dann nur an Leisten weitergeben, nie rechnen).
local function Amount(unit, fCur, fMax, fPct, ptype)
    local okc, cur = pcall(fCur, unit, ptype)
    local okm, max = pcall(fMax, unit, ptype)
    if okc and okm and type(cur) == "number" and type(max) == "number" and not Secret(cur) and not Secret(max) then
        if max <= 0 then return 0, 100, cur, max, false end
        return cur / max * 100, 100, cur, max, false
    end
    if fPct then
        local curve = CurveConstants and CurveConstants.ScaleTo100
        local ok, p
        if ptype ~= nil then ok, p = pcall(fPct, unit, ptype, true, curve)
        else ok, p = pcall(fPct, unit, true, curve) end
        if ok and p ~= nil then return p, curve and 100 or 1, cur, max, true end
    end
    if okc and okm and cur ~= nil and max ~= nil then
        -- nur aktuell/max geheim: Leiste mit geheimer Obergrenze
        return cur, max, cur, max, true
    end
    return nil, 100, nil, nil, true
end

function ns.Health(unit)
    return Amount(unit, UnitHealth, UnitHealthMax, UnitHealthPercent)
end
function ns.Power(unit)
    local pt = ns.Plain(UnitPowerType, unit)
    return Amount(unit, UnitPower, UnitPowerMax, UnitPowerPercent, pt)
end

-- Leiste setzen; skala darf geheim sein, wert auch
function ns.SetBar(bar, val, scale)
    if not bar then return end
    if val == nil then
        pcall(bar.SetMinMaxValues, bar, 0, 1); pcall(bar.SetValue, bar, 0)
        return
    end
    if not pcall(bar.SetMinMaxValues, bar, 0, scale or 100) then pcall(bar.SetMinMaxValues, bar, 0, 100) end
    pcall(bar.SetValue, bar, val)
end

local function Short(n)
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + 0.5))
end
ns.Short = Short

-- Zahlen in eine Schrift schreiben (Modus aus den Einstellungen). Geheime Werte:
-- das Spiel darf sie anzeigen, aber nicht rechnen -> eigener Weg ueber SetFormattedText.
function ns.SetAmountText(fs, mode, val, scale, cur, max, secret)
    if not fs then return end
    mode = mode or "both"
    if mode == "none" or val == nil then fs:SetText(""); return end
    if not secret then
        local pct = math.floor(val + 0.5)
        local s
        if mode == "percent" then s = pct .. " %"
        elseif mode == "value" then s = (cur and max) and (Short(cur) .. " / " .. Short(max)) or (pct .. " %")
        else s = (cur and max) and (Short(cur) .. " · " .. pct .. " %") or (pct .. " %") end
        fs:SetText(s)
        return
    end
    -- Geheime Werte: das Spiel erlaubt Anzeigen, aber kein Rechnen. Mehrere Wege probieren,
    -- denn je nach Spielversion klappt der eine oder andere.
    local function Try(fmt, ...)
        if pcall(fs.SetFormattedText, fs, fmt, ...) then return true end
        local ok, str = pcall(string.format, fmt, ...)
        if ok and str ~= nil and pcall(fs.SetText, fs, str) then return true end
        return false
    end
    local function Short2(n)
        -- abgekuerzte Zahl (12,5 Tsd.) als (evtl. geheimer) Text, wenn das Spiel es kann
        for _, f in ipairs({ AbbreviateNumbers, AbbreviateLargeNumbers }) do
            if f then
                local ok, r = pcall(f, n)
                if ok and r ~= nil then return r end
            end
        end
        return nil
    end
    local function Value()
        if cur == nil or max == nil then return false end
        local a, b = Short2(cur), Short2(max)
        if a and b and Try("%s / %s", a, b) then return true end
        return Try("%d / %d", cur, max) or Try("%s / %s", cur, max)
    end
    local function Percent()
        if scale ~= 100 then return false end
        return Try("%.0f %%", val) or Try("%d %%", val)
    end
    local function Both()
        if cur == nil or scale ~= 100 then return false end
        local a = Short2(cur)
        if a and Try("%s · %.0f %%", a, val) then return true end
        return Try("%d · %.0f %%", cur, val) or Try("%s · %s %%", cur, val)
    end
    local ok
    if mode == "value" then ok = Value() or Percent()
    elseif mode == "percent" then ok = Percent()
    else ok = Both() or Value() or Percent() end
    if not ok then fs:SetText("") end
end

function ns.SafeText(fs, v, fallback)
    if not fs then return end
    if v == nil or not pcall(fs.SetText, fs, v) then fs:SetText(fallback or "") end
end

---------------------------------------------------------------------------
-- Farben
---------------------------------------------------------------------------
ns.HP_COLORS = {
    green = { 0.25, 0.75, 0.37 },
    teal  = { 0.18, 0.83, 0.63 },
    gold  = { 0.95, 0.76, 0.31 },
}
ns.HP_ORDER = { "green", "teal", "gold", "class" }

local POWER = {
    [0] = { 0.24, 0.55, 0.99 },   -- Mana
    [1] = { 0.90, 0.25, 0.25 },   -- Wut
    [2] = { 1.00, 0.55, 0.20 },   -- Fokus
    [3] = { 1.00, 0.85, 0.25 },   -- Energie
}
function ns.PowerColor(unit)
    local pt = ns.Plain(UnitPowerType, unit) or 0
    local c = POWER[pt] or POWER[0]
    return c[1], c[2], c[3]
end

function ns.ClassColor(unit)
    local okc, _, token = pcall(UnitClass, unit)
    token = okc and not Secret(token) and token or nil
    local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if c then return c.r, c.g, c.b end
    return nil
end

function ns.HealthColor(unit, isPlayerFrame)
    local db = ns.DB()
    if isPlayerFrame then
        if db.hpColor == "class" then
            -- Begleiter in deiner Klassenfarbe (nicht in der "Klasse" des Tiers)
            local r, g, b = ns.ClassColor(unit == "pet" and "player" or unit)
            if r then return r, g, b end
        end
        local c = ns.HP_COLORS[db.hpColor] or ns.HP_COLORS.green
        return c[1], c[2], c[3]
    end
    -- fremde Einheiten: Spieler in Klassenfarbe, NPCs nach Gesinnung
    if ns.Plain(UnitIsTapDenied, unit) then return 0.55, 0.55, 0.55 end
    if ns.Plain(UnitIsPlayer, unit) then
        local r, g, b = ns.ClassColor(unit)
        if r then return r, g, b end
    end
    local react = ns.Plain(UnitReaction, unit, "player")
    if react then
        if react <= 3 then return 0.90, 0.28, 0.30 end
        if react == 4 then return 0.95, 0.80, 0.25 end
        return 0.25, 0.75, 0.37
    end
    return 0.90, 0.28, 0.30
end

-- feindlicher NPC (nicht Spieler, nicht angezapft) – fuer eigene Gegnerfarben
function ns.IsHostileNPC(unit)
    if ns.Plain(UnitIsPlayer, unit) then return false end
    if ns.Plain(UnitIsTapDenied, unit) then return false end
    local react = ns.Plain(UnitReaction, unit, "player")
    return react ~= nil and react <= 3
end

-- Stufe als Text + Farbe (Schwierigkeit)
function ns.LevelText(unit)
    local lvl = ns.Plain(UnitLevel, unit)
    if not lvl then return "", 1, 0.85, 0.42 end
    local txt = (lvl < 0) and "??" or tostring(lvl)
    local r, g, b = 1, 0.85, 0.42
    if lvl < 0 then return txt, 1, 0.3, 0.3 end
    local f = GetCreatureDifficultyColor or GetQuestDifficultyColor
    if f and not UnitIsUnit("player", unit) then
        local ok, c = pcall(f, lvl)
        if ok and type(c) == "table" and c.r then r, g, b = c.r, c.g, c.b end
    end
    return txt, r, g, b
end

-- Untertitel: Klasse bei Spielern, Elite/Selten/Boss bei NPCs
function ns.Subtitle(unit)
    if ns.Plain(UnitIsPlayer, unit) then
        local ok, cls = pcall(UnitClass, unit)
        if ok and cls and not Secret(cls) then return cls end
        return ""
    end
    local c = ns.Plain(UnitClassification, unit)
    if c == "worldboss" then return L("Boss") end
    if c == "elite" or c == "rareelite" then return L("Elite") end
    if c == "rare" then return L("Selten") end
    return ""
end

function ns.DeadText(unit)
    if ns.Plain(UnitIsGhost, unit) then return L("Geist") end
    if ns.Plain(UnitIsDead, unit) then return L("Tot") end
    return nil
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
function ns.Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(ns.WHITE)
    t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
    return t
end

ns.FONTS = {
    friz = "Fonts\\FRIZQT__.TTF",
    arial = "Fonts\\ARIALN.TTF",
    poppins = "Interface\\AddOns\\LevelmateBars\\Media\\Fonts\\Poppins-Bold.ttf",
    mix = "Fonts\\FRIZQT__.TTF",       -- Zahlen in Friz, Namen in Morpheus (siehe ns.NameFont)
}
ns.FONT_FANTASY = "Fonts\\MORPHEUS.TTF"

-- "Fantasy-Mix": nur Namen in der verschnoerkelten Schrift, Zahlen bleiben gut lesbar
function ns.NameFont(fs)
    if not fs then return end
    local db = ns.DB()
    if db.font ~= "mix" then return end
    local _, size = fs:GetFont()
    size = size or 13
    pcall(fs.SetFont, fs, ns.FONT_FANTASY, math.floor(size * 1.2 + 0.5), db.outline or "OUTLINE")
end
-- Groessenfaktor der Leisten-Schrift (fuer Abstaende und Leistenhoehen)
function ns.FS() return ns.DB().fontScale or 1 end

function ns.NameFonts(w)
    if w then ns.NameFont(w.name) end
end
-- Schrift: Leisten-Texte (flags "OUTLINE") folgen den Einstellungen (Schriftart, Größe,
-- Kontur); Menütexte (flags "") bleiben immer gleich.
function ns.Font(parent, size, narrow, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local font = narrow and ns.FONT_NARROW or ns.FONT
    size = size or 12
    if flags == nil or flags == "OUTLINE" then
        local db = ns.DB()
        if db.font and ns.FONTS[db.font] then font = ns.FONTS[db.font] end
        size = math.floor(size * (db.fontScale or 1) + 0.5)
        flags = db.outline or "OUTLINE"
        fs:SetShadowColor(0, 0, 0, 0.9)
        fs:SetShadowOffset(1, -1)
        -- nie umbrechen: zu lange Texte werden mit "..." gekuerzt statt zweizeilig
        if fs.SetWordWrap then fs:SetWordWrap(false) end
    else
        fs:SetShadowOffset(0, 0)
    end
    if not pcall(fs.SetFont, fs, font, size, flags) then fs:SetFont(ns.FONT, size, flags) end
    fs:SetTextColor(0.92, 0.93, 0.95)
    return fs
end

-- Leiste mit dunklem Hintergrund
function ns.Bar(parent, w, h, bg)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetSize(w, h)
    b:SetStatusBarTexture(ns.WHITE)
    b:SetMinMaxValues(0, 100)
    b:SetValue(100)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetTexture(ns.WHITE)
    local c = bg or { 0.15, 0.165, 0.19 }
    b.bg:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    return b
end

-- Rahmen aus 4 Linien (fuer Ziel-Hervorhebung, Gold-Rahmen usw.)
function ns.Border(parent, size, r, g, b, a, inset)
    local t = {}
    size = size or 1; inset = inset or 0
    for i = 1, 4 do t[i] = ns.Tex(parent, "OVERLAY", r, g, b, a) end
    t[1]:SetPoint("TOPLEFT", -inset, inset); t[1]:SetPoint("TOPRIGHT", inset, inset); t[1]:SetHeight(size)
    t[2]:SetPoint("BOTTOMLEFT", -inset, -inset); t[2]:SetPoint("BOTTOMRIGHT", inset, -inset); t[2]:SetHeight(size)
    t[3]:SetPoint("TOPLEFT", -inset, inset); t[3]:SetPoint("BOTTOMLEFT", -inset, -inset); t[3]:SetWidth(size)
    t[4]:SetPoint("TOPRIGHT", inset, inset); t[4]:SetPoint("BOTTOMRIGHT", inset, -inset); t[4]:SetWidth(size)
    local o = { lines = t }
    function o:SetColor(r2, g2, b2, a2) for _, x in ipairs(self.lines) do x:SetVertexColor(r2, g2, b2, a2 or 1) end end
    function o:Show() for _, x in ipairs(self.lines) do x:Show() end end
    function o:Hide() for _, x in ipairs(self.lines) do x:Hide() end end
    return o
end

---------------------------------------------------------------------------
-- Kampf-Warteschlange: Rahmen-Aenderungen (Groesse, Position) nur ausserhalb vom Kampf
---------------------------------------------------------------------------
local queued = {}
function ns.OutOfCombat(key, fn)
    if InCombatLockdown and InCombatLockdown() then
        if not queued[key] then ns.Print(L("Im Kampf nicht möglich – passiert gleich nach dem Kampf.")) end
        queued[key] = fn
        return false
    end
    local ok, err = pcall(fn)
    if not ok then
        -- Fehler sichtbar machen (hoechstens einmal pro Minute je Stelle)
        ns.lastErr = ns.lastErr or {}
        local now = GetTime and GetTime() or 0
        if ns.debug or not ns.lastErr[key] or now - ns.lastErr[key] > 60 then
            ns.lastErr[key] = now
            ns.Print("|cffff6060Fehler|r (" .. tostring(key) .. "): " .. tostring(err))
        end
    end
    return true
end

---------------------------------------------------------------------------
-- Ereignisse
---------------------------------------------------------------------------
local handlers = {}
local ef = CreateFrame("Frame")
ns.eventFrame = ef
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(ef.RegisterEvent, ef, event)
    end
    table.insert(handlers[event], fn)
end
ef:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], event, ...)
        if not ok and ns.debug then ns.Print("Fehler (" .. event .. "): " .. tostring(err)) end
    end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    local todo = queued
    queued = {}
    for _, fn in pairs(todo) do pcall(fn) end
end)

-- Alles neu aufbauen (nach Design- oder Groessenwechsel)
ns.rev = 1
function ns.Apply()
    ns.rev = ns.rev + 1
    ns.OutOfCombat("apply", function()
        if ns.Frames and ns.Frames.Rebuild then ns.Frames.Rebuild() end
        if ns.Plates and ns.Plates.Rebuild then ns.Plates.Rebuild() end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end)
end

ns.On("PLAYER_LOGIN", function()
    local db = ns.DB()
    db.diag, db.ghostOff = nil, nil   -- Reste aus Testversionen
    if not db.style then
        -- erster Start: Standard-Design aktiv, Auswahl kurz danach zeigen
        ns.firstRun = true
        if C_Timer and C_Timer.After then
            C_Timer.After(2, function() if ns.Picker then ns.Picker.Show() end end)
        end
    end
    -- nach /reload mitten im Kampf: Rahmen erst nach dem Kampf anlegen
    ns.OutOfCombat("init", function()
        if ns.Frames then ns.Frames.Init() end
        if ns.Plates then ns.Plates.Init() end
    end)
end)

-- /lmb
SLASH_LEVELMATEBARS1 = "/lmb"
SLASH_LEVELMATEBARS2 = "/levelmatebars"
SlashCmdList.LEVELMATEBARS = function(msg)
    msg = string.lower(strtrim and strtrim(msg or "") or (msg or ""))
    if msg == "" or msg == "editor" or msg == "optionen" or msg == "options" then
        if ns.Options then ns.Options.Toggle() end
    elseif msg == "auswahl" or msg == "pick" or msg == "design" then
        if ns.Picker then ns.Picker.Show() end
    elseif msg == "verschieben" or msg == "move" or msg == "unlock" then
        if ns.Frames then ns.Frames.SetUnlocked(not ns.Frames.unlocked) end
    elseif msg == "begleiter" or msg == "pet" then
        -- nur den Begleiter wieder unter den Spielerrahmen haengen
        ns.OutOfCombat("petpos", function()
            ns.DB().pos.pet = nil
            if ns.Frames and ns.Frames.PlacePet then ns.Frames.PlacePet() end
            ns.Print(L("Begleiter sitzt wieder unter dem Spielerrahmen."))
        end)
    elseif msg == "reset" then
        if ns.Frames then ns.Frames.ResetPositions() end
    elseif msg == "debug" then
        ns.debug = not ns.debug
        ns.Print("debug " .. tostring(ns.debug))
    else
        ns.Print(L("Befehle: /lmb (Editor), /lmb auswahl, /lmb verschieben, /lmb reset"))
    end
end
