-- Levelmate Bars: Menü (/lmb oder Minimap-Knopf)
-- Links Reiter, rechts die Einstellungen:
--   Design     – die drei fertigen Designs mit Vorschau, große Auswahl
--   Leisten    – Größe, Breite, Lebensfarbe, Zahlen, Namen/Stufe
--   Erfahrung  – Leiste an/aus, Breite, Ruhebonus, Zeit bis zum Aufstieg
--   Gegner     – Plaketten an/aus, Größe, Ziel hervorheben, andere blasser, Angriffs-Rahmen
--   Position   – verschieben, zurücksetzen, Blizzard-Rahmen, Minimap-Knopf
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L
local UI = ns.UI
local GOLD = ns.GOLD
local _   -- Platzhalter lokal halten (ein globales "_" kann Blizzard-Code stoeren)

local O = {}
ns.Options = O
local win
local pages, tabs = {}, {}
local refreshers = {}
local current = "design"
local WIN_W, WIN_H, SIDE_W = 600, 660, 150
local CONTENT_W = WIN_W - SIDE_W - 32

local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

-- Änderungen sammeln und kurz danach einmal anwenden (Schieberegler feuern sehr oft)
local pending = {}
local function Later(key, fn)
    if pending[key] then return end
    pending[key] = true
    local function Go() pending[key] = nil; fn() end
    if C_Timer and C_Timer.After then C_Timer.After(0.25, Go) else Go() end
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
local function Heading(parent, text, y)
    local fs = ns.Font(parent, 13, false, "")
    fs:SetPoint("TOPLEFT", 0, y)
    fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    fs:SetText(text)
    local line = ns.Tex(parent, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, y - 20)
    line:SetPoint("TOPRIGHT", 0, y - 20)
    return fs
end

local function Note(parent, text, y)
    local fs = ns.Font(parent, 11, false, "")
    fs:SetPoint("TOPLEFT", 0, y)
    fs:SetWidth(CONTENT_W)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(0.62, 0.64, 0.68)
    fs:SetText(text)
    return fs
end

-- Regler (Schalter wie am Handy): grau = aus, gold = an
local KNOB = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local function Switch(parent, y, text, sub, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CONTENT_W, sub and 36 or 24)
    b:SetPoint("TOPLEFT", 0, y)
    b.track = ns.Tex(b, "ARTWORK", 0.25, 0.26, 0.3, 1)
    b.track:SetSize(36, 16)
    b.track:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -3)
    b.knob = b:CreateTexture(nil, "OVERLAY")
    pcall(b.knob.SetTexture, b.knob, KNOB)
    b.knob:SetSize(14, 14)
    b.text = ns.Font(b, 12, false, "")
    b.text:SetPoint("TOPLEFT", 0, -4)
    b.text:SetText(text)
    if sub then
        b.sub = ns.Font(b, 10, false, "")
        b.sub:SetPoint("TOPLEFT", 0, -20)
        b.sub:SetWidth(CONTENT_W - 50)
        b.sub:SetJustifyH("LEFT")
        b.sub:SetTextColor(0.55, 0.57, 0.62)
        b.sub:SetText(sub)
    end
    function b.Refresh()
        local on = get()
        b.knob:ClearAllPoints()
        if on then
            b.track:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
            b.knob:SetPoint("RIGHT", b.track, "RIGHT", -1, 0)
            b.knob:SetVertexColor(0.1, 0.08, 0.03, 1)
            b.text:SetTextColor(0.95, 0.95, 0.97)
        else
            b.track:SetVertexColor(0.25, 0.26, 0.3, 1)
            b.knob:SetPoint("LEFT", b.track, "LEFT", 1, 0)
            b.knob:SetVertexColor(0.75, 0.76, 0.8, 1)
            b.text:SetTextColor(0.7, 0.71, 0.75)
        end
    end
    b:SetScript("OnClick", function() set(not get()); b.Refresh() end)
    OnRefresh(b.Refresh)
    return b, (sub and 42 or 30)
end

local function Slider(parent, y, text, minV, maxV, step, get, set, fmt)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(CONTENT_W, 40)
    f:SetPoint("TOPLEFT", 0, y)
    f.label = ns.Font(f, 12, false, "")
    f.label:SetPoint("TOPLEFT", 0, 0)
    f.label:SetText(text)
    f.value = ns.Font(f, 12, false, "")
    f.value:SetPoint("TOPRIGHT", 0, 0)
    f.value:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local s = CreateFrame("Slider", nil, f, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(CONTENT_W, 10)
    s:SetPoint("BOTTOMLEFT", 0, 6)
    s:SetBackdrop({ bgFile = ns.WHITE })
    s:SetBackdropColor(1, 1, 1, 0.10)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local th = s:GetThumbTexture()
    if th then th:SetSize(28, 28) end
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d)
        self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + d * step)))
    end)
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        f.value:SetText(fmt(v))
        if f.lock then return end
        set(v)
    end)
    function f.Refresh()
        f.lock = true
        local v = get()
        s:SetValue(v)
        f.value:SetText(fmt(v))
        f.lock = false
    end
    OnRefresh(f.Refresh)
    return f, 48
end

-- Reihe gleich breiter Knöpfe, einer davon ausgewählt
local function Choice(parent, y, items, get, set)
    local n = #items
    local bw = (CONTENT_W - (n - 1) * 8) / n
    local list = {}
    for i, it in ipairs(items) do
        local b = UI.Button(parent, it[2], bw, function() set(it[1]); O.Refresh() end, 26)
        b:SetPoint("TOPLEFT", (i - 1) * (bw + 8), y)
        if it[3] then
            b.swatch = ns.Tex(b, "OVERLAY", it[3][1], it[3][2], it[3][3], 1)
            b.swatch:SetSize(bw - 10, 3)
            b.swatch:SetPoint("BOTTOM", b, "BOTTOM", 0, 3)
        end
        list[i] = { key = it[1], btn = b }
    end
    OnRefresh(function()
        local cur = get()
        for _, e in ipairs(list) do e.btn:SetSelected(e.key == cur) end
    end)
    return list, 36
end

local function Page(key)
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", win, "TOPLEFT", SIDE_W + 16, -50)
    p:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 16)
    p:Hide()
    pages[key] = p
    return p
end

---------------------------------------------------------------------------
-- Seiten
---------------------------------------------------------------------------
local function DB() return ns.DB() end

