-- Levelmate Bars: Design-Auswahl (beim ersten Start und mit /lmb auswahl)
-- Drei Karten nebeneinander, jede mit echter Vorschau deines Charakters und einer
-- Ziel-Plakette. Ein Klick auf "Auswählen" stellt das Design um.
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L

---------------------------------------------------------------------------
-- kleine UI-Bausteine (auch fuer den Editor)
---------------------------------------------------------------------------
local UI = {}
ns.UI = UI
local GOLD = ns.GOLD

function UI.Window(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.065, 0.08, 0.97)
    f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
    -- weicher Schatten rund ums Fenster (ein paar halbdurchsichtige Ringe)
    for i = 1, 6 do
        local s = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        s:SetColorTexture(0, 0, 0, 0.11 - i * 0.015)
        s:SetPoint("TOPLEFT", -i * 2, i * 2)
        s:SetPoint("BOTTOMRIGHT", i * 2, -i * 2)
    end
    -- feine helle Kante oben
    local hl = f:CreateTexture(nil, "BORDER")
    hl:SetColorTexture(1, 1, 1, 0.06)
    hl:SetHeight(1)
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("TOPRIGHT", -1, -1)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = ns.Font(f, 16, false, "")
    f.title:SetPoint("TOPLEFT", 16, -14)
    f.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    f.title:SetText(title)
    local x = CreateFrame("Button", nil, f)
    x:SetSize(22, 22)
    x:SetPoint("TOPRIGHT", -8, -8)
    x.t = ns.Font(x, 16, false, "")
    x.t:SetPoint("CENTER")
    x.t:SetText("×")
    x.t:SetTextColor(0.7, 0.7, 0.72)
    x:SetScript("OnEnter", function() x.t:SetTextColor(1, 1, 1) end)
    x:SetScript("OnLeave", function() x.t:SetTextColor(0.7, 0.7, 0.72) end)
    x:SetScript("OnClick", function() f:Hide() end)
    f.close = x
    if UISpecialFrames then table.insert(UISpecialFrames, name) end
    f:Hide()
    return f
end

function UI.Button(parent, label, w, onClick, h)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h or 24)
    b:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
    b.text = ns.Font(b, 11, false, "")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    function b:SetSelected(on)
        self.selected = on
        if on then
            self:SetBackdropColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
            self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
            self.text:SetTextColor(0.08, 0.06, 0.02)
        else
            self:SetBackdropColor(1, 1, 1, 0.03)
            self:SetBackdropBorderColor(0.4, 0.4, 0.45, 0.7)
            self.text:SetTextColor(0.88, 0.88, 0.9)
        end
    end
    b:SetScript("OnEnter", function(self)
        if not self.selected then
            self:SetBackdropColor(1, 1, 1, 0.08)
            self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.8)
        end
    end)
    b:SetScript("OnLeave", function(self)
        if not self.selected then
            self:SetBackdropColor(1, 1, 1, 0.03)
            self:SetBackdropBorderColor(0.4, 0.4, 0.45, 0.7)
        end
    end)
    b:SetScript("OnClick", onClick)
    b:SetSelected(false)
    return b
end

---------------------------------------------------------------------------
-- Auswahl-Fenster
---------------------------------------------------------------------------
local Picker = {}
ns.Picker = Picker
local win
local cards = {}
local CARD_W, CARD_H = 262, 300

local function BuildPreview(card, key)
    if card.preview then card.preview.frame:Hide() end
    if card.plate then card.plate.frame:Hide() end
    local st = ns.Styles[key]
    local holder = card.previewHolder
    local w = st.Unit(holder, "player")
    ns.NameFonts(w)
    local sc = math.min(1, (CARD_W - 24) / w.width, 140 / w.height)
    w.frame:SetScale(sc)
    w.frame:ClearAllPoints()
    w.frame:SetPoint("CENTER", holder, "CENTER", 0, 0)
    ns.UpdateUnit(w, "player")
    card.preview = w
    -- Beispiel: anvisierter Gegner
    -- Ringe-Design: Gegner bekommen die schlichte Leiste (wie im Spiel)
    local pst = (key == "ringe") and ns.Styles.klar or st
    local p = pst.Plate(card.plateHolder)
    p.frame:SetPoint("CENTER", card.plateHolder, "CENTER", 0, -4)
    ns.UpdatePlate(p, "player")
    p.name:SetText(p.upper and string.upper(L("Steinwächter")) or L("Steinwächter"))
    p.level:SetText("47+")
    if not p.levelDark then p.level:SetTextColor(1, 0.5, 0.35) end
    p.hp:SetStatusBarColor(0.90, 0.28, 0.30)
    p.hp:SetMinMaxValues(0, 100); p.hp:SetValue(38)
    if p.pctText then p.pctText:SetText("38 %") end
    local bd = ns.Border(p.hp, 2, GOLD[1], GOLD[2], GOLD[3], 1, 2)
    bd:Show()
    card.plate = p
