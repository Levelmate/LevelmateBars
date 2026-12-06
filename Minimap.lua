-- Levelmate Bars: Knopf am Rand der Minimap
--   Linksklick:  Menü öffnen/schließen
--   Rechtsklick: Leisten verschieben ein/aus
--   Ziehen:      Knopf am Kartenrand verschieben
local _, ns = ...
ns = ns or LevelmateBars
local L = ns.L

local MM = {}
ns.Minimap = MM
local ICON = "Interface\\AddOns\\LevelmateBars\\Media\\MinimapIcon"
local button

local function Place()
    if not button then return end
    local angle = math.rad(ns.DB().minimapAngle or 200)
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local r = (Minimap:GetWidth() / 2) + 5
    if shape == "SQUARE" then
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
        r = (Minimap:GetWidth() / 2) + 2
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end

local function Tooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cfff2c14eLevelmate Bars|r " .. ns.version)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("|cffffd100Linksklick:|r Menü"), 1, 1, 1)
    GameTooltip:AddLine(L("|cffffd100Rechtsklick:|r Leisten verschieben"), 1, 1, 1)
    GameTooltip:AddLine(L("|cffffd100Ziehen:|r Knopf verschieben"), 1, 1, 1)
    GameTooltip:Show()
end

local function Build()
    if button or not Minimap then return end
    button = CreateFrame("Button", "LevelmateBarsMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT")
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetTexture(ICON)
    icon:SetPoint("TOPLEFT", 6, -5)
    button:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            ns.DB().minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
            Place()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            if ns.Frames then ns.Frames.SetUnlocked(not ns.Frames.unlocked) end
        else
            if ns.Options then ns.Options.Toggle() end
        end
    end)
    button:SetScript("OnEnter", Tooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function MM.Update()
    Build()
    if not button then return end
    if ns.DB().minimapHidden then button:Hide() else button:Show(); Place() end
end

local registered = false
function MM.Init()
    MM.Update()
    if not registered and AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        registered = pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
            text = "Levelmate Bars",
            icon = ICON,
            notCheckable = true,
            func = function() if ns.Options then ns.Options.Toggle() end end,
            funcOnEnter = function(b) Tooltip(b) end,
            funcOnLeave = function() GameTooltip:Hide() end,
        })
    end
end

ns.On("PLAYER_LOGIN", function() pcall(MM.Init) end)