local function BuildDesign()
    local p = Page("design")
    local y = 0
    Heading(p, L("Design"), y); y = y - 30
    local cw = (CONTENT_W - 10) / 2
    p.cards = {}
    for i, key in ipairs(ns.STYLE_ORDER) do
        local st = ns.Styles[key]
        local c = CreateFrame("Button", nil, p, "BackdropTemplate")
        c:SetSize(cw, 122)
        c:SetPoint("TOPLEFT", ((i - 1) % 2) * (cw + 10), y - math.floor((i - 1) / 2) * 130)
        c:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
        c:SetBackdropColor(0.09, 0.095, 0.115, 1)
        c.name = ns.Font(c, 12, false, "")
        c.name:SetPoint("TOPLEFT", 8, -8)
        c.name:SetText(L(st.name))
        c.holder = CreateFrame("Frame", nil, c)
        c.holder:SetSize(cw - 16, 70)
        c.holder:SetPoint("TOP", c, "TOP", 0, -26)
        c.tag = ns.Font(c, 11, false, "")
        c.tag:SetPoint("BOTTOM", 0, 8)
        c:SetScript("OnClick", function() DB().style = key; ns.Apply(); O.Refresh() end)
        c:SetScript("OnEnter", function(self) if DB().style ~= key then self:SetBackdropColor(0.13, 0.135, 0.16, 1) end end)
        c:SetScript("OnLeave", function(self) self:SetBackdropColor(0.09, 0.095, 0.115, 1) end)
        c.key = key
        p.cards[i] = c
    end
    y = y - math.ceil(#ns.STYLE_ORDER / 2) * 130 - 8
    local big = UI.Button(p, L("Große Vorschau aller Designs"), CONTENT_W, function() ns.Picker.Show() end, 28)
    big:SetPoint("TOPLEFT", 0, y)
    y = y - 40
    y = y - 34
    Note(p, L("Klick auf eine Karte wechselt sofort das Design – für Spieler, Ziel, Erfahrung und Gegner-Plaketten."), y)
    y = y - 40
    local own = UI.Button(p, L("Eigenes Design bauen …"), CONTENT_W, function() O.Show("custom") end, 30)
    own:SetPoint("TOPLEFT", 0, y)

    OnRefresh(function()
        local cur = ns.Frames.StyleKey()
        for _, c in ipairs(p.cards) do
            if c.preview then c.preview.frame:Hide() end
            local w = ns.Styles[c.key].Unit(c.holder, "player")
            ns.NameFonts(w)
            local sc = math.min(1, (c.holder:GetWidth() or 190) / w.width, 70 / w.height)
            w.frame:SetScale(sc)
            w.frame:ClearAllPoints()
            w.frame:SetPoint("CENTER", c.holder, "CENTER", 0, 0)
            ns.UpdateUnit(w, "player")
            c.preview = w
            local on = (c.key == cur)
            c:SetBackdropBorderColor(on and GOLD[1] or 0.3, on and GOLD[2] or 0.3, on and GOLD[3] or 0.34, 1)
            c.tag:SetText(on and ("|cfff2c14e" .. L("Aktiv") .. "|r") or ("|cff9a9ca3" .. L("Klicken zum Wählen") .. "|r"))
        end
    end)
end

local function BuildBars()
    local p = Page("bars")
    local y = 0
    local h
    Heading(p, L("Spieler & Ziel"), y); y = y - 30
    _, h = Slider(p, y, L("Größe"), 60, 160, 5,
        function() return math.floor((DB().scale or 1) * 100 + 0.5) end,
        function(v) DB().scale = v / 100; Later("apply", ns.Apply) end,
        function(v) return v .. " %" end); y = y - h
    _, h = Slider(p, y, L("Größe des Begleiters"), 50, 100, 5,
        function() return math.floor((DB().petScale or 0.75) * 100 + 0.5) end,
        function(v) DB().petScale = v / 100; Later("apply", ns.Apply) end,
        function(v) return v .. " %" end); y = y - h
    _, h = Slider(p, y, L("Breite") .. " " .. L("(nicht bei Ringe)"), 160, 320, 10,
        function() return DB().width or 220 end,
        function(v) DB().width = v; Later("apply", ns.Apply) end,
        function(v) return v .. " px" end); y = y - h
    local cls = { ns.ClassColor("player") }
    local items = {
        { "green", L("Grün"), ns.HP_COLORS.green }, { "teal", L("Türkis"), ns.HP_COLORS.teal },
        { "gold", L("Gold"), ns.HP_COLORS.gold }, { "class", L("Klasse"), cls[1] and cls or { 0.6, 0.6, 0.6 } },
    }
    local fs = ns.Font(p, 12, false, ""); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(L("Lebensfarbe")); y = y - 20
    _, h = Choice(p, y, items, function() return DB().hpColor end, function(v) DB().hpColor = v; ns.Apply() end); y = y - h
    fs = ns.Font(p, 12, false, ""); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(L("Zahlen")); y = y - 20
    _, h = Choice(p, y, { { "percent", L("Prozent") }, { "value", L("Werte") }, { "both", L("Beides") }, { "none", L("Aus") } },
        function() return DB().text end, function(v) DB().text = v; ns.Apply() end); y = y - h - 4
    _, h = Slider(p, y, L("Hintergrund im Gold-Rahmen"), 0, 100, 5,
        function() return math.floor((DB().panelAlpha or 0.2) * 100 + 0.5) end,
        function(v) DB().panelAlpha = v / 100; Later("apply", ns.Apply) end,
        function(v) return v == 0 and L("durchsichtig") or (v .. " %") end); y = y - h
    _, h = Slider(p, y, L("Hintergrund beim Design „Klassisch“"), 0, 100, 5,
        function() return math.floor((DB().classicAlpha or 0.88) * 100 + 0.5) end,
        function(v) DB().classicAlpha = v / 100; Later("apply", ns.Apply) end,
        function(v) return v == 0 and L("durchsichtig") or (v .. " %") end); y = y - h
    _, h = Switch(p, y, L("Namen anzeigen"), nil, function() return DB().showName end,
        function(v) DB().showName = v; ns.Apply() end); y = y - h
    _, h = Switch(p, y, L("Stufe anzeigen"), nil, function() return DB().showLevel end,
        function(v) DB().showLevel = v; ns.Apply() end); y = y - h
    _, h = Switch(p, y, L("Klassenname anzeigen"), nil, function() return DB().showClass end,
        function(v) DB().showClass = v; ns.Apply() end); y = y - h
end

local function BuildXP()
    local p = Page("xp")
    local y = 0
    local h
    Heading(p, L("Erfahrungsleiste"), y); y = y - 30
    _, h = Switch(p, y, L("Blizzard-Erfahrungsleiste ausblenden"), L("Die alte Leiste unten über den Aktionsleisten. Lässt sich jederzeit wieder einschalten."),
        function() return DB().hideBlizzXP end, function(v) DB().hideBlizzXP = v; ns.Frames.BlizzXP() end); y = y - h
    _, h = Switch(p, y, L("Erfahrungsleiste anzeigen"), L("Wer sie nicht braucht, schaltet sie hier aus. Auf Stufe 60 blendet sie sich von selbst aus."),
        function() return DB().xpBar end, function(v) DB().xpBar = v; ns.Frames.UpdateXP() end); y = y - h
    _, h = Switch(p, y, L("Ruhebonus anzeigen"), L("hellerer Teil der Leiste und Prozentangabe"),
        function() return DB().xpRested end, function(v) DB().xpRested = v; ns.Frames.UpdateXP() end); y = y - h
    _, h = Switch(p, y, L("Zeit bis zum Aufstieg"), L("geschätzt aus deinem Tempo dieser Sitzung (ab 5 Minuten Spielzeit)"),
        function() return DB().xpEta end, function(v) DB().xpEta = v; ns.Frames.UpdateXP() end); y = y - h - 6
    _, h = Slider(p, y, L("Breite"), 0, 1000, 20,
        function() return DB().xpWidth or 0 end,
        function(v) DB().xpWidth = v; Later("apply", ns.Apply) end,
        function(v) return v == 0 and L("automatisch") or (v .. " px") end); y = y - h
    Note(p, L("0 = automatisch (doppelt so breit wie der Spielerrahmen, mindestens 360 px)."), y); y = y - 34
end

local function BuildAuras()
    local p = Page("auras")
    local y = 0
    local h
    local function Self()
        DB().selfAuras = DB().selfBuffs or DB().selfDebuffs
        ns.Frames.UpdateSelfAuras()
    end
    Heading(p, L("Über dir"), y); y = y - 30
    _, h = Switch(p, y, L("Eigene Buffs"), L("z. B. Dämonenrüstung, Seelenstärke – mittig über dem Spielerrahmen"),
        function() return DB().selfBuffs ~= false end, function(v) DB().selfBuffs = v; Self() end); y = y - h
    _, h = Switch(p, y, L("Eigene Debuffs"), L("Gifte, Flüche usw. auf dir – mit rotem Rand, immer zuerst"),
        function() return DB().selfDebuffs ~= false end, function(v) DB().selfDebuffs = v; Self() end); y = y - h
    _, h = Slider(p, y, L("Größe der Symbole"), 60, 180, 10,
        function() return math.floor((DB().selfAuraScale or 1) * 100 + 0.5) end,
        function(v) DB().selfAuraScale = v / 100; ns.Frames.UpdateSelfAuras() end,
        function(v) return v .. " %" end); y = y - h - 6
    Heading(p, L("Beim Gegner"), y); y = y - 30
    _, h = Switch(p, y, L("Deine DoTs über der Plakette"), L("Blizzards Anzeige deiner Debuffs über dem Gegner"),
        function() return DB().plateDots end, function(v) DB().plateDots = v; ns.Plates.Rebuild() end); y = y - h
    _, h = Slider(p, y, L("Größe der DoT-Symbole"), 50, 200, 10,
        function() return math.floor((DB().plateAuraScale or 1) * 100 + 0.5) end,
        function(v) DB().plateAuraScale = v / 100; Later("plates", function() ns.Plates.Rebuild() end) end,
        function(v) return v .. " %" end); y = y - h
    _, h = Switch(p, y, L("Bedrohung (Aggro) über dem Ziel"), L("Kästchen mit deiner Bedrohung in %, rot = du hast die Aggro"),
        function() return DB().threat end, function(v) DB().threat = v; ns.Frames.UpdateThreat() end); y = y - h
end

local function BuildFont()
    local p = Page("font")
    local y = 0
    local h
    Heading(p, L("Schrift"), y); y = y - 30
    local fs = ns.Font(p, 12, false, ""); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(L("Schriftart")); y = y - 20
    _, h = Choice(p, y, { { "design", L("Wie Design") }, { "friz", "Friz" }, { "arial", "Arial" }, { "poppins", "Poppins" }, { "mix", L("Fantasy-Mix") } },
        function() return DB().font end, function(v) DB().font = v; ns.Apply() end); y = y - h
    _, h = Slider(p, y, L("Textgröße"), 80, 160, 5,
        function() return math.floor((DB().fontScale or 1) * 100 + 0.5) end,
        function(v) DB().fontScale = v / 100; Later("apply", ns.Apply) end,
        function(v) return v .. " %" end); y = y - h
    Note(p, L("Friz = WoW-Schrift · Poppins = modern und sehr gut lesbar · Fantasy-Mix = Namen verschnörkelt, Zahlen gut lesbar"), y); y = y - 30
    fs = ns.Font(p, 12, false, ""); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(L("Kontur (besser lesbar auf hellem Boden)")); y = y - 20
    _, h = Choice(p, y, { { "", L("Keine") }, { "OUTLINE", L("Dünn") }, { "THICKOUTLINE", L("Dick") } },
        function() return DB().outline end, function(v) DB().outline = v; ns.Apply() end); y = y - h - 6
    Note(p, L("Gilt für alle Zahlen und Namen an Spieler, Ziel, Erfahrung und Plaketten. Die Gesamtgröße stellst du unter „Leisten“ ein."), y)
end

local function BuildPosition()
    local p = Page("position")
    local y = 0
    local h
    Heading(p, L("Position"), y); y = y - 30
    p.move = UI.Button(p, L("Leisten verschieben"), CONTENT_W, function()
        ns.Frames.SetUnlocked(not ns.Frames.unlocked)
    end, 32)
    p.move:SetPoint("TOPLEFT", 0, y); y = y - 40
    local reset = UI.Button(p, L("Positionen zurücksetzen"), CONTENT_W, function() ns.Frames.ResetPositions() end, 28)
    reset:SetPoint("TOPLEFT", 0, y); y = y - 38
    Note(p, L("Tipp: Spieler- und Zielrahmen lassen sich auch jederzeit mit gedrückter Alt-Taste ziehen."), y); y = y - 34
    OnRefresh(function()
        local un = ns.Frames.unlocked
        p.move.text:SetText(un and L("Fertig") or L("Leisten verschieben"))
        p.move:SetSelected(un)
    end)
    Heading(p, L("Sonstiges"), y); y = y - 30
    _, h = Switch(p, y, L("Blizzard-Rahmen ausblenden"), L("Spieler- und Zielrahmen von Blizzard. Wirkt nach /reload."),
        function() return DB().hideBlizzard end, function(v) DB().hideBlizzard = v; ns.Print(L("Wirkt nach /reload.")) end); y = y - h
    _, h = Switch(p, y, L("Knopf an der Minimap"), nil,
        function() return not DB().minimapHidden end,
        function(v) DB().minimapHidden = not v; if ns.Minimap then ns.Minimap.Update() end end); y = y - h
end

---------------------------------------------------------------------------
-- Eigenes Design (Baukasten)
---------------------------------------------------------------------------
local CU = ns.Custom

-- Farbwähler von WoW (neue und alte Schnittstelle)
local function PickColor(col, onChange)
    local cp = ColorPickerFrame
    if not cp then return end
    local prev = { col[1], col[2], col[3] }
    local function Apply()
        local r, g, b = cp:GetColorRGB()
        onChange(r, g, b)
    end
    local function Cancel() onChange(prev[1], prev[2], prev[3]) end
    pcall(cp.SetFrameStrata, cp, "FULLSCREEN_DIALOG")
    if cp.SetupColorPickerAndShow then
        cp:SetupColorPickerAndShow({ r = col[1], g = col[2], b = col[3], swatchFunc = Apply, cancelFunc = Cancel, hasOpacity = false })
    else
        cp.func, cp.swatchFunc, cp.cancelFunc, cp.hasOpacity = Apply, Apply, Cancel, false
        cp.previousValues = { r = col[1], g = col[2], b = col[3] }
        cp:SetColorRGB(col[1], col[2], col[3])
        if ShowUIPanel then ShowUIPanel(cp) else cp:Show() end
    end
end

local function CustomChanged()
    local db = DB()
    db.activeLook = nil
    if db.style ~= "custom" then
        db.lastPreset = db.style
        db.style = "custom"
        ns.Print(L("Eigenes Design ist jetzt aktiv. Zurück zu einem fertigen Design: Reiter „Design“."))
    end
    Later("apply", function()
        ns.rev = (ns.rev or 0) + 1
        local ok, err = pcall(function() ns.Frames.Rebuild(); ns.Plates.Rebuild() end)
        if not ok then ns.Print("|cffff6060" .. L("Fehler") .. ":|r " .. tostring(err)) end
    end)
    Later("preview", function() if O.CustomPreview then O.CustomPreview() end end)
end
local function CGet(key) return function() return CU.Get()[key] end end
local function CSet(key) return function(v)
    CU.Set(key, v)
    if (key:sub(1, 1) == "t" and key ~= "texture" and key ~= "targetOwn" and key ~= "targetReaction") or key == "colTargetBorder" then
        CU.Set("targetOwn", true)
    end
    CustomChanged()
end end

local function Swatch(parent, x, y, text, key)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(CONTENT_W / 2 - 8, 26)
    b:SetPoint("TOPLEFT", x, y)
    b.col = ns.Tex(b, "ARTWORK", 1, 1, 1, 1)
    b.col:SetSize(34, 18)
    b.col:SetPoint("LEFT", 0, 0)
    local bd = ns.Border(b, 1, 0.5, 0.5, 0.55, 1)
    for _, ln in ipairs(bd.lines) do ln:ClearAllPoints() end
    local ln = bd.lines
    ln[1]:SetPoint("TOPLEFT", b.col, "TOPLEFT", -1, 1); ln[1]:SetPoint("TOPRIGHT", b.col, "TOPRIGHT", 1, 1); ln[1]:SetHeight(1)
    ln[2]:SetPoint("BOTTOMLEFT", b.col, "BOTTOMLEFT", -1, -1); ln[2]:SetPoint("BOTTOMRIGHT", b.col, "BOTTOMRIGHT", 1, -1); ln[2]:SetHeight(1)
    ln[3]:SetPoint("TOPLEFT", b.col, "TOPLEFT", -1, 1); ln[3]:SetPoint("BOTTOMLEFT", b.col, "BOTTOMLEFT", -1, -1); ln[3]:SetWidth(1)
    ln[4]:SetPoint("TOPRIGHT", b.col, "TOPRIGHT", 1, 1); ln[4]:SetPoint("BOTTOMRIGHT", b.col, "BOTTOMRIGHT", 1, -1); ln[4]:SetWidth(1)
    b.text = ns.Font(b, 12, false, "")
    b.text:SetPoint("LEFT", b.col, "RIGHT", 10, 0)
    b.text:SetText(text)
    function b.Refresh()
        local c = CU.Get()[key]
        b.col:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnClick", function()
        PickColor(CU.Get()[key], function(r, g, bb)
            CU.Set(key, { r, g, bb })
            if key == "colTargetBorder" then CU.Set("targetOwn", true) end
            if key == "colPlate" then CU.Set("plateColorCustom", true) end
            b.Refresh(); CustomChanged(); O.Refresh()
        end)
    end)
    OnRefresh(b.Refresh)
    return b
