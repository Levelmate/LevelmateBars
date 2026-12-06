-- Levelmate Bars: Spieler-, Ziel- und Erfahrungsleiste
--  * Spieler/Ziel sind "sichere" Knöpfe: Klick = anvisieren, Rechtsklick = Menü,
--    das Ziel blendet sich per RegisterUnitWatch selbst ein/aus (auch im Kampf).
--  * Verschieben: /lmb verschieben oder im Editor – nur außerhalb vom Kampf.
--  * Ziel-Auren (Debuffs/Buffs) und Combo-Punkte, weil der Blizzard-Zielrahmen ausgeblendet wird.
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L

local F = { unlocked = false }
ns.Frames = F
local buttons = {}
F.buttons = buttons
local xpHolder

local function StyleKey()
    local s = ns.DB().style
    return (s and ns.Styles[s]) and s or "klar"
end
F.StyleKey = StyleKey

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------
local function SavePos(key, f)
    local p, _, rp, x, y = f:GetPoint(1)
    if p then ns.DB().pos[key] = { p, rp, x, y } end
end
local function Place(key, f)
    local pos = ns.DB().pos[key] or ns.DEFAULT_POS[key]
    f:ClearAllPoints()
    -- Begleiter ohne eigene Position: buendig unter dem Spielerrahmen
    if key == "pet" and not ns.DB().pos.pet and buttons.player then
        f:SetPoint("TOPLEFT", buttons.player, "BOTTOMLEFT", 0, -8)
        return
    end
    f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
end

-- Hinweis-Fläche beim Verschieben
local function Overlay(f, label)
    local o = CreateFrame("Frame", nil, f)
    o:SetAllPoints(f)
    o:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    local t = ns.Tex(o, "OVERLAY", ns.GOLD[1], ns.GOLD[2], ns.GOLD[3], 0.18)
    t:SetAllPoints()
    ns.Border(o, 1, ns.GOLD[1], ns.GOLD[2], ns.GOLD[3], 0.9)
    o.text = ns.Font(o, 11, false, "OUTLINE")
    o.text:SetPoint("BOTTOM", o, "TOP", 0, 4)
    o.text:SetText("|cfff2c14e" .. label .. "|r – " .. L("Ziehen zum Verschieben"))
    o:Hide()
    return o
end

---------------------------------------------------------------------------
-- Knöpfe
---------------------------------------------------------------------------
local function MakeUnitButton(key, unit, label)
    local b = CreateFrame("Button", "LevelmateBars_" .. key, UIParent, "SecureUnitButtonTemplate")
    b:SetSize(220, 60)
    b:SetFrameStrata("LOW")
    b:SetAttribute("unit", unit)
    b:SetAttribute("*type1", "target")
    b:SetAttribute("*type2", "togglemenu")
    pcall(b.RegisterForClicks, b, "AnyUp")
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        if F.unlocked or (IsAltKeyDown and IsAltKeyDown()) then self:StartMoving() end
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePos(key, self)
        if key == "target" then F.AnchorBlizzAuras() end
    end)
    b:SetScript("OnEnter", function(self)
        if F.unlocked or not GameTooltip then return end
        if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self)
        else GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT") end
        pcall(GameTooltip.SetUnit, GameTooltip, unit)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b.unit, b.key = unit, key
    b.overlay = Overlay(b, label)
    -- Klick-Casting-Addons (Clique u. a.) duerfen den Rahmen kennen
    if ClickCastFrames then ClickCastFrames[b] = true end
    buttons[key] = b
    return b
end

---------------------------------------------------------------------------
-- Ziel-Auren und Combo-Punkte
---------------------------------------------------------------------------
local AURA_MAX, AURA_SIZE = 12, 24

-- Aura-Symbol mit Ablauf-Kreis und Stapelzahl (auch fuer die Plaketten)
function ns.AuraIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.back = ns.Tex(f, "BACKGROUND", 0, 0, 0, 0.8)
    f.back:SetAllPoints()
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.border = ns.Border(f, 1, 0, 0, 0, 1)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, f, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints(f.icon)
        if cd.SetReverse then cd:SetReverse(true) end
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        -- Blizzards grosse Countdown-Zahl aus (ueberlappt bei kleinen Symbolen); wir zeigen eine kleine darunter
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
        f.cd = cd
    end
    f.time = ns.Font(f, math.max(8, math.floor(size * 0.40)), false, "OUTLINE")
    f.time:SetPoint("TOP", f, "BOTTOM", 0, -1)
    f.count = ns.Font(f, math.max(9, math.floor(size * 0.42)), false, "OUTLINE")
    f.count:SetPoint("BOTTOMRIGHT", 2, -1)
    f:Hide()
    return f