end

local function Refresh()
    if not win then return end
    local cur = ns.DB().style
    for _, key in ipairs(ns.STYLE_ORDER) do
        local c = cards[key]
        BuildPreview(c, key)
        local on = (cur == key)
        c:SetBackdropBorderColor(on and GOLD[1] or 0.3, on and GOLD[2] or 0.3, on and GOLD[3] or 0.34, on and 1 or 0.8)
        c.button.text:SetText(on and L("Ausgewählt") or L("Auswählen"))
        c.button:SetSelected(on)
    end
end
Picker.Refresh = Refresh

local function Choose(key)
    local db = ns.DB()
    db.style = key
    ns.firstRun = false
    ns.Apply()
    Refresh()
    ns.Print(string.format(L("Design gewählt: %s. Feinschliff mit /lmb"), L(ns.Styles[key].name)))
    -- direkt danach anordnen lassen
    local function Next()
        if win then win:Hide() end
        if ns.Frames and not ns.Frames.unlocked then ns.Frames.SetUnlocked(true) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.6, Next) else Next() end
end

local function Build()
    local n = #ns.STYLE_ORDER
    local WW = n * CARD_W + (n + 1) * 16
    win = UI.Window("LevelmateBarsPicker", WW, CARD_H + 92, L("Levelmate Bars – wähle deinen Look"))
    -- auf kleineren Bildschirmen passend verkleinern, damit alle Karten im Fenster bleiben
    local uw = UIParent and UIParent:GetWidth()
    if uw and uw > 0 and WW > uw - 40 then win:SetScale((uw - 40) / WW) end
    for i, key in ipairs(ns.STYLE_ORDER) do
        local st = ns.Styles[key]
        local c = CreateFrame("Frame", nil, win, "BackdropTemplate")
        c:SetSize(CARD_W, CARD_H)
        c:SetPoint("TOPLEFT", win, "TOPLEFT", 16 + (i - 1) * (CARD_W + 16), -48)
        c:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
        c:SetBackdropColor(0.09, 0.095, 0.115, 1)
        c.name = ns.Font(c, 14, false, "")
        c.name:SetPoint("TOPLEFT", 12, -12)
        c.name:SetText(i .. " · " .. L(st.name))
        c.desc = ns.Font(c, 11, false, "")
        c.desc:SetPoint("TOPLEFT", 12, -32)
        c.desc:SetWidth(CARD_W - 24)
        c.desc:SetJustifyH("LEFT")
        c.desc:SetTextColor(0.65, 0.67, 0.72)
        c.desc:SetText(L(st.desc))
        c.previewHolder = CreateFrame("Frame", nil, c)
        c.previewHolder:SetSize(CARD_W - 24, 150)
        c.previewHolder:SetPoint("TOP", c, "TOP", 0, -56)
        c.plateHolder = CreateFrame("Frame", nil, c)
        c.plateHolder:SetSize(CARD_W - 24, 40)
        c.plateHolder:SetPoint("TOP", c.previewHolder, "BOTTOM", 0, -4)
        c.button = UI.Button(c, L("Auswählen"), CARD_W - 24, function() Choose(key) end, 28)
        c.button:SetPoint("BOTTOM", c, "BOTTOM", 0, 12)
        cards[key] = c
    end
    win.foot = ns.Font(win, 11, false, "")
    win.foot:SetPoint("BOTTOM", win, "BOTTOM", 0, 16)
    win.foot:SetTextColor(0.6, 0.62, 0.66)
    win.foot:SetText(L("Du kannst das jederzeit ändern: /lmb"))
    win:SetScript("OnHide", function()
        -- erster Start und nichts gewaehlt: Standard merken, damit die Auswahl nicht jedes Mal kommt
        local db = ns.DB()
        if not db.style then db.style = "klar"; ns.Apply() end
    end)
end

function Picker.Show()
    if not win then Build() end
    win:Show()
    Refresh()
    -- Portraets werden erst gezeichnet, wenn das Fenster wirklich sichtbar ist: kurz danach nachladen
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, function()
            for _, c in pairs(cards) do if c.preview then pcall(ns.UpdateUnit, c.preview, "player") end end
        end)
    end
end
function Picker.Hide() if win then win:Hide() end end