end

local function Label(parent, text, y)
    local fs = ns.Font(parent, 12, false, ""); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(text)
    return 20
end

-- Fenster für den Code (Teilen)
local codeWin
local function CodeWindow(mode)
    if not codeWin then
        codeWin = UI.Window("LevelmateBarsCode", 540, 170, "")
        codeWin:SetFrameStrata("FULLSCREEN_DIALOG")
        local eb = CreateFrame("EditBox", nil, codeWin, "BackdropTemplate")
        eb:SetSize(508, 28)
        eb:SetPoint("TOP", 0, -50)
        eb:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
        eb:SetBackdropColor(0, 0, 0, 0.6)
        eb:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.6)
        eb:SetFont(ns.FONT, 11, "")
        eb:SetTextInsets(6, 6, 0, 0)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(4000)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        codeWin.eb = eb
        codeWin.hint = ns.Font(codeWin, 11, false, "")
        codeWin.hint:SetPoint("TOP", eb, "BOTTOM", 0, -10)
        codeWin.hint:SetWidth(508)
        codeWin.hint:SetTextColor(0.7, 0.72, 0.76)
        codeWin.ok = UI.Button(codeWin, L("Übernehmen"), 160, function()
            local ok, res = CU.Import(eb:GetText())
            if ok then
                ns.Print(string.format(L("Design übernommen (%d Einstellungen)."), res))
                DB().style = "custom"
                ns.Apply(); O.Refresh()
                if O.CustomPreview then O.CustomPreview() end
                codeWin:Hide()
            else
                codeWin.hint:SetText("|cffff6060" .. tostring(res) .. "|r")
            end
        end, 26)
        codeWin.ok:SetPoint("BOTTOM", 0, 16)
    end
    codeWin.title:SetShown(true)
    if mode == "export" then
        codeWin.title:SetText(L("Design exportieren"))
        codeWin.eb:SetText(CU.Export())
        codeWin.hint:SetText(L("Code ist markiert – mit Strg+C kopieren und z. B. im Discord teilen."))
        codeWin.ok:Hide()
        codeWin:Show()
        codeWin.eb:SetFocus(); codeWin.eb:HighlightText()
    else
        codeWin.title:SetText(L("Design importieren"))
        codeWin.eb:SetText("")
        codeWin.hint:SetText(L("Code mit Strg+V einfügen und auf „Übernehmen“ klicken."))
        codeWin.ok:Show()
        codeWin:Show()
        codeWin.eb:SetFocus()
    end