end

function ns.SetAuraIcon(f, a)
    if a.icon == nil or not pcall(f.icon.SetTexture, f.icon, a.icon) then
        f.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    if a.harmful then
        if a.mine then f.border:SetColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3], 1) else f.border:SetColor(0.75, 0.15, 0.15, 1) end
    else
        f.border:SetColor(0, 0, 0, 1)
    end
    local shown = false
    if a.count ~= nil and not ns.Secret(a.count) and type(a.count) == "number" and a.count > 1 then
        f.count:SetText(a.count); shown = true
    end
    if not shown then f.count:SetText("") end
    f.expiration = a.expiration
    f.time:SetText("")
    if f.cd then
        local ok = pcall(function()
            if a.duration and a.expiration and a.duration > 0 then
                f.cd:SetCooldown(a.expiration - a.duration, a.duration); f.cd:Show()
            else
                f.cd:Hide()
            end
        end)
        if not ok then f.cd:Hide() end
    end
    f:Show()
end

-- Auren einer Einheit lesen: Liste { icon, count, duration, expiration, mine, harmful }
-- (neue und alte Schnittstelle; geheime Werte werden nur weitergereicht, nie verrechnet)
-- zweiter Rueckgabewert: true, wenn das Spiel das Lesen verweigert hat (z. B. im Kampf gesperrt)
function ns.ReadAuras(unit, filter, max, out)
    out = out or {}
    local harmful = filter:find("HARMFUL") ~= nil
    for i = 1, 40 do
        if #out >= max then break end
        local a
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not ok then return out, true end
            if not d then break end
            local src = d.sourceUnit
            local mine = d.isFromPlayerOrPlayerPet
            if mine == nil or ns.Secret(mine) then mine = (src ~= nil and not ns.Secret(src) and (src == "player" or src == "pet")) end
            if filter:find("PLAYER") then mine = true end
            a = { icon = d.icon, count = d.applications, duration = d.duration, expiration = d.expirationTime, mine = mine and true or false, harmful = harmful }
        elseif UnitAura then
            local ok, name, icon, count, _, duration, expiration, src = pcall(UnitAura, unit, i, filter)
            if not ok then return out, true end
            if not name then break end
            local mine = filter:find("PLAYER") ~= nil or (src ~= nil and not ns.Secret(src) and (src == "player" or src == "pet"))
            a = { icon = icon, count = count, duration = duration, expiration = expiration, mine = mine and true or false, harmful = harmful }
        else
            break
        end
        out[#out + 1] = a
    end
    return out
end

local function MakeAuras(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(AURA_MAX * (AURA_SIZE + 3), AURA_SIZE)
    row.icons = {}
    for i = 1, AURA_MAX do
        local f = ns.AuraIcon(row, AURA_SIZE)
        f:SetPoint("LEFT", row, "LEFT", (i - 1) * (AURA_SIZE + 3), 0)
        row.icons[i] = f
    end
    return row
end

local function UpdateAuras()
    local b = buttons.target
    local row = b and b.auras
    if not row then return end
    if F.ghostTarget then row:Hide(); return end
    row:Show()
    local unit = "target"
    if not UnitExists("target") then
        for i = 1, AURA_MAX do row.icons[i]:Hide() end
        return
    end
    -- Debuffs (deine eigenen zuerst, mit goldenem Rahmen), danach Buffs
    local deb = ns.ReadAuras(unit, "HARMFUL", AURA_MAX)
    local list = {}
    for _, a in ipairs(deb) do if a.mine then list[#list + 1] = a end end
    for _, a in ipairs(deb) do if not a.mine then list[#list + 1] = a end end
    ns.ReadAuras(unit, "HELPFUL", AURA_MAX, list)
    for i = 1, AURA_MAX do
        local a = list[i]
        if a then ns.SetAuraIcon(row.icons[i], a) else row.icons[i]:Hide() end
    end
    F.lastAuraCount = #list
end
F.UpdateAuras = UpdateAuras

---------------------------------------------------------------------------
-- Eigene Buffs/Debuffs: kleine Symbole mittig ueber dem Spielerrahmen
---------------------------------------------------------------------------
local SELF_MAX, SELF_SIZE = 12, 22
local function MakeSelfAuras(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(SELF_MAX * (SELF_SIZE + 2), SELF_SIZE)
    row.icons = {}
    for i = 1, SELF_MAX do row.icons[i] = ns.AuraIcon(row, SELF_SIZE) end
    return row
end
local function UpdateSelfAuras()
    local b = buttons.player
    local row = b and b.selfAuras
    if not row then return end
    if not ns.DB().selfAuras then row:Hide(); return end
    row:Show()
    -- Debuffs zuerst (wichtiger), dann Buffs
    local db = ns.DB()
    row:SetScale(db.selfAuraScale or 1)
    local list, fail1, fail2 = {}, false, false
    if db.selfDebuffs ~= false then list, fail1 = ns.ReadAuras("player", "HARMFUL", SELF_MAX) end
    if db.selfBuffs ~= false then _, fail2 = ns.ReadAuras("player", "HELPFUL", SELF_MAX, list) end
    -- im Kampf kann das Lesen gesperrt sein: dann den letzten Stand stehen lassen
    if fail1 or fail2 then return end
    local n = math.min(#list, SELF_MAX)
    local totalW = n * (SELF_SIZE + 4) - 4
    for i = 1, SELF_MAX do
        local f, a = row.icons[i], list[i]
        if a then
            f:ClearAllPoints()
            f:SetPoint("LEFT", row, "CENTER", -totalW / 2 + (i - 1) * (SELF_SIZE + 4), 0)
            ns.SetAuraIcon(f, a)
            if not a.harmful then f.border:SetColor(0, 0, 0, 1) end
        else
            f:Hide()
        end
    end
end
F.UpdateSelfAuras = UpdateSelfAuras

-- kleine Restzeit unter den Symbolen ("30m", "45s"); geheime Zeiten bleiben leer
local function FmtLeft(sec)
    if sec >= 3600 then return math.floor(sec / 3600 + 0.5) .. "h" end
    if sec >= 60 then return math.floor(sec / 60 + 0.5) .. "m" end
    return math.floor(sec) .. "s"
end
function F.TickAuraTimes()
    local rows = {}
    if buttons.player and buttons.player.selfAuras then rows[#rows + 1] = buttons.player.selfAuras end
    if buttons.target and buttons.target.auras then rows[#rows + 1] = buttons.target.auras end
    local now = GetTime and GetTime() or 0
    for _, row in ipairs(rows) do
        for _, f in ipairs(row.icons) do
            if f:IsShown() and f.expiration then
                local ok, left = pcall(function()
                    if f.expiration <= 0 then return nil end
                    return f.expiration - now
                end)
                if ok and left and left > 0 then f.time:SetText(FmtLeft(left)) else f.time:SetText("") end
            end
        end
    end
end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(0.5, function() if F.ready then pcall(F.TickAuraTimes) end end)
end

---------------------------------------------------------------------------
-- Aggro: Bedrohung in % ueber dem Zielrahmen (eigene Anzeige)
---------------------------------------------------------------------------
local THREAT_COL = { [0] = { 0.7, 0.7, 0.7 }, [1] = { 1, 1, 0.47 }, [2] = { 1, 0.6, 0 }, [3] = { 1, 0, 0 } }
local function MakeThreat(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetSize(64, 18)
    t.bg = ns.Tex(t, "BACKGROUND", 0, 0, 0, 0.6)
    t.bg:SetAllPoints()
    t.border = ns.Border(t, 1, 0.7, 0.7, 0.7, 1)
    t.text = ns.Font(t, 11, false, "OUTLINE")
    t.text:SetPoint("CENTER", 0, 0)
    t:Hide()
    return t
end
local function UpdateThreat()
    local b = buttons.target
    local t = b and b.threat
    if not t then return end
    if not ns.DB().threat or not UnitExists("target") or (UnitIsFriend and ns.Plain(UnitIsFriend, "player", "target")) then t:Hide(); return end
    local ok, tanking, status, pct = pcall(UnitDetailedThreatSituation, "player", "target")
    if not ok or pct == nil then t:Hide(); return end
    if ns.Secret(pct) then
        -- geheim: nur anzeigen, keine Rechnung; im Kampf sichtbar
        if not (InCombatLockdown and InCombatLockdown()) then t:Hide(); return end
        if not pcall(t.text.SetFormattedText, t.text, "%.0f %%", pct) then t:Hide(); return end
    else
        if pct <= 0 then t:Hide(); return end
        t.text:SetText(math.floor(pct + 0.5) .. " %")
    end
    local st = (status ~= nil and not ns.Secret(status)) and status or 1
    local c = THREAT_COL[st] or THREAT_COL[1]
    t.text:SetTextColor(c[1], c[2], c[3])
    t.border:SetColor(c[1], c[2], c[3], 1)
    t:Show()
end
F.UpdateThreat = UpdateThreat

local function UpdateCombo()
    local b = buttons.target
    local c = b and b.combo
    if not c then return end
    local _, cls = UnitClass("player")
    if cls ~= "ROGUE" and cls ~= "DRUID" then c:Hide(); return end
    local pts = 0
    if GetComboPoints then pts = ns.Plain(GetComboPoints, "player", "target") or 0
    elseif UnitPower then pts = ns.Plain(UnitPower, "player", 4) or 0 end
    if pts <= 0 then c:Hide(); return end
    for i = 1, 5 do
        if i <= pts then c.dots[i]:SetVertexColor(1, 0.82, 0.25, 1) else c.dots[i]:SetVertexColor(0.2, 0.2, 0.22, 1) end
    end
    c:Show()
end

local function MakeCombo(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize(5 * 16 - 4, 6)
    c.dots = {}
    for i = 1, 5 do
        local d = ns.Tex(c, "ARTWORK", 0.2, 0.2, 0.22, 1)
        d:SetSize(12, 6)
        d:SetPoint("LEFT", c, "LEFT", (i - 1) * 16, 0)
        c.dots[i] = d
    end
    c:Hide()
    return c
end

---------------------------------------------------------------------------
-- Aktualisieren
---------------------------------------------------------------------------
function F.UpdateUnit(key)
    local b = buttons[key]
    if not b or not b.widget then return end
    local unit = b.unit
    -- beim Verschieben ohne Ziel: Vorschau mit deinen eigenen Werten
    if (key == "target" or key == "pet") and F.unlocked and not UnitExists(unit) then unit = "player" end
    ns.UpdateUnit(b.widget, unit)
end

local function MaxLevel()
    local m = GetMaxPlayerLevel and ns.Plain(GetMaxPlayerLevel) or 60
    return m or 60
end

function F.UpdateXP()
    if not xpHolder or not xpHolder.widget then return end
    local db = ns.DB()
    local lvl = ns.Plain(UnitLevel, "player") or 1
    if not db.xpBar or (lvl >= MaxLevel() and not F.unlocked) then xpHolder:Hide(); return end
    xpHolder:Show()
    ns.UpdateXP(xpHolder.widget)
end

function F.UpdateAll()
    pcall(UpdateSelfAuras)
    pcall(UpdateThreat)
    F.UpdateUnit("player")
    F.UpdateUnit("target")
    F.UpdateUnit("pet")
    UpdateAuras()
    UpdateCombo()
    F.UpdateXP()
end

---------------------------------------------------------------------------
-- Aufbauen (nach Design-/Größenwechsel) – nur außerhalb vom Kampf
---------------------------------------------------------------------------
function F.Rebuild()
    local key = StyleKey()
    local st = ns.Styles[key]
    local db = ns.DB()
    for _, k in ipairs({ "player", "target", "pet" }) do
        local b = buttons[k]
        if b then
            if b.widget then b.widget.frame:Hide() end
            local w = st.Unit(b, k)
            w.frame:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
            b.widget = w
            ns.NameFonts(w)
            b:SetSize(w.width, w.height)
            b:SetScale((db.scale or 1) * (k == "pet" and (db.petScale or 0.75) or 1))
            if b.auras then
                b.auras:ClearAllPoints()
                b.auras:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -18)
            end
            if b.combo then
                b.combo:ClearAllPoints()
                b.combo:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -6)
            end
        end
    end
    F.AnchorBlizzAuras()
    -- nach dem Neuaufbau (andere Groesse/Skalierung) noch einmal nachziehen, wenn das Layout steht
    if C_Timer and C_Timer.After then C_Timer.After(0.05, function() pcall(F.AnchorBlizzAuras) end) end
    if xpHolder then
        if xpHolder.widget then xpHolder.widget.frame:Hide() end
        local x = st.XP(xpHolder)
        x.frame:SetPoint("TOPLEFT", xpHolder, "TOPLEFT", 0, 0)
        xpHolder.widget = x
        xpHolder:SetSize(x.width, x.height)
        xpHolder:SetScale(db.scale or 1)
    end
    F.UpdateAll()
end

---------------------------------------------------------------------------
-- Verschieben
---------------------------------------------------------------------------
-- kleine Leiste oben in der Mitte, solange verschoben wird
local moveBar
local function MoveBar()
    if moveBar then return moveBar end
    local UI = ns.UI
    moveBar = CreateFrame("Frame", "LevelmateBarsMoveBar", UIParent, "BackdropTemplate")
    moveBar:SetSize(460, 64)
    moveBar:SetPoint("TOP", UIParent, "TOP", 0, -90)
    moveBar:SetFrameStrata("DIALOG")
    moveBar:SetBackdrop({ bgFile = ns.WHITE, edgeFile = ns.WHITE, edgeSize = 1 })
    moveBar:SetBackdropColor(0.06, 0.065, 0.08, 0.95)
    moveBar:SetBackdropBorderColor(ns.GOLD[1], ns.GOLD[2], ns.GOLD[3], 0.8)
    moveBar.text = ns.Font(moveBar, 12, false, "")
    moveBar.text:SetPoint("TOP", 0, -10)
    moveBar.text:SetText(L("Leisten mit der Maus an ihren Platz ziehen."))
    local done = UI.Button(moveBar, L("Fertig"), 130, function() F.SetUnlocked(false) end, 24)
    done:SetPoint("BOTTOMLEFT", 14, 10)
    done:SetSelected(true)
    local reset = UI.Button(moveBar, L("Positionen zurücksetzen"), 170, function() F.ResetPositions() end, 24)
    reset:SetPoint("BOTTOM", 0, 10)
    local opt = UI.Button(moveBar, L("Editor"), 110, function() if ns.Options then ns.Options.Toggle() end end, 24)
    opt:SetPoint("BOTTOMRIGHT", -14, 10)
    moveBar:Hide()
    return moveBar
end

function F.SetUnlocked(on)
    ns.OutOfCombat("unlock", function()
        F.unlocked = on and true or false
        if on then MoveBar():Show() elseif moveBar then moveBar:Hide() end
        -- beim Verschieben ueber allem anderen (sonst faengt z. B. die Aktionsleiste die Maus ab)
        for _, b in pairs(buttons) do
            if on then b.overlay:Show() else b.overlay:Hide() end
            b:SetFrameStrata(on and "HIGH" or "LOW")
        end
        if xpHolder then xpHolder:SetFrameStrata(on and "HIGH" or "LOW") end
        for _, k in ipairs({ "target", "pet" }) do
            local t = buttons[k]
            if t then
                if on then
                    if UnregisterUnitWatch then UnregisterUnitWatch(t) end
                    t:Show()
                else
                    if RegisterUnitWatch then RegisterUnitWatch(t) end
                    if not UnitExists(t.unit) then t:Hide() end
                end
            end
        end
        if xpHolder then
            xpHolder:EnableMouse(on and true or false)
            if on then xpHolder.overlay:Show() else xpHolder.overlay:Hide() end
        end
        F.UpdateAll()
        if not on then ns.Print(L("Gespeichert. Später verschieben: /lmb verschieben oder Alt + Ziehen.")) end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end)
end

function F.PlacePet() if buttons.pet then Place("pet", buttons.pet) end end

function F.ResetPositions()
    ns.OutOfCombat("resetpos", function()
        ns.DB().pos = {}
        for k, b in pairs(buttons) do Place(k, b) end
        F.AnchorBlizzAuras()
        if xpHolder then Place("xp", xpHolder) end
        ns.Print(L("Positionen zurückgesetzt."))
    end)
end

-- Im Kampf wird nicht verschoben
ns.On("PLAYER_REGEN_DISABLED", function()
    if F.unlocked then
        F.unlocked = false
        if moveBar then moveBar:Hide() end
        for _, b in pairs(buttons) do b.overlay:Hide() end
        if xpHolder then xpHolder:EnableMouse(false); xpHolder.overlay:Hide() end
        -- RegisterUnitWatch fuer das Ziel holt PLAYER_REGEN_ENABLED nach
        F.relock = true
    end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if F.relock then
        F.relock = false
        for _, k in ipairs({ "target", "pet" }) do
            local t = buttons[k]
            if t and RegisterUnitWatch then RegisterUnitWatch(t) end
        end
        for _, b in pairs(buttons) do b:SetFrameStrata("LOW") end
        if xpHolder then xpHolder:SetFrameStrata("LOW") end
        if ns.Options and ns.Options.Refresh then ns.Options.Refresh() end
    end
end)

---------------------------------------------------------------------------
-- Blizzard-Rahmen ausblenden
---------------------------------------------------------------------------
local hidden = CreateFrame("Frame")
hidden:Hide()
-- Ist ein Kindelement von Blizzards Zielrahmen eine Aura (Buff/Debuff)?
-- Ist ein Kindelement von Blizzards Zielrahmen eine Aura (Buff/Debuff) – oder ein
-- Behaelter, in dem Auren stecken? (je nach Spielversion liegen sie direkt am Rahmen
-- oder in einem eigenen Unterrahmen)
local function LooksLikeAura(c)
    local n = c.GetName and c:GetName()
    if n and (n:find("Buff") or n:find("Debuff") or n:find("Aura")) then return true end
    if rawget(c, "auraInstanceID") ~= nil then return true end
    if rawget(c, "Icon") ~= nil and rawget(c, "Cooldown") ~= nil then return true end
    for _, k in ipairs({ "auraPools", "buffPool", "debuffPool", "auraFrames" }) do
        if rawget(c, k) ~= nil then return true end
    end
    return false
end
local function IsAuraChild(c, depth)
    depth = depth or 0
    if LooksLikeAura(c) then return true end
    if depth < 3 and c.GetChildren then
        for _, cc in ipairs({ c:GetChildren() }) do
            if IsAuraChild(cc, depth + 1) then return true end
        end
    end
    return false
end
F.IsAuraChild = IsAuraChild

-- Blizzards Zielrahmen: Addons duerfen Gegner-Auren nicht mehr lesen ("geheim").
-- Blizzard selbst darf es -> der Rahmen bleibt aktiv, wird aber unsichtbar gemacht;
-- nur seine Buffs/Debuffs bleiben sichtbar und sitzen unter unserem Zielrahmen.
-- Blizzards Auren-Behaelter am Zielrahmen finden (neuere Spielversion:
-- TargetFrame.TargetFrameContent.TargetFrameContentContextual.Auras)
local function AuraContainer(tf)
    local ok, c = pcall(function() return tf.GetAuraContainer and tf:GetAuraContainer() end)
    if ok and c then return c end
    local ct = rawget(tf, "TargetFrameContent")
    local cx = ct and rawget(ct, "TargetFrameContentContextual")
    return cx and rawget(cx, "Auras")
end
local function IsAncestor(anc, f)
    local p = f
    for _ = 1, 8 do
        local okp, par = pcall(p.GetParent, p)
        if not okp or not par then return false end
        if par == anc then return true end
        p = par
    end
    return false
end
-- alles in "fr" unsichtbar, nur der Weg zum Auren-Behaelter bleibt sichtbar
local function GhostKeep(fr, keep, depth)
    if fr.GetRegions then
        for _, r in ipairs({ fr:GetRegions() }) do pcall(r.SetAlpha, r, 0) end
    end
    if not fr.GetChildren or depth > 6 then return end
    for _, c in ipairs({ fr:GetChildren() }) do
        if c == keep then
            pcall(c.SetAlpha, c, 1)
        elseif IsAncestor(c, keep) then
            pcall(c.SetAlpha, c, 1)
            GhostKeep(c, keep, depth + 1)
        else
            pcall(c.SetAlpha, c, 0)
            if c.EnableMouse and not InCombatLockdown() and not (c.IsProtected and c:IsProtected()) then pcall(c.EnableMouse, c, false) end
        end
    end
end

local function GhostTargetFrame()
    local tf = TargetFrame
    if not tf then return end
    if not InCombatLockdown() then pcall(tf.EnableMouse, tf, false) end
    local keep = AuraContainer(tf)
    if keep and IsAncestor(tf, keep) then
        GhostKeep(tf, keep, 0)
        F.ghostTarget = true
        return
    end
    if tf.GetRegions then
        for _, r in ipairs({ tf:GetRegions() }) do pcall(r.SetAlpha, r, 0) end
    end
    if tf.GetChildren then
        for _, c in ipairs({ tf:GetChildren() }) do
            local cn = c.GetName and c:GetName()
            if cn and cn:find("Threat") then
                -- Blizzards Bedrohungsanzeige aus: wir haben eine eigene ueber dem Zielrahmen
                pcall(c.SetAlpha, c, 0)
            elseif IsAuraChild(c) and not (cn and cn:find("ToT")) then
                -- Auren-Behaelter: sichtbar (abschaltbar), aber dessen eigene Grafik (Rahmen o. ae.) weg
                pcall(c.SetAlpha, c, 1)
                if not LooksLikeAura(c) and c.GetRegions then
                    for _, r in ipairs({ c:GetRegions() }) do pcall(r.SetAlpha, r, 0) end
                end
            else
                pcall(c.SetAlpha, c, 0)
                if c.EnableMouse and not InCombatLockdown() then pcall(c.EnableMouse, c, false) end
            end
        end
    end
    F.ghostTarget = true
end
F.GhostTargetFrame = GhostTargetFrame

-- Blizzards Auren unter unseren Zielrahmen setzen (Klassik: erste Aura 32 px ueber
-- der Unterkante des 100 px hohen Rahmens, 5 px vom linken Rand)
function F.AnchorBlizzAuras()
    if not F.ghostTarget or not TargetFrame or not buttons.target then return end
    if InCombatLockdown() then ns.OutOfCombat("anchorauras", F.AnchorBlizzAuras); return end
    -- Nicht an unseren (Addon-)Rahmen haengen, sondern feste Bildschirm-Koordinaten:
    -- ein Blizzard-Rahmen, der an einem Addon-Rahmen haengt, kann als "verunreinigt"
    -- gelten und darf dann die geheimen Gegner-Auren nicht mehr zeigen.
    local t = buttons.target
    local l, b = t:GetLeft(), t:GetBottom()
    if not l or not b then return end
    local te, fe = t:GetEffectiveScale(), TargetFrame:GetEffectiveScale()
    if not te or not fe or fe == 0 then return end
    -- Unterkante von Blizzards Rahmen auf unsere Unterkante: die Auren haengen darunter
    local okh, th = pcall(TargetFrame.GetHeight, TargetFrame)
    if not okh or type(th) ~= "number" or th <= 0 then th = 100 end
    local x, y = l * te / fe - 26, b * te / fe + th - 18
    pcall(TargetFrame.ClearAllPoints, TargetFrame)
    pcall(TargetFrame.SetPoint, TargetFrame, "TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

local function HideBlizzard()
    for _, name in ipairs({ "PlayerFrame", "ComboFrame" }) do
        local f = _G[name]
        if f then
            pcall(f.UnregisterAllEvents, f)
            pcall(f.SetParent, f, hidden)
            pcall(f.Hide, f)
        end
    end
    GhostTargetFrame()
    F.AnchorBlizzAuras()
end
---------------------------------------------------------------------------
-- Blizzards Erfahrungsleiste aus-/einblenden (nur unsichtbar, nichts wird abgebaut
-- -> laesst sich ohne /reload wieder einschalten)
---------------------------------------------------------------------------
local BLIZZ_XP = { "MainMenuExpBar", "MainMenuBarMaxLevelBar", "ExhaustionTick", "MainMenuBarExpText",
    "MainStatusTrackingBarContainer", "StatusTrackingBarManager" }
function F.BlizzXP()
    local hide = ns.DB().hideBlizzXP
    for _, name in ipairs(BLIZZ_XP) do
        local f = _G[name]
        if f and f.SetAlpha then
            pcall(f.SetAlpha, f, hide and 0 or 1)
            if f.EnableMouse and not (f.IsProtected and f:IsProtected()) then pcall(f.EnableMouse, f, not hide) end
        end
    end
end
ns.On("PLAYER_ENTERING_WORLD", function() if ns.DB().hideBlizzXP then F.BlizzXP() end end)

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function F.Init()
    if F.ready then return end
    F.ready = true
    local p = MakeUnitButton("player", "player", L("Spieler"))
    local t = MakeUnitButton("target", "target", L("Ziel"))
    t.auras = MakeAuras(t)
    t.combo = MakeCombo(t)
    t.threat = MakeThreat(t)
    t.threat:SetPoint("BOTTOM", t, "TOP", 0, 4)
    p.selfAuras = MakeSelfAuras(p)
    p.selfAuras:SetPoint("BOTTOM", p, "TOP", 0, 16)
    local pet = MakeUnitButton("pet", "pet", L("Begleiter"))
    Place("player", p)
    Place("target", t)
    Place("pet", pet)
    if RegisterUnitWatch then RegisterUnitWatch(t); RegisterUnitWatch(pet) end
    xpHolder = CreateFrame("Frame", "LevelmateBars_xp", UIParent)
    xpHolder:SetSize(440, 22)
    xpHolder:SetFrameStrata("LOW")
    xpHolder:SetMovable(true)
    xpHolder:SetClampedToScreen(true)
    xpHolder:RegisterForDrag("LeftButton")
    xpHolder:EnableMouse(false)
    xpHolder:SetScript("OnDragStart", function(self) if F.unlocked then self:StartMoving() end end)
    xpHolder:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos("xp", self) end)
    xpHolder.overlay = Overlay(xpHolder, L("Erfahrung"))
    Place("xp", xpHolder)
    F.xpHolder = xpHolder
    ns.TrackXP()
    F.Rebuild()
    if ns.DB().hideBlizzard then ns.OutOfCombat("hideblizz", HideBlizzard) end
end

local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
    "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE", "UNIT_FACTION", "UNIT_FLAGS",
    "UNIT_CLASSIFICATION_CHANGED", "UNIT_HEALTH_FREQUENT" }
for _, ev in ipairs(UNIT_EVENTS) do
    ns.On(ev, function(_, unit)
        if not F.ready then return end
        if unit == "player" then
            F.UpdateUnit("player")
            if F.unlocked and not UnitExists("target") then F.UpdateUnit("target") end
            if ev == "UNIT_POWER_UPDATE" or ev == "UNIT_POWER_FREQUENT" then UpdateCombo() end
        elseif unit == "target" then
            F.UpdateUnit("target")
        elseif unit == "pet" then
            F.UpdateUnit("pet")
        end
    end)
end
local ghostPending = false
ns.On("UNIT_AURA", function(_, unit)
    if not F.ready or unit ~= "target" then return end
    UpdateAuras()
    if F.ghostTarget and not ghostPending and C_Timer and C_Timer.After then
        ghostPending = true
        C_Timer.After(0.1, function() ghostPending = false; pcall(GhostTargetFrame) end)
    end
end)
ns.On("UNIT_AURA", function(_, unit) if F.ready and unit == "player" then UpdateSelfAuras() end end)
ns.On("PLAYER_REGEN_ENABLED", function() if F.ready then pcall(UpdateSelfAuras) end end)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() if F.ready then pcall(UpdateSelfAuras) end end)
end
for _, ev in ipairs({ "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    ns.On(ev, function() if F.ready then UpdateThreat() end end)
end
ns.On("PLAYER_TARGET_CHANGED", function()
    if not F.ready then return end
    -- Blizzard legt beim Zielwechsel ggf. neue Teile an: unsichtbar halten, Position pruefen
    if F.ghostTarget then GhostTargetFrame(); F.AnchorBlizzAuras() end
    F.UpdateUnit("target"); UpdateAuras(); UpdateCombo()
end)
for _, ev in ipairs({ "UNIT_COMBO_POINTS", "PLAYER_COMBO_POINTS" }) do
    ns.On(ev, function() if F.ready then UpdateCombo() end end)
end
ns.On("PLAYER_ENTERING_WORLD", function() if F.ready then F.UpdateAll() end end)
-- Begleiter beschworen/entlassen
ns.On("UNIT_PET", function(_, unit) if F.ready and unit == "player" then F.UpdateUnit("pet") end end)
for _, ev in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP" }) do
    ns.On(ev, function()
        if ev == "PLAYER_XP_UPDATE" then ns.TrackXP() end
        if F.ready then F.UpdateXP() end
    end)
end
-- Erfahrungs-Zeitschätzung ab und zu auffrischen
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(30, function() if F.ready then pcall(F.UpdateXP) end end)
end

---------------------------------------------------------------------------
-- Blizzards Bearbeitungsmodus: unsere Leisten lassen sich gleich mitverschieben
---------------------------------------------------------------------------
local byEditMode = false
local function EditModeEnter()
    if F.unlocked or InCombatLockdown() then return end
    byEditMode = true
    F.SetUnlocked(true)
end
local function EditModeExit()
    if byEditMode and F.unlocked then F.SetUnlocked(false) end
    byEditMode = false
end
if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Enter", EditModeEnter, F)
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", EditModeExit, F)
elseif EditModeManagerFrame and EditModeManagerFrame.HookScript then
    EditModeManagerFrame:HookScript("OnShow", EditModeEnter)
    EditModeManagerFrame:HookScript("OnHide", EditModeExit)
end

---------------------------------------------------------------------------
-- Rechtsklick-Menue: eigene Eintraege fuer Levelmate Bars
---------------------------------------------------------------------------
if Menu and Menu.ModifyMenu then
    local function AddEntries(_, root)
        if not root or not root.CreateDivider then return end
        pcall(function()
            root:CreateDivider()
            root:CreateTitle("Levelmate Bars")
            root:CreateButton(L("Leisten verschieben"), function() F.SetUnlocked(true) end)
            root:CreateButton(L("Editor öffnen"), function() if ns.Options then ns.Options.Toggle() end end)
        end)
    end
    for _, tag in ipairs({ "MENU_UNIT_SELF", "MENU_UNIT_TARGET", "MENU_UNIT_PET" }) do
        pcall(Menu.ModifyMenu, tag, AddEntries)
    end
end