end
O.CodeWindow = CodeWindow


---------------------------------------------------------------------------
-- Meine Designs: eigene Looks unter einem Namen speichern und wieder laden
---------------------------------------------------------------------------
local MAX_LOOKS = 6
local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = DeepCopy(v) end
    return o
end
local function Looks()
    local db = DB()
    if type(db.myLooks) ~= "table" then db.myLooks = {} end
    -- einmalig: die automatisch angelegten Eintraege der Testversion wieder entfernen
    if not db.looksCleaned then
        db.looksCleaned = true
        for i = #db.myLooks, 1, -1 do
            local n = db.myLooks[i].name or ""
            if n:find("^Mein letztes Design") or n:find("^My last look") then table.remove(db.myLooks, i) end
        end
    end
    return db.myLooks
end
O.Looks = Looks

local function SaveLook(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local list = Looks()
    if name == "" then name = string.format(L("Mein Design %d"), #list + 1) end
    local data = DeepCopy(CU.Get())
    for i, lk in ipairs(list) do
        if lk.name == name then
            list[i].data = data
            DB().activeLook = name
            ns.Print(string.format(L("Design „%s“ gespeichert."), name))
            return true
        end
    end
    if #list >= MAX_LOOKS then
        ns.Print(string.format(L("Höchstens %d Designs – lösch zuerst eins unter „Meine Designs“."), MAX_LOOKS))
        return false
    end
    list[#list + 1] = { name = name, data = data }
    DB().activeLook = name
    ns.Print(string.format(L("Design „%s“ gespeichert."), name))
    return true
end

local function LoadLook(i)
    local lk = Looks()[i]
    if not lk then return end
    local db = DB()
    db.custom = DeepCopy(lk.data)
    if db.style ~= "custom" then db.lastPreset = db.style end
    db.style = "custom"
    db.activeLook = lk.name
    ns.Apply()
    ns.Print(string.format(L("Design „%s“ geladen."), lk.name))
    O.Refresh()
end

O.SaveLook, O.LoadLook = SaveLook, LoadLook
local nameWin
local function AskName()
    if not nameWin then
        nameWin = UI.Window("LevelmateBarsSaveLook", 380, 150, L("Als Design speichern"))
        nameWin:SetFrameStrata("FULLSCREEN_DIALOG")
        local eb = CreateFrame("EditBox", nil, nameWin, "BackdropTemplate")
        eb:SetSize(348, 28)
        eb:SetPoint("TOP", 0, -50)
        eb:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
        eb:SetBackdropColor(0, 0, 0, 0.6)
        eb:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.6)
        eb:SetFont(ns.FONT, 12, "")
        eb:SetTextInsets(6, 6, 0, 0)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(24)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); nameWin:Hide() end)
        nameWin.eb = eb
        local function Do()
            if SaveLook(eb:GetText()) then nameWin:Hide(); O.Refresh() end
        end
        eb:SetScript("OnEnterPressed", Do)
        local ok = UI.Button(nameWin, L("Speichern"), 160, Do, 26)
        ok:SetPoint("BOTTOM", 0, 16)
        ok:SetSelected(true)
    end
    local cur = DB().activeLook
    nameWin.eb:SetText(cur or string.format(L("Mein Design %d"), #Looks() + 1))
    nameWin:Show()
    nameWin.eb:SetFocus(); nameWin.eb:HighlightText()
end

local function BuildMine()
    local p = Page("mine")
    Heading(p, L("Meine Designs"), 0)
    local rows = {}
    local RH = 76
    for i = 1, MAX_LOOKS do
        local r = CreateFrame("Frame", nil, p, "BackdropTemplate")
        r:SetSize(CONTENT_W, RH - 8)
        r:SetPoint("TOPLEFT", 0, -30 - (i - 1) * RH)
        r:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
        r:SetBackdropColor(0.09, 0.095, 0.115, 1)
        r.holder = CreateFrame("Frame", nil, r)
        r.holder:SetSize(190, RH - 16)
        r.holder:SetPoint("LEFT", 6, 0)
        r.name = ns.Font(r, 12, false, "")
        r.name:SetPoint("TOPLEFT", 206, -10)
        r.name:SetWidth(CONTENT_W - 214)
        r.name:SetJustifyH("LEFT")
        r.tag = ns.Font(r, 10, false, "")
        r.tag:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
        r.load = UI.Button(r, L("Laden"), 90, function() LoadLook(i) end, 22)
        r.load:SetPoint("BOTTOMLEFT", 206, 8)
        r.del = UI.Button(r, L("Löschen"), 90, function()
            local list = Looks()
            local lk = list[i]
            if not lk then return end
            if r.confirm then
                table.remove(list, i)
                if DB().activeLook == lk.name then DB().activeLook = nil end
                ns.Print(string.format(L("Design „%s“ gelöscht."), lk.name))
                r.confirm = nil
                O.Refresh()
            else
                r.confirm = true
                r.del.text:SetText(L("Wirklich?"))
            end
        end, 22)
        r.del:SetPoint("LEFT", r.load, "RIGHT", 8, 0)
        rows[i] = r
    end
    local empty = ns.Font(p, 12, false, "")
    empty:SetPoint("TOPLEFT", 0, -40)
    empty:SetWidth(CONTENT_W)
    empty:SetJustifyH("LEFT")
    empty:SetTextColor(0.7, 0.72, 0.76)
    empty:SetText(L("Noch keine eigenen Designs. Bau im Reiter „Eigenes Design“ deinen Look und klick unten auf „Als Design speichern“."))
    local save = UI.Button(p, L("Aktuelles eigenes Design speichern …"), CONTENT_W, function() AskName() end, 30)
    save:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)

    OnRefresh(function()
        local list = Looks()
        local db = DB()
        empty:SetShown(#list == 0)
        for i, r in ipairs(rows) do
            local lk = list[i]
            r.confirm = nil
            r.del.text:SetText(L("Löschen"))
            if r.preview then r.preview.frame:Hide(); r.preview = nil end
            if lk then
                r:Show()
                r.name:SetText(lk.name)
                local on = (db.style == "custom" and db.activeLook == lk.name)
                r:SetBackdropBorderColor(on and GOLD[1] or 0.3, on and GOLD[2] or 0.3, on and GOLD[3] or 0.34, 1)
                r.tag:SetText(on and ("|cfff2c14e" .. L("Aktiv") .. "|r") or "")
                -- Vorschau mit den gespeicherten Werten bauen, danach das aktuelle Design zurücksetzen
                local keep = db.custom
                db.custom = lk.data
                local ok, w = pcall(CU.Unit, r.holder, "player")
                if ok and w then
                    pcall(ns.NameFonts, w)
                    pcall(ns.UpdateUnit, w, "player")
                    local sc = math.min(1, 190 / w.width, (RH - 16) / w.height)
                    w.frame:SetScale(sc)
                    w.frame:ClearAllPoints()
                    w.frame:SetPoint("LEFT", r.holder, "LEFT", 0, 0)
                    r.preview = w
                end
                db.custom = keep
            else
                r:Hide()
            end
        end
    end)
    p:SetScript("OnShow", function() O.Refresh() end)
end

local SUBS = {
    { "base", "Grundlage" }, { "bars", "Leisten" }, { "colors", "Farben" }, { "frame", "Rahmen" }, { "text", "Texte" },
    { "head", "Kopf & Bild" }, { "target", "Gegner" }, { "plates", "Plaketten" }, { "xp", "Erfahrung" }, { "share", "Teilen" },
}
local subPages, subBtns, curSub = {}, {}, "base"
local templateSel

-- Ist gerade ein fertiges Design aktiv (z. B. "Segmentiert") und du oeffnest "Eigenes Design",
-- dann bearbeitest du eine Kopie genau dieses Designs. Ein bisheriges eigenes Design geht
-- dabei nicht verloren: es landet unter "Meine Designs".
local function SameLook(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(CU.SCHEMA) do
        local x, y = a[k], b[k]
        if type(x) == "table" and type(y) == "table" then
            for i = 1, 3 do if math.abs((x[i] or 0) - (y[i] or 0)) > 0.001 then return false end end
        elseif x ~= y then
            return false
        end
    end
    return true
end
local function BackupCustom(old)
    -- Nur EIN automatischer Sicherungsplatz, der ueberschrieben wird -- keine Liste voller
    -- Designs, die du nie gespeichert hast. Unveraenderte Vorlagen werden nicht gesichert.
    if type(old) ~= "table" or SameLook(old, CU.FromTemplate(old.template or "klar")) then return end
    local list = Looks()
    for _, lk in ipairs(list) do if SameLook(lk.data, old) then return end end
    for _, lk in ipairs(list) do
        if lk.auto then lk.data = DeepCopy(old); return end
    end
    if #list >= MAX_LOOKS then return end
    list[#list + 1] = { name = L("Automatisch gesichert"), data = DeepCopy(old), auto = true }
    ns.Print(L("Dein bisheriges eigenes Design liegt unter „Meine Designs“ (Automatisch gesichert)."))
end
local function CustomFromActive()
    local db = DB()
    local key = db.style
    if key == "custom" or not ns.Styles[key] then return end
    local known = false
    for _, k in ipairs(CU.TEMPLATE_ORDER) do if k == key then known = true end end
    if not known then return end
    local old = db.custom
    local fresh = CU.FromTemplate(key)
    if SameLook(old, fresh) then return end
    BackupCustom(old)
    db.custom = fresh
    db.activeLook = nil
    templateSel = key
    ns.Print(string.format(L("Du bearbeitest jetzt eine Kopie von „%s“."), L(ns.Styles[key].name)))
end
O.CustomFromActive = CustomFromActive

local function SelectSub(key)
    curSub = key
    for k, sp in pairs(subPages) do if k == key then sp:Show() else sp:Hide() end end
    for _, b in ipairs(subBtns) do b:SetSelected(b.key == key) end
end

local function BuildEnemies()
    local p = Page("enemies")
    local y = 0
    local h
    Heading(p, L("Gegner-Plaketten"), y); y = y - 30
    _, h = Switch(p, y, L("Gegner-Plaketten im Stil"), L("Lebensleiste, Name und Stufe über Gegnern im gewählten Design"),
        function() return DB().plates end, function(v) DB().plates = v; ns.Plates.Rebuild() end); y = y - h
    _, h = Switch(p, y, L("Ziel hervorheben"), L("goldener Rahmen, Pfeil darüber, etwas größer"),
        function() return DB().highlight end, function(v) DB().highlight = v; ns.Plates.Rebuild() end); y = y - h
    _, h = Switch(p, y, L("Andere Gegner blasser"), L("solange du etwas anvisiert hast"),
        function() return DB().dimOthers end, function(v) DB().dimOthers = v; ns.Plates.Rebuild() end); y = y - h
    _, h = Switch(p, y, L("Rahmen bei Angreifern"), L("orange, wenn ein Gegner gerade dich angreift"),
        function() return DB().aggro end, function(v) DB().aggro = v; ns.Plates.Rebuild() end); y = y - h - 6
    _, h = Slider(p, y, L("Größe der Plaketten"), 70, 150, 5,
        function() return math.floor((DB().plateScale or 1) * 100 + 0.5) end,
        function(v) DB().plateScale = v / 100; Later("plates", function() ns.Plates.Rebuild() end) end,
        function(v) return v .. " %" end); y = y - h - 6

    -- Aussehen der Plaketten (unabhaengig vom Design der eigenen Leisten)
    Heading(p, L("Aussehen"), y); y = y - 30
    local pv = CreateFrame("Frame", nil, p, "BackdropTemplate")
    pv:SetSize(CONTENT_W, 62)
    pv:SetPoint("TOPLEFT", 0, y)
    pv:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
    pv:SetBackdropColor(0.55, 0.45, 0.30, 0.35)
    pv:SetBackdropBorderColor(1, 1, 1, 0.08)
    local hosts, prev = {}, {}
    local samples = { { "Steinwächter", "42", 0.38, 2 }, { "Sandläufer", "40", 0.82, 4 }, { "Händlerin", "45", 1, 5 } }
    for i = 1, 3 do
        hosts[i] = CreateFrame("Frame", nil, pv)
        hosts[i]:SetSize(CONTENT_W / 3, 56)
        hosts[i]:SetPoint("LEFT", (i - 1) * CONTENT_W / 3, -2)
    end
    local function Preview()
        if not pv:IsVisible() then return end
        local db = DB()
        local key = ns.Plates.PlateKey()
        for i = 1, 3 do
            if prev[i] then prev[i].frame:Hide() end
            local ok, w = pcall(ns.Styles[key].Plate, hosts[i])
            if ok and w then
                pcall(ns.NameFonts, w)
                w.frame:SetPoint("CENTER", hosts[i], "CENTER", 0, 0)
                local s = samples[i]
                if w.name then w.name:SetText(db.plateName ~= false and L(s[1]) or "") end
                if w.level then w.level:SetText(db.plateLevel ~= false and s[2] or "") end
                w.hp:SetMinMaxValues(0, 100); w.hp:SetValue(s[3] * 100)
                if w.pctText then w.pctText:SetText(math.floor(s[3] * 100) .. " %") end
                local col = { 0.86, 0.24, 0.26 }
                if db.plateColor == "reaction" then
                    col = s[4] >= 5 and { 0.26, 0.78, 0.32 } or (s[4] == 4 and { 0.95, 0.78, 0.22 } or col)
                elseif db.plateColor == "own" then col = db.plateCol or col end
                w.hp:SetStatusBarColor(col[1], col[2], col[3])
                if w.level then
                    local par = w.level:GetParent()
                    if par and par ~= w.frame and par ~= w.hp and par.SetShown then par:SetShown(db.plateLevel ~= false) end
                end
                prev[i] = w
            end
        end
    end
    pv:SetScript("OnShow", Preview)
    OnRefresh(Preview)
    y = y - 70
    local function Re() ns.Plates.Rebuild(); Preview() end
    local styles = { { "auto", L("Wie dein Design") } }
    for _, k in ipairs(ns.STYLE_ORDER) do
        if k ~= "ringe" then styles[#styles + 1] = { k, L(ns.Styles[k].name) } end
    end
    styles[#styles + 1] = { "block", L("Kompakt") }
    styles[#styles + 1] = { "custom", L("Eigenes Design") }
    -- zwei Reihen: erst "Wie dein Design" + die ersten drei, dann der Rest
    _, h = Choice(p, y, { styles[1], styles[2], styles[3], styles[4] },
        function() return DB().plateStyle or "auto" end, function(v) DB().plateStyle = v; Re() end); y = y - h
    _, h = Choice(p, y, { styles[5], styles[6], styles[7] },
        function() return DB().plateStyle or "auto" end, function(v) DB().plateStyle = v; Re() end); y = y - h - 4
    y = y - Label(p, L("Farbe der Leiste"), y)
    _, h = Choice(p, y, { { "design", L("Wie das Design") }, { "reaction", L("Nach Gesinnung") }, { "own", L("Eigene Farbe") } },
        function() return DB().plateColor or "design" end, function(v) DB().plateColor = v; Re() end); y = y - h
    local sw = CreateFrame("Button", nil, p, "BackdropTemplate")
    sw:SetSize(150, 22)
    sw:SetPoint("TOPLEFT", 0, y)
    sw.col = ns.Tex(sw, "ARTWORK", 1, 1, 1, 1)
    sw.col:SetSize(34, 16); sw.col:SetPoint("LEFT", 0, 0)
    sw.text = ns.Font(sw, 12, false, ""); sw.text:SetPoint("LEFT", sw.col, "RIGHT", 10, 0)
    sw.text:SetText(L("Eigene Farbe wählen"))
    sw:SetScript("OnClick", function()
        PickColor(DB().plateCol or { 0.86, 0.24, 0.26 }, function(r, g, b)
            DB().plateCol = { r, g, b }; DB().plateColor = "own"; Re(); O.Refresh()
        end)
    end)
    OnRefresh(function() local c = DB().plateCol or { 0.86, 0.24, 0.26 }; sw.col:SetVertexColor(c[1], c[2], c[3], 1) end)
    y = y - 30
    _, h = Switch(p, y, L("Namen zeigen"), nil, function() return DB().plateName ~= false end,
        function(v) DB().plateName = v; Re() end); y = y - h
    _, h = Switch(p, y, L("Stufe zeigen"), nil, function() return DB().plateLevel ~= false end,
        function(v) DB().plateLevel = v; Re() end); y = y - h
end

function O.PickTemplate(v)
    templateSel = v
    -- Klick laedt die Vorlage sofort; ungespeicherte Aenderungen werden vorher gesichert
    local cur = DB().custom
    local fresh = CU.FromTemplate(v)
    -- Farben, die du selbst geaendert hast, nimmst du in die neue Vorlage mit;
    -- alles andere (Form, Groessen, Rahmen) kommt von der neuen Vorlage
    if type(cur) == "table" then
        local base = CU.FromTemplate(cur.template or "klar")
        for k in pairs(CU.SCHEMA) do
            if k:sub(1, 3) == "col" or k == "hpClass" or k == "nameClass" or k == "pwAuto" then
                local a, b = cur[k], base[k]
                local changed
                if type(a) == "table" and type(b) == "table" then
                    changed = false
                    for i = 1, 3 do if math.abs((a[i] or 0) - (b[i] or 0)) > 0.001 then changed = true end end
                else
                    changed = (a ~= b)
                end
                if changed and a ~= nil then fresh[k] = DeepCopy(a) end
            end
        end
    end
    DB().custom = fresh
    CustomChanged(); O.Refresh()
end

local function BuildCustom()
    local p = Page("custom")
    -- Unterreiter in zwei Reihen
    local perRow = 5
    local bw = (CONTENT_W - (perRow - 1) * 6) / perRow
    for i, s in ipairs(SUBS) do
        local b = UI.Button(p, L(s[2]), bw, function() SelectSub(s[1]) end, 24)
        local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
        b:SetPoint("TOPLEFT", col * (bw + 6), -row * 30)
        b.key = s[1]
        subBtns[i] = b
    end
    -- Vorschau
    local pv = CreateFrame("Frame", nil, p, "BackdropTemplate")
    pv:SetSize(CONTENT_W, 104)
    pv:SetPoint("TOPLEFT", 0, -64)
    pv:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
    pv:SetBackdropColor(0.55, 0.45, 0.30, 0.35)   -- sandiger Grund, wie im Spiel
    pv:SetBackdropBorderColor(1, 1, 1, 0.08)
    local pvTag = ns.Font(pv, 10, false, "")
    pvTag:SetPoint("TOPLEFT", 6, -4); pvTag:SetTextColor(0.85, 0.85, 0.88)
    pvTag:SetText(L("Vorschau"))
    local unitHost = CreateFrame("Frame", nil, pv); unitHost:SetSize(250, 92); unitHost:SetPoint("LEFT", 8, -4)
    local plateHost = CreateFrame("Frame", nil, pv); plateHost:SetSize(150, 60); plateHost:SetPoint("RIGHT", -8, -4)
    local prevW, prevP
    function O.CustomPreview()
        if not pv:IsVisible() then return end
        if prevW then prevW.frame:Hide() end
        if prevP then prevP.frame:Hide() end
        local w = CU.Unit(unitHost, "player")
        local sc = math.min(1, 250 / w.width, 92 / w.height)
        w.frame:SetScale(sc)
        w.frame:ClearAllPoints(); w.frame:SetPoint("LEFT", unitHost, "LEFT", 0, 0)
        ns.NameFonts(w)
        ns.UpdateUnit(w, "player")
        prevW = w
        local pl = CU.Plate(plateHost)
        pl.frame:SetPoint("CENTER", plateHost, "CENTER", 0, -6)
        ns.UpdatePlate(pl, "player")
        pl.name:SetText(L("Steinwächter"))
        pl.level:SetText("47+")
        local c = CU.Get()
        if not CU.Get().plateColorCustom then pl.hp:SetStatusBarColor(0.90, 0.28, 0.30)
        else pl.hp:SetStatusBarColor(c.colPlate[1], c.colPlate[2], c.colPlate[3]) end
        pl.hp:SetMinMaxValues(0, 100); pl.hp:SetValue(38)
        if pl.pctText then pl.pctText:SetText("38 %") end
        local hl = c.colPlateHL
        ns.Border(pl.hp, 2, hl[1], hl[2], hl[3], 1, 2)
        prevP = pl
    end
    pv:SetScript("OnShow", function() O.CustomPreview() end)

    local function Sub(key)
        local sp = CreateFrame("Frame", nil, p)
        sp:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -180)
        sp:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 40)
        sp:Hide()
        subPages[key] = sp
        return sp
    end
    local h, y, sp

    -- Grundlage
    sp = Sub("base"); y = 0
    _, h = Switch(sp, y, L("Eigenes Design verwenden"), L("Schaltet Spieler, Ziel, Begleiter, Plaketten und Erfahrung auf deinen Baukasten-Look."),
        function() return DB().style == "custom" end,
        function(v)
            local db = DB()
            if v then
                if db.style ~= "custom" then db.lastPreset = db.style end
                db.style = "custom"
            else
                db.style = db.lastPreset or "klar"
            end
            ns.Apply()
        end); y = y - h
    y = y - Label(sp, L("Vorlage"), y)
    local names = { klar = L("Klar & flach"), segmente = L("Segmentiert"), ringe = L("Ringe"), gold = L("Gold"), klassisch = L("Klassisch") }
    local items = {}
    for _, k in ipairs(CU.TEMPLATE_ORDER) do items[#items + 1] = { k, names[k] } end
    _, h = Choice(sp, y, items, function() return templateSel or CU.Get().template or "klar" end,
        function(v) O.PickTemplate(v) end); y = y - h
    Note(sp, L("Ein Klick lädt die Vorlage sofort. Farben, die du selbst geändert hast, bleiben."), y); y = y - 36
    local reset
    reset = UI.Button(sp, L("Design zurücksetzen (auch die Farben)"), CONTENT_W, function()
        if not reset.confirm then
            reset.confirm = true
            reset.text:SetText(L("Wirklich zurücksetzen? Nochmal klicken."))
            if C_Timer and C_Timer.After then C_Timer.After(4, function()
                reset.confirm = nil; reset.text:SetText(L("Design zurücksetzen (auch die Farben)"))
            end) end
            return
        end
        reset.confirm = nil
        reset.text:SetText(L("Design zurücksetzen (auch die Farben)"))
        local cur = DB().custom
        local key = templateSel or (type(cur) == "table" and cur.template) or "klar"
        DB().custom = CU.FromTemplate(key)
        CustomChanged(); O.Refresh()
        ns.Print(string.format(L("Design auf „%s“ zurückgesetzt."), L(ns.Styles[key] and ns.Styles[key].name or key)))
    end, 26)
    reset:SetPoint("TOPLEFT", 0, y); y = y - 38
    Note(sp, L("Tipp: Erst eine Vorlage wählen, dann in den Reitern oben alles anpassen. Die Vorschau zeigt sofort, wie es aussieht."), y)

    -- Leisten
    sp = Sub("bars"); y = 0
    _, h = Slider(sp, y, L("Höhe Lebensleiste"), 8, 40, 1, CGet("hpH"), CSet("hpH"), function(v) return v .. " px" end); y = y - h
    _, h = Slider(sp, y, L("Höhe Manaleiste"), 0, 30, 1, CGet("pwH"), CSet("pwH"), function(v) return v == 0 and L("aus") or (v .. " px") end); y = y - h
    _, h = Slider(sp, y, L("Abstand zwischen den Leisten"), 0, 16, 1, CGet("gap"), CSet("gap"), function(v) return v .. " px" end); y = y - h
    y = y - Label(sp, L("Oberfläche"), y)
    _, h = Choice(sp, y, { { "flat", L("Flach") }, { "gradient", L("Tiefe") }, { "gloss", L("Glanz") }, { "segments", L("Segmente") }, { "classic", L("Klassisch") } },
        CGet("texture"), CSet("texture")); y = y - h
    _, h = Slider(sp, y, L("Anzahl Segmente"), 4, 40, 1, CGet("segCount"), CSet("segCount"), function(v) return tostring(v) end); y = y - h
    _, h = Switch(sp, y, L("Schwarzer Rand um die Leisten"), nil, CGet("barBorder"), CSet("barBorder")); y = y - h

    -- Farben
    sp = Sub("colors"); y = 0
    local half = CONTENT_W / 2 + 4
    Swatch(sp, 0, y, L("Leben"), "colHp"); Swatch(sp, half, y, L("Mana"), "colPw"); y = y - 32
    Swatch(sp, 0, y, L("Leistengrund"), "colBarBg"); Swatch(sp, half, y, L("Rahmen & Stufe"), "colBorder"); y = y - 32
    Swatch(sp, 0, y, L("Name"), "colName"); Swatch(sp, half, y, L("Hintergrund"), "colPanel"); y = y - 32
    Swatch(sp, 0, y, L("Feinde (Ziel)"), "colTarget"); y = y - 40
    _, h = Switch(sp, y, L("Leben in Klassenfarbe (Spieler)"), nil, CGet("hpClass"), CSet("hpClass")); y = y - h
    _, h = Switch(sp, y, L("Kraft nach Art färben (Mana, Wut, Energie)"), nil, CGet("pwAuto"), CSet("pwAuto")); y = y - h
    _, h = Switch(sp, y, L("Namen von Spielern in Klassenfarbe"), nil, CGet("nameClass"), CSet("nameClass")); y = y - h

    -- Rahmen
    sp = Sub("frame"); y = 0
    y = y - Label(sp, L("Rahmen"), y)
    _, h = Choice(sp, y, { { "none", L("Keiner") }, { "thin", L("Dünn") }, { "gold", L("Edel") }, { "double", L("Doppelt") }, { "classic", L("Klassisch") } },
        CGet("border"), CSet("border")); y = y - h
    _, h = Slider(sp, y, L("Rahmen-Dicke"), 1, 4, 1, CGet("borderSize"), CSet("borderSize"), function(v) return v .. " px" end); y = y - h
    _, h = Slider(sp, y, L("Innenabstand"), 0, 20, 1, CGet("pad"), CSet("pad"), function(v) return v .. " px" end); y = y - h
    _, h = Slider(sp, y, L("Hintergrund-Deckkraft"), 0, 100, 5,
        function() return math.floor(CU.Get().panelAlpha * 100 + 0.5) end,
        function(v) CU.Set("panelAlpha", v / 100); CustomChanged() end,
        function(v) return v == 0 and L("durchsichtig") or (v .. " %") end); y = y - h

    -- Texte
    sp = Sub("text"); y = 0
    local pos = { { "left", L("Links") }, { "center", L("Mitte") }, { "right", L("Rechts") }, { "off", L("Aus") } }
    local fmt = { { "percent", L("Prozent") }, { "value", L("Werte") }, { "both", L("Beides") } }
    y = y - Label(sp, L("Text in der Lebensleiste"), y)
    _, h = Choice(sp, y, pos, CGet("hpPos"), CSet("hpPos")); y = y - h
    _, h = Choice(sp, y, fmt, CGet("hpFmt"), CSet("hpFmt")); y = y - h - 6
    y = y - Label(sp, L("Text in der Manaleiste"), y)
    _, h = Choice(sp, y, pos, CGet("pwPos"), CSet("pwPos")); y = y - h
    _, h = Choice(sp, y, fmt, CGet("pwFmt"), CSet("pwFmt")); y = y - h
    Note(sp, L("Schriftart und Textgröße stellst du im Reiter „Schrift“ ein – sie gelten auch hier."), y - 6)

    -- Kopf & Bild
    sp = Sub("head"); y = 0
    _, h = Switch(sp, y, L("Name"), nil, CGet("showName"), CSet("showName")); y = y - h
    _, h = Switch(sp, y, L("Stufe"), nil, CGet("showLevel"), CSet("showLevel")); y = y - h
    _, h = Switch(sp, y, L("Klasse / Elite"), nil, CGet("showClass"), CSet("showClass")); y = y - h
    y = y - Label(sp, L("Stufe als"), y)
    _, h = Choice(sp, y, { { "box", L("Kästchen") }, { "circle", L("Kreis") }, { "text", L("„Stufe 45“") } }, CGet("levelStyle"), CSet("levelStyle")); y = y - h
    y = y - Label(sp, L("Porträt (nicht bei „Ringe“)"), y)
    _, h = Choice(sp, y, { { "off", L("Aus") }, { "round", L("Rund") }, { "square", L("Eckig") } }, CGet("portrait"), CSet("portrait")); y = y - h
    _, h = Choice(sp, y, { { "left", L("Links") }, { "right", L("Rechts") } }, CGet("portraitSide"), CSet("portraitSide")); y = y - h
    y = y - Label(sp, L("Mitte der Ringe (nur bei „Ringe“)"), y)
    _, h = Choice(sp, y, { { "portrait", L("Porträt") }, { "percent", L("Prozent") }, { "class", L("Klasse") }, { "none", L("Leer") } },
        CGet("ringCenter"), CSet("ringCenter")); y = y - h
    _, h = Switch(sp, y, L("Ziel gespiegelt"), nil, CGet("mirror"), CSet("mirror")); y = y - h

    -- Ziel (Gegner-Rahmen)
    sp = Sub("target"); y = 0
    _, h = Switch(sp, y, L("Eigene Einstellungen für den Gegner (Zielrahmen)"), L("Sonst sieht der Zielrahmen aus wie dein Spielerrahmen (gespiegelt)."),
        CGet("targetOwn"), CSet("targetOwn")); y = y - h
    _, h = Slider(sp, y, L("Breite (im Vergleich zum Spieler)"), 60, 150, 5, CGet("tWidth"), CSet("tWidth"), function(v) return v .. " %" end); y = y - h
    _, h = Slider(sp, y, L("Höhe Lebensleiste"), 8, 40, 1, CGet("tHpH"), CSet("tHpH"), function(v) return v .. " px" end); y = y - h
    _, h = Slider(sp, y, L("Höhe Manaleiste"), 0, 30, 1, CGet("tPwH"), CSet("tPwH"), function(v) return v == 0 and L("aus") or (v .. " px") end); y = y - h
    y = y - Label(sp, L("Text in der Lebensleiste"), y)
    _, h = Choice(sp, y, pos, CGet("tHpPos"), CSet("tHpPos")); y = y - h
    _, h = Choice(sp, y, fmt, CGet("tHpFmt"), CSet("tHpFmt")); y = y - h
    Swatch(sp, 0, y, L("Rahmenfarbe"), "colTargetBorder"); Swatch(sp, half, y, L("Farbe für Feinde"), "colTarget"); y = y - 32
    _, h = Switch(sp, y, L("Elite gold, Selten blau am Rahmen"), nil, CGet("tEliteEdge"), CSet("tEliteEdge")); y = y - h

    -- Plaketten
    sp = Sub("plates"); y = 0
    _, h = Slider(sp, y, L("Breite"), 70, 220, 2, CGet("plateW"), CSet("plateW"), function(v) return v .. " px" end); y = y - h
    _, h = Slider(sp, y, L("Höhe"), 4, 24, 1, CGet("plateH"), CSet("plateH"), function(v) return v .. " px" end); y = y - h
    y = y - Label(sp, L("Oberfläche"), y)
    _, h = Choice(sp, y, { { "flat", L("Flach") }, { "gradient", L("Tiefe") }, { "gloss", L("Glanz") }, { "segments", L("Segmente") }, { "classic", L("Klassisch") } },
        CGet("plateTexture"), CSet("plateTexture")); y = y - h
    y = y - Label(sp, L("Prozent in der Leiste"), y)
    _, h = Choice(sp, y, pos, CGet("platePct"), CSet("platePct")); y = y - h
    _, h = Switch(sp, y, L("Schwarzer Rand"), nil, CGet("plateBorder"), CSet("plateBorder")); y = y - h
    _, h = Switch(sp, y, L("Eigene Farbe für Feinde"), L("Freundliche bleiben grün, neutrale gelb."), CGet("plateColorCustom"), CSet("plateColorCustom")); y = y - h
    Swatch(sp, 0, y, L("Leistenfarbe"), "colPlate"); Swatch(sp, half, y, L("Ziel-Rahmen"), "colPlateHL")

    -- Erfahrung
    sp = Sub("xp"); y = 0
    _, h = Switch(sp, y, L("Blizzard-Erfahrungsleiste ausblenden"), L("Die alte Leiste unten über den Aktionsleisten. Lässt sich jederzeit wieder einschalten."),
        function() return DB().hideBlizzXP end, function(v) DB().hideBlizzXP = v; ns.Frames.BlizzXP() end); y = y - h
    _, h = Slider(sp, y, L("Breite"), 0, 1000, 20,
        function() return DB().xpWidth or 0 end,
        function(v) DB().xpWidth = v; CustomChanged() end,
        function(v) return v == 0 and L("automatisch") or (v .. " px") end); y = y - h
    _, h = Slider(sp, y, L("Höhe"), 2, 20, 1, CGet("xpH"), CSet("xpH"), function(v) return v .. " px" end); y = y - h
    y = y - Label(sp, L("Texte"), y)
    _, h = Choice(sp, y, { { "above", L("Darüber") }, { "below", L("Darunter") }, { "inside", L("In der Leiste") }, { "off", L("Aus") } },
        CGet("xpText"), CSet("xpText")); y = y - h
    y = y - Label(sp, L("Oberfläche & Striche"), y)
    _, h = Choice(sp, y, { { "flat", L("Flach") }, { "gradient", L("Tiefe") }, { "gloss", L("Glanz") }, { "classic", L("Klassisch") } }, CGet("xpTexture"), CSet("xpTexture")); y = y - h
    _, h = Choice(sp, y, { { 0, L("Keine") }, { 10, L("alle 10 %") }, { 20, L("alle 5 %") } }, CGet("xpTicks"), CSet("xpTicks")); y = y - h
    _, h = Switch(sp, y, L("Schwarzer Rand"), nil, CGet("xpBorder"), CSet("xpBorder")); y = y - h
    Swatch(sp, 0, y, L("Erfahrung"), "colXp"); Swatch(sp, half, y, L("Ruhebonus"), "colRested")

    -- Teilen
    sp = Sub("share"); y = 0
    Note(sp, L("Teile deinen Look als Code – zum Beispiel im Levelmate-Discord. Andere fügen ihn mit „Importieren“ ein und haben sofort dein Design."), y); y = y - 44
    local ex = UI.Button(sp, L("Exportieren"), CONTENT_W, function() CodeWindow("export") end, 30)
    ex:SetPoint("TOPLEFT", 0, y); y = y - 40
    local im = UI.Button(sp, L("Importieren"), CONTENT_W, function() CodeWindow("import") end, 30)
    im:SetPoint("TOPLEFT", 0, y); y = y - 40
    Note(sp, L("Ein importierter Code ersetzt dein aktuelles eigenes Design. Die fertigen Designs bleiben unverändert."), y)

    -- "Uebernehmen": eigenes Design sofort auf die echten Leisten legen
    local halfW = (CONTENT_W - 8) / 2
    local apply = UI.Button(p, L("Design übernehmen"), halfW, function()
        local db = DB()
        if db.style ~= "custom" then db.lastPreset = db.style; db.style = "custom" end
        if InCombatLockdown and InCombatLockdown() then
            ns.Print(L("Im Kampf nicht möglich – passiert gleich nach dem Kampf."))
            ns.Apply()
            return
        end
        ns.rev = (ns.rev or 0) + 1
        local ok, err = pcall(function()
            ns.Frames.Rebuild()
            ns.Plates.Rebuild()
        end)
        if ok then ns.Print(L("Eigenes Design angewendet."))
        else ns.Print("|cffff6060" .. L("Fehler") .. ":|r " .. tostring(err)) end
        O.Refresh()
    end, 30)
    apply:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
    apply:SetSelected(true)
    local saveBtn = UI.Button(p, L("Als Design speichern"), halfW, function() AskName() end, 30)
    saveBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
    p:SetScript("OnShow", function() CustomFromActive(); SelectSub(curSub); O.CustomPreview(); O.Refresh() end)
    OnRefresh(function() if pv:IsVisible() then O.CustomPreview() end end)
end

---------------------------------------------------------------------------
-- Fenster mit Reitern
---------------------------------------------------------------------------
local TABS = {
    { "design", "Design" }, { "mine", "Meine Designs" }, { "custom", "Eigenes Design" }, { "bars", "Leisten" }, { "font", "Schrift" }, { "auras", "Auren" }, { "xp", "Erfahrung" },
    { "enemies", "Gegner" }, { "position", "Position" },
}

local function Select(key)
    current = key
    for k, p in pairs(pages) do if k == key then p:Show() else p:Hide() end end
    for _, t in ipairs(tabs) do
        local on = (t.key == key)
        t.mark:SetShown(on)
        t.bg:SetVertexColor(on and GOLD[1] or 1, on and GOLD[2] or 1, on and GOLD[3] or 1, on and 0.09 or 0)
        t.text:SetTextColor(on and GOLD[1] or 0.8, on and GOLD[2] or 0.8, on and GOLD[3] or 0.82)
    end
    O.Refresh()
end

local function Build()
    win = UI.Window("LevelmateBarsOptions", WIN_W, WIN_H, "")
    win.title:Hide()
    -- Seitenleiste
    local side = ns.Tex(win, "BACKGROUND", 0.04, 0.045, 0.055, 1)
    side:SetPoint("TOPLEFT", 1, -1)
    side:SetPoint("BOTTOMLEFT", 1, 1)
    side:SetWidth(SIDE_W)
    -- feine Goldlinie zwischen Seitenleiste und Inhalt, und unter dem Logo
    local sep = ns.Tex(win, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.18)
    sep:SetWidth(1)
    sep:SetPoint("TOPLEFT", SIDE_W + 1, -1)
    sep:SetPoint("BOTTOMLEFT", SIDE_W + 1, 1)
    local sep2 = ns.Tex(win, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.14)
    sep2:SetHeight(1)
    sep2:SetPoint("TOPLEFT", 14, -60)
    sep2:SetPoint("TOPRIGHT", win, "TOPLEFT", SIDE_W - 14, -60)
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetSize(36, 36)
    logo:SetPoint("TOPLEFT", 14, -14)
    pcall(logo.SetTexture, logo, "Interface\\AddOns\\LevelmateBars\\Media\\Logo")
    local name = ns.Font(win, 13, false, "")
    name:SetPoint("LEFT", logo, "RIGHT", 8, 6)
    name:SetText("|cfff2c14eLevelmate|r")
    local name2 = ns.Font(win, 13, false, "")
    name2:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -1)
    name2:SetText("Bars  |cff7d7f86v" .. ns.version .. "|r")
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, win)
        b:SetSize(SIDE_W, 32)
        b:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -70 - (i - 1) * 34)
        b.bg = ns.Tex(b, "BACKGROUND", 1, 1, 1, 0)
        b.bg:SetAllPoints()
        b.mark = ns.Tex(b, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
        b.mark:SetSize(3, 22)
        b.mark:SetPoint("LEFT", 0, 0)
        b.text = ns.Font(b, 12, false, "")
        b.text:SetPoint("LEFT", 16, 0)
        b.text:SetText(L(t[2]))
        b.key = t[1]
        b:SetScript("OnClick", function() Select(t[1]) end)
        b:SetScript("OnEnter", function(self) if current ~= self.key then self.bg:SetVertexColor(1, 1, 1, 0.04) end end)
        b:SetScript("OnLeave", function(self) if current ~= self.key then self.bg:SetVertexColor(1, 1, 1, 0) end end)
        tabs[i] = b
    end
    local help = ns.Font(win, 10, false, "")
    help:SetPoint("BOTTOMLEFT", 14, 14)
    help:SetWidth(SIDE_W - 20)
    help:SetJustifyH("LEFT")
    help:SetTextColor(0.5, 0.52, 0.56)
    help:SetText("/lmb\n" .. L("Rechtsklick auf den Minimap-Knopf: verschieben"))
    -- Seitentitel rechts oben
    win.pageTitle = ns.Font(win, 16, false, "")
    win.pageTitle:SetPoint("TOPLEFT", SIDE_W + 16, -16)
    win.pageTitle:SetTextColor(0.95, 0.95, 0.97)
    win.pageTitle:SetText("Levelmate Bars")

    BuildDesign(); BuildMine(); BuildCustom(); BuildBars(); BuildFont(); BuildAuras(); BuildXP(); BuildEnemies(); BuildPosition()
    win:SetScript("OnShow", function() Select(current) end)
end

function O.Refresh()
    if not win or not win:IsShown() then return end
    for _, fn in ipairs(refreshers) do pcall(fn) end
end

function O.Toggle()
    if not win then Build() end
    if win:IsShown() then win:Hide() else win:Show(); Select(current) end
end

function O.Show(key)
    if not win then Build() end
    if key then current = key end
    win:Show(); Select(current)
end
