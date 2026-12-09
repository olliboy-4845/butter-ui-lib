--[[
    Butter UI Library v2.1 (fixed)
    - Floating layer / color picker render above the window (DisplayOrder fix),
      picker no longer depends on image assets (UIGradient based)
    - Full cleanup on close: toggles are switched off (callbacks fire with false),
      all connections disconnected, floating UI destroyed, registries cleared
    - Collapsibles / sub-tabs actually contain components
    - UIStroke border mode fixed, config merge/serialize fixes, resize fixes
]]

local UILib = {}

local UIS        = game:GetService("UserInputService")
local TS         = game:GetService("TweenService")
local CoreGui    = game:GetService("CoreGui")
local RunService = game:GetService("RunService")
local HttpSvc    = game:GetService("HttpService")

local Root = CoreGui
pcall(function()
    if typeof(gethui) == "function" then
        local h = gethui()
        if h then Root = h end
    end
end)

-- ============================================================
-- THEMES
-- ============================================================
local Themes = {
    Dark = {
        Background   = Color3.fromRGB(22, 24, 28),
        Outline      = Color3.fromRGB(55, 58, 64),
        ContainerBg  = Color3.fromRGB(30, 32, 37),
        ElementBg    = Color3.fromRGB(38, 41, 48),
        ElementHover = Color3.fromRGB(48, 52, 60),
        Text         = Color3.fromRGB(245, 245, 248),
        TextMuted    = Color3.fromRGB(155, 158, 165),
        Accent       = Color3.fromRGB(0, 145, 255),
        AccentDim    = Color3.fromRGB(0, 110, 200),
        WindowRed    = Color3.fromRGB(255, 85, 85),
        WindowYellow = Color3.fromRGB(255, 200, 70),
        Handle       = Color3.fromRGB(0, 160, 255),
    },
    Light = {
        Background   = Color3.fromRGB(240, 242, 246),
        Outline      = Color3.fromRGB(200, 205, 215),
        ContainerBg  = Color3.fromRGB(228, 231, 238),
        ElementBg    = Color3.fromRGB(216, 220, 230),
        ElementHover = Color3.fromRGB(200, 205, 218),
        Text         = Color3.fromRGB(30, 34, 42),
        TextMuted    = Color3.fromRGB(90, 96, 110),
        Accent       = Color3.fromRGB(0, 120, 220),
        AccentDim    = Color3.fromRGB(0, 90, 180),
        WindowRed    = Color3.fromRGB(220, 70, 70),
        WindowYellow = Color3.fromRGB(220, 170, 50),
        Handle       = Color3.fromRGB(0, 130, 220),
    },
    Midnight = {
        Background   = Color3.fromRGB(10, 12, 20),
        Outline      = Color3.fromRGB(38, 42, 60),
        ContainerBg  = Color3.fromRGB(16, 18, 28),
        ElementBg    = Color3.fromRGB(24, 27, 40),
        ElementHover = Color3.fromRGB(34, 38, 54),
        Text         = Color3.fromRGB(230, 232, 240),
        TextMuted    = Color3.fromRGB(130, 136, 155),
        Accent       = Color3.fromRGB(120, 100, 255),
        AccentDim    = Color3.fromRGB(90, 70, 220),
        WindowRed    = Color3.fromRGB(255, 85, 85),
        WindowYellow = Color3.fromRGB(255, 200, 70),
        Handle       = Color3.fromRGB(140, 120, 255),
    },
}
UILib.Themes = Themes

local Colors = {}
for k, v in pairs(Themes.Dark) do Colors[k] = v end
UILib.Colors = Colors

local ThemeRegistry = {}
local ThemeHooks = {}

local function track(inst, prop, key)
    table.insert(ThemeRegistry, {inst = inst, prop = prop, key = key})
end

local function pruneRegistry()
    for i = #ThemeRegistry, 1, -1 do
        local e = ThemeRegistry[i]
        if not e.inst or not e.inst:IsDescendantOf(game) then
            table.remove(ThemeRegistry, i)
        end
    end
end

local function applyTheme(themeName, accentOverride)
    local t = Themes[themeName] or Themes.Dark
    for k, v in pairs(t) do Colors[k] = v end
    if accentOverride then
        Colors.Accent = accentOverride
        Colors.AccentDim = Color3.new(
            math.max(0, accentOverride.R * 0.75),
            math.max(0, accentOverride.G * 0.75),
            math.max(0, accentOverride.B * 0.75)
        )
        Colors.Handle = accentOverride
    end
    pruneRegistry()
    for _, e in ipairs(ThemeRegistry) do
        pcall(function() e.inst[e.prop] = Colors[e.key] end)
    end
    for _, hook in pairs(ThemeHooks) do pcall(hook) end
end
UILib.ApplyTheme = applyTheme

-- ============================================================
-- HELPERS
-- ============================================================
local function tween(obj, props, time, style, dir)
    return TS:Create(obj, TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
end

local function new(class, props, parent)
    local i = Instance.new(class)
    if props then
        for k, v in pairs(props) do i[k] = v end
    end
    i.Parent = parent
    return i
end

local function corner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = p
    return c
end

-- Border mode is REQUIRED: Contextual mode outlines the TEXT of buttons/labels/boxes
local function stroke(p, key, thickness)
    local s = Instance.new("UIStroke")
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Color = Colors[key or "Outline"]
    s.Thickness = thickness or 1.1
    s.Parent = p
    track(s, "Color", key or "Outline")
    return s
end

local function label(parent, text, pos, size, o)
    o = o or {}
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Text = text,
        Font = o.font or Enum.Font.GothamMedium,
        TextSize = o.size or 13,
        TextColor3 = Colors[o.key or "Text"],
        TextXAlignment = o.align or Enum.TextXAlignment.Left,
        TextTruncate = o.truncate or Enum.TextTruncate.None,
        Position = pos,
        Size = size,
        ZIndex = o.z or 1,
    }, parent)
    track(l, "TextColor3", o.key or "Text")
    return l
end

local function isUnicodeIcon(str)
    if type(str) ~= "string" then return false end
    if str:match("^rbxassetid://") or str:match("^rbxthumb://") or str:match("^http") then return false end
    return #str <= 4
end

local function makeIcon(parent, icon, size, x, y)
    size = size or 16
    if not icon then return end
    if isUnicodeIcon(icon) then
        local l = new("TextLabel", {
            Size = UDim2.new(0, size, 0, size),
            Position = UDim2.new(0, x or 14, 0, y or 10),
            BackgroundTransparency = 1,
            Text = icon,
            TextColor3 = Colors.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            ZIndex = 3,
        }, parent)
        track(l, "TextColor3", "Text")
        return l
    end
    return new("ImageLabel", {
        Size = UDim2.new(0, size, 0, size),
        Position = UDim2.new(0, x or 14, 0, y or 10),
        BackgroundTransparency = 1,
        Image = icon,
        ZIndex = 3,
    }, parent)
end

-- lets handles be called as h.Set(v) OR h:Set(v)
local function method(handle, fn)
    return function(first, ...)
        if first == handle then return fn(...) end
        return fn(first, ...)
    end
end

local function isPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- ============================================================
-- GLOBAL GUI (floating layer + notifications)
-- DisplayOrder is what makes pickers/tooltips/dialogs render ABOVE the window
-- ============================================================
local old = Root:FindFirstChild("ButterUI_Global")
if old then old:Destroy() end

local Master = new("ScreenGui", {
    Name = "ButterUI_Global",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 1000,
    IgnoreGuiInset = true,
}, Root)

local FloatingLayer = new("Frame", {
    Name = "FloatingLayer",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 500,
}, Master)

local NotifContainer = new("Frame", {
    Name = "NotifContainer",
    Size = UDim2.new(0, 300, 1, -20),
    Position = UDim2.new(1, -310, 0, 10),
    BackgroundTransparency = 1,
    ZIndex = 400,
}, Master)
new("UIListLayout", {
    Padding = UDim.new(0, 10),
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
    SortOrder = Enum.SortOrder.LayoutOrder,
}, NotifContainer)

local NotifIcons = {
    info    = {glyph = "i", color = Color3.fromRGB(0, 145, 255)},
    success = {glyph = "OK", color = Color3.fromRGB(60, 200, 100)},
    warning = {glyph = "!", color = Color3.fromRGB(255, 200, 70)},
    error   = {glyph = "x", color = Color3.fromRGB(255, 85, 85)},
}

local function notifyTyped(title, text, duration, ntype)
    task.spawn(function()
        duration = duration or 4
        local iconData = NotifIcons[ntype or "info"] or NotifIcons.info

        local card = new("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            BackgroundColor3 = Colors.Background,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 401,
        }, NotifContainer)
        corner(card, 8)
        local st = Instance.new("UIStroke")
        st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        st.Color = Colors.Outline
        st.Thickness = 1.2
        st.Transparency = 1
        st.Parent = card

        new("Frame", {Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = iconData.color, BorderSizePixel = 0, ZIndex = 402}, card)

        local iconLbl = new("TextLabel", {
            Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(0, 10, 0, 8),
            BackgroundTransparency = 1, Text = iconData.glyph, TextColor3 = iconData.color,
            Font = Enum.Font.GothamBold, TextSize = 13, TextTransparency = 1, ZIndex = 402,
        }, card)
        local titleLbl = new("TextLabel", {
            Size = UDim2.new(1, -44, 0, 22), Position = UDim2.new(0, 36, 0, 6),
            BackgroundTransparency = 1, Text = title, TextColor3 = Colors.Text,
            Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
            TextTransparency = 1, ZIndex = 402,
        }, card)
        local descLbl = new("TextLabel", {
            Size = UDim2.new(1, -44, 1, -30), Position = UDim2.new(0, 36, 0, 26),
            BackgroundTransparency = 1, Text = text, TextColor3 = Colors.TextMuted,
            Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            TextTransparency = 1, ZIndex = 402,
        }, card)

        tween(card, {Size = UDim2.new(1, 0, 0, 68)}, 0.28, Enum.EasingStyle.Quint):Play()
        task.wait(0.08)
        tween(card, {BackgroundTransparency = 0}):Play()
        tween(st, {Transparency = 0}):Play()
        tween(titleLbl, {TextTransparency = 0}):Play()
        tween(descLbl, {TextTransparency = 0}):Play()
        tween(iconLbl, {TextTransparency = 0}):Play()

        task.delay(duration, function()
            if not card.Parent then return end
            tween(titleLbl, {TextTransparency = 1}, 0.12):Play()
            tween(descLbl, {TextTransparency = 1}, 0.12):Play()
            tween(iconLbl, {TextTransparency = 1}, 0.12):Play()
            tween(card, {BackgroundTransparency = 1}, 0.15):Play()
            tween(st, {Transparency = 1}, 0.15):Play()
            local ct = tween(card, {Size = UDim2.new(1, 0, 0, 0)}, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
            ct.Completed:Connect(function() card:Destroy() end)
            ct:Play()
        end)
    end)
end

function UILib:Notification(title, text, duration, ntype)
    notifyTyped(title, text, duration, ntype or "info")
end

local configNotifCount = 0
local function configNotif(title, text, ntype)
    configNotifCount = configNotifCount + 1
    if configNotifCount <= 3 then
        notifyTyped(title, text, 4, ntype)
    else
        warn(string.format("[ButterUI] %s: %s", title, text))
    end
end

-- ============================================================
-- TOOLTIPS (auto-flip)
-- ============================================================
local function attachTooltip(target, text)
    if not text or text == "" then return end
    local tip
    local function kill()
        if tip then tip:Destroy(); tip = nil end
    end
    target.MouseEnter:Connect(function()
        kill()
        local t = new("TextLabel", {
            BackgroundColor3 = Colors.ContainerBg, TextColor3 = Colors.Text,
            Font = Enum.Font.Gotham, TextSize = 11, Text = text,
            AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(0, 0, 0, 0),
            BorderSizePixel = 0, ZIndex = 600, Visible = false,
        }, FloatingLayer)
        tip = t
        corner(t, 4)
        local s = Instance.new("UIStroke")
        s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        s.Color = Colors.Outline
        s.Parent = t
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
            PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3),
        }, t)

        RunService.RenderStepped:Wait() -- let AutomaticSize resolve
        if tip ~= t or not t.Parent or not target.Parent then return end
        local abs, size = target.AbsolutePosition, target.AbsoluteSize
        local vp = workspace.CurrentCamera.ViewportSize
        local tx = abs.X + (size.X - t.AbsoluteSize.X) / 2
        local ty = abs.Y - t.AbsoluteSize.Y - 6
        if ty < 4 then ty = abs.Y + size.Y + 6 end
        tx = math.clamp(tx, 4, math.max(4, vp.X - t.AbsoluteSize.X - 4))
        t.Position = UDim2.new(0, tx, 0, ty)
        t.Visible = true
    end)
    target.MouseLeave:Connect(kill)
    target.Destroying:Connect(kill)
end

-- ============================================================
-- DIALOGS
-- ============================================================
local function makeDialog(height)
    local shield = new("TextButton", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.6, Text = "", AutoButtonColor = false,
        BorderSizePixel = 0, ZIndex = 700,
    }, FloatingLayer)
    local box = new("Frame", {
        Size = UDim2.new(0, 340, 0, height),
        Position = UDim2.new(0.5, -170, 0.5, -height / 2),
        BackgroundColor3 = Colors.Background, BorderSizePixel = 0, ZIndex = 701,
    }, shield)
    corner(box, 10)
    local s = Instance.new("UIStroke")
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Color = Colors.Outline; s.Thickness = 1.2; s.Parent = box
    return shield, box
end

function UILib:Confirm(title, text, onYes, onNo)
    local shield, box = makeDialog(160)
    new("TextLabel", {
        Size = UDim2.new(1, -24, 0, 28), Position = UDim2.new(0, 12, 0, 10),
        BackgroundTransparency = 1, Text = title, TextColor3 = Colors.Text,
        Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 702,
    }, box)
    new("TextLabel", {
        Size = UDim2.new(1, -24, 0, 50), Position = UDim2.new(0, 12, 0, 42),
        BackgroundTransparency = 1, Text = text, TextColor3 = Colors.TextMuted,
        Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 702,
    }, box)
    local function mkBtn(x, txt, col, cb)
        local b = new("TextButton", {
            Size = UDim2.new(0.5, -18, 0, 34), Position = UDim2.new(x, x == 0 and 12 or 6, 1, -48),
            BackgroundColor3 = col, Text = txt, TextColor3 = Colors.Text,
            Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false,
            BorderSizePixel = 0, ZIndex = 702,
        }, box)
        corner(b, 6)
        b.MouseButton1Click:Connect(function()
            shield:Destroy()
            if cb then cb() end
        end)
    end
    mkBtn(0, "Confirm", Colors.Accent, onYes)
    mkBtn(0.5, "Cancel", Colors.ElementBg, onNo)
end

function UILib:Prompt(title, placeholder, onConfirm)
    local shield, box = makeDialog(150)
    new("TextLabel", {
        Size = UDim2.new(1, -24, 0, 28), Position = UDim2.new(0, 12, 0, 10),
        BackgroundTransparency = 1, Text = title, TextColor3 = Colors.Text,
        Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 702,
    }, box)
    local tb = new("TextBox", {
        Size = UDim2.new(1, -24, 0, 34), Position = UDim2.new(0, 12, 0, 46),
        BackgroundColor3 = Colors.ElementBg, PlaceholderText = placeholder or "Type...",
        PlaceholderColor3 = Colors.TextMuted, Text = "", TextColor3 = Colors.Text,
        Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
        BorderSizePixel = 0, ZIndex = 702,
    }, box)
    corner(tb, 5)
    local ts = Instance.new("UIStroke"); ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ts.Color = Colors.Outline; ts.Parent = tb
    local submit = new("TextButton", {
        Size = UDim2.new(1, -24, 0, 32), Position = UDim2.new(0, 12, 1, -44),
        BackgroundColor3 = Colors.Accent, Text = "OK", TextColor3 = Colors.Text,
        Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false,
        BorderSizePixel = 0, ZIndex = 702,
    }, box)
    corner(submit, 5)
    local function done()
        local val = tb.Text
        shield:Destroy()
        if onConfirm then onConfirm(val) end
    end
    submit.MouseButton1Click:Connect(done)
    tb.FocusLost:Connect(function(enter) if enter then done() end end)
    tb:CaptureFocus()
end

-- ============================================================
-- KEY SYSTEM
-- ============================================================
function UILib:KeySystem(expectedKey, onSuccess)
    local sg = new("ScreenGui", {
        Name = "ButterUI_KeyShield", ResetOnSpawn = false, DisplayOrder = 2000,
        IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, Root)
    local kf = new("Frame", {
        Size = UDim2.new(0, 340, 0, 150), Position = UDim2.new(0.5, -170, 0.5, -75),
        BackgroundColor3 = Colors.Background, BorderSizePixel = 0,
    }, sg)
    corner(kf, 10)
    local st = Instance.new("UIStroke"); st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    st.Color = Colors.Outline; st.Thickness = 1.2; st.Parent = kf

    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Text = "Key Verification",
        TextColor3 = Colors.Text, Font = Enum.Font.GothamBold, TextSize = 14,
    }, kf)
    local tb = new("TextBox", {
        Size = UDim2.new(1, -32, 0, 34), Position = UDim2.new(0, 16, 0, 48),
        BackgroundColor3 = Colors.ElementBg, PlaceholderText = "Enter security key...",
        PlaceholderColor3 = Colors.TextMuted, Text = "", TextColor3 = Colors.Text,
        Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0,
    }, kf)
    corner(tb, 6)
    local ts = Instance.new("UIStroke"); ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ts.Color = Colors.Outline; ts.Parent = tb
    local sub = new("TextButton", {
        Size = UDim2.new(1, -32, 0, 34), Position = UDim2.new(0, 16, 0, 96),
        BackgroundColor3 = Colors.Accent, Text = "Verify", TextColor3 = Colors.Text,
        Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false, BorderSizePixel = 0,
    }, kf)
    corner(sub, 6)
    sub.MouseEnter:Connect(function() tween(sub, {BackgroundColor3 = Colors.AccentDim}):Play() end)
    sub.MouseLeave:Connect(function() tween(sub, {BackgroundColor3 = Colors.Accent}):Play() end)
    local function verify()
        if tb.Text == expectedKey then
            sg:Destroy()
            onSuccess()
        else
            tb.Text = ""
            tb.PlaceholderText = "Invalid key — try again"
            tb.PlaceholderColor3 = Colors.WindowRed
        end
    end
    sub.MouseButton1Click:Connect(verify)
    tb.FocusLost:Connect(function(enter) if enter then verify() end end)
end

-- ============================================================
-- CONFIG SYSTEM
-- ============================================================
local CONFIG_DIR  = "ButterUI"
local CONFIG_PATH = CONFIG_DIR .. "/config.json"

local function readConfigFile()
    local ok, data = pcall(function()
        if isfile and isfile(CONFIG_PATH) then return readfile(CONFIG_PATH) end
        return nil
    end)
    if not ok then return nil, "read error" end
    if not data then return nil, "no config file yet" end
    local ok2, decoded = pcall(HttpSvc.JSONDecode, HttpSvc, data)
    if not ok2 then return nil, "corrupt config file" end
    return decoded
end

local function writeConfigFile(tbl)
    pcall(function()
        if isfolder and makefolder and not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    end)
    local ok, encoded = pcall(HttpSvc.JSONEncode, HttpSvc, tbl)
    if not ok then return false, encoded end
    if not writefile then return false, "writefile unavailable" end
    local ok2, err = pcall(writefile, CONFIG_PATH, encoded)
    if not ok2 then return false, err end
    return true
end

local GlobalState = {}
local function registerState(key, getter, setter)
    GlobalState[key] = {get = getter, set = setter}
end

local function encodeValue(v)
    if typeof(v) == "Color3" then return {__c3 = {v.R, v.G, v.B}} end
    if typeof(v) == "EnumItem" then return {__key = v.Name} end
    return v
end
local function decodeValue(v)
    if type(v) == "table" then
        if v.__c3 then return Color3.new(v.__c3[1], v.__c3[2], v.__c3[3]) end
        if v.__key then return Enum.KeyCode[v.__key] end
    end
    return v
end

function UILib:SaveConfig(presetName)
    configNotifCount = 0
    presetName = presetName or "default"
    local snapshot = {}
    for k, v in pairs(GlobalState) do
        local ok, val = pcall(v.get)
        if ok then
            if val ~= nil then snapshot[k] = encodeValue(val) end
        else
            configNotif("Config Save", "Failed reading state: " .. k, "error")
        end
    end
    -- merge so other presets survive
    local existing = readConfigFile() or {}
    existing.presets = existing.presets or {}
    existing.presets[presetName] = snapshot
    local ok, err = writeConfigFile(existing)
    if not ok then
        configNotif("Config Save", "Write failed: " .. tostring(err), "error")
        return false
    end
    notifyTyped("Config Saved", "Preset: " .. presetName, 3, "success")
    return true
end

function UILib:LoadConfig(presetName)
    configNotifCount = 0
    presetName = presetName or "default"
    local data, err = readConfigFile()
    if not data then
        configNotif("Config Load", "Failed: " .. tostring(err), "error")
        return false
    end
    local snap = (data.presets or {})[presetName]
    if not snap then
        configNotif("Config Load", "Preset '" .. presetName .. "' not found", "warning")
        return false
    end
    local applied = 0
    for k, raw in pairs(snap) do
        local st = GlobalState[k]
        if st then
            local ok = pcall(st.set, decodeValue(raw))
            if ok then applied = applied + 1 else configNotif("Config Load", "Apply failed: " .. k, "error") end
        else
            configNotif("Config Load", "Unknown key: " .. tostring(k), "warning")
        end
    end
    notifyTyped("Config Loaded", "Preset: " .. presetName .. " (" .. applied .. " applied)", 3, "success")
    return true
end

-- ============================================================
-- WINDOW
-- ============================================================
local function newContainer(getParent)
    local c = {ready = false, queue = {}, getParent = getParent}
    function c.defer(fn)
        if c.ready then fn() else table.insert(c.queue, fn) end
    end
    function c.flush()
        if c.ready then return end
        c.ready = true
        local q = c.queue
        c.queue = {}
        for _, fn in ipairs(q) do fn() end
    end
    return c
end

function UILib:Unload()
    if UILib.ActiveWindow then pcall(function() UILib.ActiveWindow:Destroy(true) end) end
    Master:Destroy()
end

function UILib:CreateWindow(windowTitle)
    windowTitle = windowTitle or "Butter UI"

    if UILib.ActiveWindow then
        pcall(function() UILib.ActiveWindow:Destroy(true) end)
        notifyTyped("Butter UI", "Previous window was replaced.", 3, "warning")
    end
    local stale = Root:FindFirstChild("ButterUI")
    if stale then stale:Destroy() end

    -- ---------- cleanup bookkeeping ----------
    local maid = {}
    local function give(c) table.insert(maid, c) return c end
    local function cleanMaid()
        for _, c in ipairs(maid) do
            pcall(function()
                if typeof(c) == "RBXScriptConnection" then c:Disconnect()
                elseif typeof(c) == "Instance" then c:Destroy() end
            end)
        end
        table.clear(maid)
    end

    local toggles, stateKeys, refreshers, floaters = {}, {}, {}, {}
    local AllComponentFrames = {}
    local orderCounter = 0
    local function nextOrder() orderCounter = orderCounter + 1; return orderCounter end
    local function reg(key, getter, setter)
        registerState(key, getter, setter)
        table.insert(stateKeys, key)
    end
    local function closeFloaters()
        for _, f in ipairs(floaters) do pcall(f) end
    end
    local function trackComponent(frame, name)
        table.insert(AllComponentFrames, {Frame = frame, Name = name or ""})
    end

    local winW, winH = 540, 360
    local MIN_W, MIN_H = 400, 280

    local ScreenGui = new("ScreenGui", {
        Name = "ButterUI", ResetOnSpawn = false, DisplayOrder = 10,
        IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, Root)

    local MainFrame = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.new(0, 0, 0, 0),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, ScreenGui)
    track(MainFrame, "BackgroundColor3", "Background")
    corner(MainFrame, 12)
    stroke(MainFrame, "Outline", 1.4)
    tween(MainFrame, {Size = UDim2.new(0, winW, 0, winH)}, 0.3, Enum.EasingStyle.Quint):Play()

    local UIScale = new("UIScale", nil, MainFrame)
    local function updateScale()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        UIScale.Scale = math.clamp(math.min(vp.X / 600, vp.Y / 500), 0.65, 1)
    end
    updateScale()
    if workspace.CurrentCamera then
        give(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end

    local WindowObj = {Tabs = {}, FirstTab = nil, ScreenGui = ScreenGui, MainFrame = MainFrame}
    local destroyed = false

    -- ---------- HEADER ----------
    local Header = new("Frame", {
        Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = Colors.ContainerBg, BorderSizePixel = 0,
    }, MainFrame)
    track(Header, "BackgroundColor3", "ContainerBg")
    corner(Header, 12)
    local HeaderFix = new("Frame", {
        Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -14),
        BackgroundColor3 = Colors.ContainerBg, BorderSizePixel = 0,
    }, Header)
    track(HeaderFix, "BackgroundColor3", "ContainerBg")

    label(Header, windowTitle, UDim2.new(0, 16, 0, 0), UDim2.new(1, -90, 1, 0),
        {font = Enum.Font.GothamBold, size = 15, z = 2})

    local CloseBtn = new("TextButton", {
        Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -26, 0.5, -7),
        BackgroundColor3 = Colors.WindowRed, Text = "", AutoButtonColor = false,
        BorderSizePixel = 0, ZIndex = 20,
    }, Header)
    track(CloseBtn, "BackgroundColor3", "WindowRed")
    corner(CloseBtn, 99)
    CloseBtn.MouseEnter:Connect(function() tween(CloseBtn, {BackgroundColor3 = Color3.fromRGB(255, 110, 110)}):Play() end)
    CloseBtn.MouseLeave:Connect(function() tween(CloseBtn, {BackgroundColor3 = Colors.WindowRed}):Play() end)

    local MinBtn = new("TextButton", {
        Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(1, -48, 0.5, -7),
        BackgroundColor3 = Colors.WindowYellow, Text = "", AutoButtonColor = false,
        BorderSizePixel = 0, ZIndex = 20,
    }, Header)
    track(MinBtn, "BackgroundColor3", "WindowYellow")
    corner(MinBtn, 99)
    MinBtn.MouseEnter:Connect(function() tween(MinBtn, {BackgroundColor3 = Color3.fromRGB(255, 220, 100)}):Play() end)
    MinBtn.MouseLeave:Connect(function() tween(MinBtn, {BackgroundColor3 = Colors.WindowYellow}):Play() end)

    -- ---------- SEARCH + SIDEBAR ----------
    local SearchBox = new("TextBox", {
        Size = UDim2.new(0, 140, 0, 26), Position = UDim2.new(0, 12, 0, 50),
        BackgroundColor3 = Colors.ElementBg, PlaceholderText = "Search...",
        PlaceholderColor3 = Colors.TextMuted, Text = "", TextColor3 = Colors.Text,
        Font = Enum.Font.Gotham, TextSize = 11, ClearTextOnFocus = false,
        BorderSizePixel = 0, ZIndex = 5,
    }, MainFrame)
    track(SearchBox, "BackgroundColor3", "ElementBg")
    track(SearchBox, "TextColor3", "Text")
    corner(SearchBox, 5)
    local SearchStroke = stroke(SearchBox, "Outline", 1)
    SearchBox.Focused:Connect(function() tween(SearchStroke, {Color = Colors.Accent}):Play() end)
    SearchBox.FocusLost:Connect(function() tween(SearchStroke, {Color = Colors.Outline}):Play() end)

    local Sidebar = new("ScrollingFrame", {
        Size = UDim2.new(0, 140, 1, -94), Position = UDim2.new(0, 12, 0, 82),
        BackgroundColor3 = Colors.ContainerBg, BorderSizePixel = 0,
        ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 0, 0, 0), ClipsDescendants = true,
    }, MainFrame)
    track(Sidebar, "BackgroundColor3", "ContainerBg")
    corner(Sidebar, 8)
    stroke(Sidebar, "Outline", 1)

    local TabsLayout = new("UIListLayout", {
        Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, Sidebar)
    new("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, Sidebar)
    TabsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        Sidebar.CanvasSize = UDim2.new(0, 0, 0, TabsLayout.AbsoluteContentSize.Y + 16)
    end)

    local TabsContainer = new("Frame", {
        Size = UDim2.new(1, -176, 1, -62), Position = UDim2.new(0, 164, 0, 50),
        BackgroundTransparency = 1,
    }, MainFrame)

    -- ---------- DRAG + RESIZE (single shared input connections) ----------
    local dragging, dragStart, dragFramePos = false, nil, nil
    local resizing = nil
    local dragTarget = nil
    give(RunService.RenderStepped:Connect(function(dt)
        if not dragTarget then return end
        local cur = MainFrame.Position
        local a = 1 - math.exp(-dt * 30)
        local nx = cur.X.Offset + (dragTarget.X - cur.X.Offset) * a
        local ny = cur.Y.Offset + (dragTarget.Y - cur.Y.Offset) * a
        if not dragging and math.abs(dragTarget.X - nx) < 0.5 and math.abs(dragTarget.Y - ny) < 0.5 then
            nx, ny = dragTarget.X, dragTarget.Y
            dragTarget = nil
        end
        MainFrame.Position = UDim2.new(cur.X.Scale, nx, cur.Y.Scale, ny)
    end))

    Header.InputBegan:Connect(function(input)
        if isPress(input) then
            closeFloaters()
            dragging = true
            dragStart = input.Position
            dragFramePos = MainFrame.Position
            dragTarget = Vector2.new(dragFramePos.X.Offset, dragFramePos.Y.Offset)
        end
    end)

    give(UIS.InputChanged:Connect(function(input)
        if not isMove(input) then return end
        if dragging then
            local d = input.Position - dragStart
            dragTarget = Vector2.new(dragFramePos.X.Offset + d.X, dragFramePos.Y.Offset + d.Y)
        elseif resizing then
            local r = resizing
            local d = input.Position - r.start
            local sc = UIScale.Scale
            local nw = math.max(MIN_W, r.w + (d.X * r.dx) / sc)
            local nh = math.max(MIN_H, r.h + (d.Y * r.dy) / sc)
            winW, winH = nw, nh
            MainFrame.Size = UDim2.new(0, nw, 0, nh)
            MainFrame.Position = UDim2.new(r.pos.X.Scale, r.pos.X.Offset + r.dx * (nw - r.w) * sc / 2,
                r.pos.Y.Scale, r.pos.Y.Offset + r.dy * (nh - r.h) * sc / 2)
        end
    end))
    give(UIS.InputEnded:Connect(function(input)
        if isPress(input) then
            dragging = false
            resizing = nil
        end
    end))

    local grips = {}
    local function makeGrip(anchor, pos, size, dx, dy)
        local g = new("TextButton", {
            AnchorPoint = anchor, Position = pos, Size = size,
            BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
            BorderSizePixel = 0, ZIndex = 15,
        }, MainFrame)
        g.InputBegan:Connect(function(input)
            if isPress(input) then
                closeFloaters()
                dragTarget = nil
                resizing = {start = input.Position, w = winW, h = winH, pos = MainFrame.Position, dx = dx, dy = dy}
            end
        end)
        table.insert(grips, g)
    end
    -- corners
    makeGrip(Vector2.new(0, 0), UDim2.new(0, 0, 0, 0), UDim2.new(0, 14, 0, 14), -1, -1)
    makeGrip(Vector2.new(1, 0), UDim2.new(1, 0, 0, 0), UDim2.new(0, 14, 0, 14), 1, -1)
    makeGrip(Vector2.new(0, 1), UDim2.new(0, 0, 1, 0), UDim2.new(0, 14, 0, 14), -1, 1)
    makeGrip(Vector2.new(1, 1), UDim2.new(1, 0, 1, 0), UDim2.new(0, 14, 0, 14), 1, 1)
    -- edges
    makeGrip(Vector2.new(0, 0.5), UDim2.new(0, 0, 0.5, 0), UDim2.new(0, 5, 1, -60), -1, 0)
    makeGrip(Vector2.new(1, 0.5), UDim2.new(1, 0, 0.5, 0), UDim2.new(0, 5, 1, -60), 1, 0)
    makeGrip(Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, 0), UDim2.new(1, -60, 0, 5), 0, 1)
    makeGrip(Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 0), UDim2.new(1, -100, 0, 4), 0, -1)

    -- ---------- MINIMIZE ----------
    local Minimized = false
    MinBtn.MouseButton1Click:Connect(function()
        closeFloaters()
        Minimized = not Minimized
        Sidebar.Visible = not Minimized
        TabsContainer.Visible = not Minimized
        SearchBox.Visible = not Minimized
        for _, g in ipairs(grips) do g.Visible = not Minimized end
        tween(MainFrame, {Size = UDim2.new(0, winW, 0, Minimized and 42 or winH)}, 0.22, Enum.EasingStyle.Quint):Play()
    end)

    -- ---------- SELECTED TAB STATE ----------
    local selectedTab = nil
    local function refreshTabs()
        for _, t in ipairs(WindowObj.Tabs) do
            local sel = (t == selectedTab)
            tween(t.Button, {
                BackgroundColor3 = sel and Colors.Accent or Colors.ElementBg,
                TextColor3 = sel and Colors.Text or Colors.TextMuted,
            }, 0.18):Play()
            tween(t.Stroke, {Color = sel and Colors.Accent or Colors.Outline}, 0.18):Play()
        end
    end
    table.insert(refreshers, refreshTabs)

    -- ---------- SEARCH FILTER ----------
    local function matchesSearch(name, term)
        if term == "" then return true end
        return string.find(string.lower(name), string.lower(term), 1, true) ~= nil
    end
    SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        local term = SearchBox.Text
        for _, tab in ipairs(WindowObj.Tabs) do
            tab.Button.Visible = matchesSearch(tab.Name, term)
        end
        for _, c in ipairs(AllComponentFrames) do
            if c.Frame and c.Frame.Parent then
                c.Frame.Visible = matchesSearch(c.Name, term)
            end
        end
    end)

    -- ============================================================
    -- COMPONENT FACTORY (shared by tabs, collapsibles, sub-pages)
    -- ============================================================
    local function row(parent, height)
        local f = new("Frame", {
            Size = UDim2.new(1, -4, 0, height), BackgroundColor3 = Colors.ElementBg,
            BorderSizePixel = 0, LayoutOrder = nextOrder(),
        }, parent)
        track(f, "BackgroundColor3", "ElementBg")
        corner(f, 7)
        local s = stroke(f, "Outline", 1.1)
        return f, s
    end

    local function setProps(inst, props, instant)
        if instant then
            for k, v in pairs(props) do inst[k] = v end
        else
            tween(inst, props):Play()
        end
    end

    local function attachComponents(target, cont)
        local defer = cont.defer
        local function parentOf() return cont.getParent() end

        function target:CreateDivider(text)
            defer(function()
                local df = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 22), BackgroundTransparency = 1, LayoutOrder = nextOrder(),
                }, parentOf())
                label(df, string.upper(text), UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 1, 0),
                    {font = Enum.Font.GothamBold, size = 11, key = "Accent"})
            end)
        end

        function target:CreateButton(text, callback, opts)
            opts = opts or {}
            defer(function()
                local b = new("TextButton", {
                    Size = UDim2.new(1, -4, 0, 36), BackgroundColor3 = Colors.ElementBg,
                    Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(b, "BackgroundColor3", "ElementBg")
                corner(b, 7)
                local s = stroke(b, "Outline", 1.1)
                local off = opts.icon and 40 or 0
                label(b, text, UDim2.new(0, off, 0, 0), UDim2.new(1, -off, 1, 0),
                    {align = Enum.TextXAlignment.Center})
                if opts.icon then makeIcon(b, opts.icon, 16, 14, 10) end
                b.MouseEnter:Connect(function()
                    tween(b, {BackgroundColor3 = Colors.ElementHover}):Play()
                    tween(s, {Color = Colors.Accent}):Play()
                end)
                b.MouseLeave:Connect(function()
                    tween(b, {BackgroundColor3 = Colors.ElementBg}):Play()
                    tween(s, {Color = Colors.Outline}):Play()
                end)
                b.MouseButton1Click:Connect(function() if callback then callback() end end)
                if opts.tooltip then attachTooltip(b, opts.tooltip) end
                trackComponent(b, text)
            end)
        end

        function target:CreateLabel(text, opts)
            opts = opts or {}
            local handle = {}
            local lbl
            local current = text
            handle.SetText = method(handle, function(t) current = t; if lbl then lbl.Text = t end end)
            defer(function()
                local f = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 30), BackgroundColor3 = Colors.ElementBg,
                    BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(f, "BackgroundColor3", "ElementBg")
                corner(f, 6)
                local off = opts.icon and 40 or 14
                lbl = label(f, current, UDim2.new(0, off, 0, 0), UDim2.new(1, -off - 10, 1, 0),
                    {font = Enum.Font.Gotham, size = 12})
                if opts.icon then makeIcon(f, opts.icon, 16, 14, 7) end
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateProgressBar(text, default, callback, opts)
            opts = opts or {}
            default = default or 0
            local handle = {value = default}
            local apply
            function handle.Set(v, silent)
                handle.value = math.clamp(v or 0, 0, 100)
                if apply then apply() end
                if not silent and not destroyed and callback then callback(handle.value) end
            end
            function handle.Get() return handle.value end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v) end)
            defer(function()
                local f = row(parentOf(), 44)
                label(f, text, UDim2.new(0, 14, 0, 4), UDim2.new(0.6, 0, 0, 20), {size = 12})
                local valLbl = label(f, "", UDim2.new(0.6, 0, 0, 4), UDim2.new(0.4, -14, 0, 20),
                    {font = Enum.Font.GothamBold, size = 11, key = "Accent", align = Enum.TextXAlignment.Right})
                local trackBg = new("Frame", {
                    Size = UDim2.new(1, -28, 0, 6), Position = UDim2.new(0, 14, 0, 30),
                    BackgroundColor3 = Colors.Background, BorderSizePixel = 0,
                }, f)
                track(trackBg, "BackgroundColor3", "Background")
                corner(trackBg, 99)
                local fill = new("Frame", {
                    Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Colors.Accent, BorderSizePixel = 0,
                }, trackBg)
                track(fill, "BackgroundColor3", "Accent")
                corner(fill, 99)
                apply = function()
                    tween(fill, {Size = UDim2.new(handle.value / 100, 0, 1, 0)}):Play()
                    valLbl.Text = tostring(math.floor(handle.value)) .. "%"
                end
                fill.Size = UDim2.new(handle.value / 100, 0, 1, 0)
                valLbl.Text = tostring(math.floor(handle.value)) .. "%"
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateImage(text, assetId, opts)
            opts = opts or {}
            defer(function()
                local f = new("Frame", {
                    Size = UDim2.new(1, -4, 0, opts.height or 120), BackgroundColor3 = Colors.ElementBg,
                    BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(f, "BackgroundColor3", "ElementBg")
                corner(f, 7)
                local img = new("ImageLabel", {
                    Size = UDim2.new(1, -12, 1, -12), Position = UDim2.new(0, 6, 0, 6),
                    BackgroundTransparency = 1, Image = assetId, ScaleType = Enum.ScaleType.Fit,
                }, f)
                corner(img, 5)
                if text and text ~= "" then
                    label(f, text, UDim2.new(0, 6, 1, -20), UDim2.new(1, -12, 0, 16),
                        {font = Enum.Font.Gotham, size = 10, key = "TextMuted"})
                end
                trackComponent(f, text or "image")
            end)
        end

        function target:CreateToggle(text, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            local handle = {state = opts.default == true}
            local apply
            function handle.Set(v, silent)
                handle.state = v and true or false
                if apply then apply(false) end
                if not silent then pcall(callback, handle.state) end
            end
            function handle.Get() return handle.state end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            table.insert(toggles, handle)
            reg(text, handle.Get, function(v) handle.Set(v) end)

            defer(function()
                local f, s = row(parentOf(), 38)
                local off = opts.icon and 40 or 14
                label(f, text, UDim2.new(0, off, 0, 0), UDim2.new(1, -off - 56, 1, 0))
                if opts.icon then makeIcon(f, opts.icon, 16, 14, 11) end

                local sw = new("TextButton", {
                    Size = UDim2.new(0, 34, 0, 18), Position = UDim2.new(1, -46, 0.5, -9),
                    BackgroundColor3 = Colors.Background, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
                }, f)
                corner(sw, 99)
                local ss = Instance.new("UIStroke")
                ss.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                ss.Color = Colors.Outline; ss.Thickness = 1.2; ss.Parent = sw
                local knob = new("Frame", {
                    Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 2, 0.5, -7),
                    BackgroundColor3 = Colors.TextMuted, BorderSizePixel = 0,
                }, sw)
                corner(knob, 99)

                apply = function(instant)
                    local v = handle.state
                    setProps(sw, {BackgroundColor3 = v and Colors.Accent or Colors.Background}, instant)
                    setProps(knob, {
                        Position = v and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
                        BackgroundColor3 = v and Colors.Text or Colors.TextMuted,
                    }, instant)
                    ss.Color = v and Colors.Accent or Colors.Outline
                end
                apply(true)
                table.insert(refreshers, function() apply(true) end)

                sw.MouseButton1Click:Connect(function() handle.Set(not handle.state) end)
                if opts.tooltip then attachTooltip(f, opts.tooltip) end
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateSlider(text, min, max, default, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            default = default or min
            local inc = opts.increment or 1
            local handle = {value = default}
            local apply

            local function fmt(v) return tostring(math.floor(v * 1000 + 0.5) / 1000) end
            function handle.Set(v, silent)
                v = math.clamp(v or min, min, max)
                handle.value = v
                if apply then apply() end
                if not silent then pcall(callback, v) end
            end
            function handle.Get() return handle.value end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v) end)

            defer(function()
                local f = row(parentOf(), 52)
                local off = opts.icon and 40 or 14
                label(f, text, UDim2.new(0, off, 0, 4), UDim2.new(0.65, 0, 0, 24))
                if opts.icon then makeIcon(f, opts.icon, 16, 14, 6) end
                local valLbl = label(f, "", UDim2.new(0.65, 0, 0, 4), UDim2.new(0.35, -14, 0, 24),
                    {font = Enum.Font.GothamBold, size = 12, key = "Accent", align = Enum.TextXAlignment.Right})

                local trackBg = new("Frame", {
                    Size = UDim2.new(1, -28, 0, 6), Position = UDim2.new(0, 14, 0, 34),
                    BackgroundColor3 = Colors.Background, BorderSizePixel = 0,
                }, f)
                track(trackBg, "BackgroundColor3", "Background")
                corner(trackBg, 99)
                local fill = new("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Colors.Accent, BorderSizePixel = 0}, trackBg)
                track(fill, "BackgroundColor3", "Accent")
                corner(fill, 99)
                local knob = new("Frame", {
                    Size = UDim2.new(0, 16, 0, 16), AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = Colors.Handle,
                    BorderSizePixel = 0, ZIndex = 5,
                }, trackBg)
                track(knob, "BackgroundColor3", "Handle")
                corner(knob, 99)
                local ks = Instance.new("UIStroke")
                ks.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                ks.Color = Color3.new(1, 1, 1); ks.Thickness = 1.5; ks.Transparency = 0.3; ks.Parent = knob

                local targetR, shownR = 0, nil
                apply = function()
                    targetR = (max == min) and 0 or math.clamp((handle.value - min) / (max - min), 0, 1)
                    valLbl.Text = fmt(handle.value)
                    if shownR == nil then
                        shownR = targetR
                        fill.Size = UDim2.new(shownR, 0, 1, 0)
                        knob.Position = UDim2.new(shownR, 0, 0.5, 0)
                    end
                end
                apply()
                give(RunService.RenderStepped:Connect(function(dt)
                    if shownR == nil or shownR == targetR then return end
                    if math.abs(targetR - shownR) < 0.001 then
                        shownR = targetR
                    else
                        shownR = shownR + (targetR - shownR) * (1 - math.exp(-dt * 22))
                    end
                    fill.Size = UDim2.new(shownR, 0, 1, 0)
                    knob.Position = UDim2.new(shownR, 0, 0.5, 0)
                end))

                local hitbox = new("TextButton", {
                    Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 0, 24),
                    BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 6,
                }, f)

                local sliding, lastCb = false, nil
                local function update(input)
                    local ratio = math.clamp((input.Position.X - trackBg.AbsolutePosition.X) / math.max(1, trackBg.AbsoluteSize.X), 0, 1)
                    local v = min + (max - min) * ratio
                    v = math.clamp(math.floor(v / inc + 0.5) * inc, min, max)
                    handle.value = v
                    apply()
                    if not opts.commitOnly and v ~= lastCb then
                        lastCb = v
                        pcall(callback, v)
                    end
                end
                hitbox.InputBegan:Connect(function(input)
                    if isPress(input) then
                        closeFloaters()
                        sliding = true
                        tween(knob, {Size = UDim2.new(0, 20, 0, 20)}, 0.12):Play()
                        update(input)
                    end
                end)
                give(UIS.InputChanged:Connect(function(input)
                    if sliding and isMove(input) then update(input) end
                end))
                give(UIS.InputEnded:Connect(function(input)
                    if sliding and isPress(input) then
                        sliding = false
                        tween(knob, {Size = UDim2.new(0, 16, 0, 16)}, 0.12):Play()
                        if opts.commitOnly then pcall(callback, handle.value) end
                    end
                end))

                if opts.tooltip then attachTooltip(f, opts.tooltip) end
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateDropdown(text, listItems, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            local handle = {value = opts.default, selected = {}}
            local updateText

            local function selectedList()
                local out = {}
                for _, it in ipairs(listItems) do
                    if handle.selected[it] then table.insert(out, it) end
                end
                return out
            end

            function handle.Set(v, silent)
                if opts.multiselect then
                    handle.selected = {}
                    if type(v) == "table" then
                        for _, i in ipairs(v) do handle.selected[i] = true end
                    end
                else
                    handle.value = v
                end
                if updateText then updateText() end
                if not silent then
                    pcall(callback, opts.multiselect and selectedList() or handle.value)
                end
            end
            function handle.Get()
                return opts.multiselect and selectedList() or handle.value
            end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v) end)

            defer(function()
                local frame = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 38), BackgroundColor3 = Colors.ElementBg,
                    ClipsDescendants = true, BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(frame, "BackgroundColor3", "ElementBg")
                corner(frame, 7)
                local s = stroke(frame, "Outline", 1.1)

                local trigger = new("TextButton", {
                    Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Text = "",
                    AutoButtonColor = false, ZIndex = 2,
                }, frame)
                local off = opts.icon and 40 or 14
                local lbl = label(trigger, "", UDim2.new(0, off, 0, 0), UDim2.new(1, -off - 30, 1, 0),
                    {truncate = Enum.TextTruncate.AtEnd})
                if opts.icon then makeIcon(trigger, opts.icon, 16, 14, 11) end
                local arrow = label(trigger, ">", UDim2.new(1, -28, 0, 0), UDim2.new(0, 20, 1, 0),
                    {font = Enum.Font.GothamBold, size = 14, key = "TextMuted", align = Enum.TextXAlignment.Center})
                arrow.Rotation = 90

                local body = new("Frame", {
                    Position = UDim2.new(0, 6, 0, 42), Size = UDim2.new(1, -12, 0, 0), BackgroundTransparency = 1,
                }, frame)
                local yOff = 0
                local searchBox
                if opts.searchable then
                    searchBox = new("TextBox", {
                        Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Colors.Background,
                        PlaceholderText = "Search...", PlaceholderColor3 = Colors.TextMuted,
                        Text = "", TextColor3 = Colors.Text, Font = Enum.Font.Gotham, TextSize = 12,
                        ClearTextOnFocus = false, BorderSizePixel = 0,
                    }, body)
                    track(searchBox, "BackgroundColor3", "Background")
                    track(searchBox, "TextColor3", "Text")
                    corner(searchBox, 5)
                    yOff = 30
                end
                local list = new("ScrollingFrame", {
                    Position = UDim2.new(0, 0, 0, yOff), Size = UDim2.new(1, 0, 0, 0),
                    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                }, body)
                local ll = new("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, list)

                local opened = false
                local function resize()
                    local h = math.min(ll.AbsoluteContentSize.Y, 150)
                    list.Size = UDim2.new(1, 0, 0, h)
                    list.CanvasSize = UDim2.new(0, 0, 0, ll.AbsoluteContentSize.Y)
                    if opened then
                        tween(frame, {Size = UDim2.new(1, -4, 0, 50 + yOff + h)}, 0.15):Play()
                    end
                end
                ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)

                local function setOpen(state)
                    opened = state
                    tween(arrow, {Rotation = opened and -90 or 90}, 0.2):Play()
                    if opened then
                        resize()
                    else
                        tween(frame, {Size = UDim2.new(1, -4, 0, 38)}, 0.2, Enum.EasingStyle.Quint):Play()
                    end
                end

                local buttons = {}
                local function isSelected(item)
                    if opts.multiselect then return handle.selected[item] == true end
                    return handle.value == item
                end
                local function refreshItems()
                    for item, ib in pairs(buttons) do
                        ib.TextColor3 = isSelected(item) and Colors.Accent or Colors.TextMuted
                    end
                end
                updateText = function()
                    if opts.multiselect then
                        local sel = selectedList()
                        lbl.Text = text .. "  ·  " .. (#sel > 0 and table.concat(sel, ", ") or "Select")
                    else
                        lbl.Text = text .. "  ·  " .. (handle.value ~= nil and tostring(handle.value) or "Select")
                    end
                    refreshItems()
                end

                for idx, item in ipairs(listItems) do
                    local ib = new("TextButton", {
                        Size = UDim2.new(1, -4, 0, 28), BackgroundColor3 = Colors.Background,
                        Text = tostring(item), TextColor3 = Colors.TextMuted, Font = Enum.Font.Gotham,
                        TextSize = 12, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = idx,
                    }, list)
                    track(ib, "BackgroundColor3", "Background")
                    corner(ib, 5)
                    buttons[item] = ib
                    ib.MouseEnter:Connect(function() tween(ib, {BackgroundColor3 = Colors.ElementHover}):Play() end)
                    ib.MouseLeave:Connect(function() tween(ib, {BackgroundColor3 = Colors.Background}):Play() end)
                    ib.MouseButton1Click:Connect(function()
                        if opts.multiselect then
                            handle.selected[item] = (not handle.selected[item]) or nil
                            updateText()
                            pcall(callback, selectedList())
                        else
                            handle.value = item
                            updateText()
                            setOpen(false)
                            pcall(callback, item)
                        end
                    end)
                end
                table.insert(refreshers, refreshItems)

                if searchBox then
                    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                        local term = string.lower(searchBox.Text)
                        for item, ib in pairs(buttons) do
                            ib.Visible = term == "" or string.find(string.lower(tostring(item)), term, 1, true) ~= nil
                        end
                    end)
                end

                trigger.MouseButton1Click:Connect(function() setOpen(not opened) end)
                trigger.MouseEnter:Connect(function() tween(s, {Color = Colors.Accent}):Play() end)
                trigger.MouseLeave:Connect(function() if not opened then tween(s, {Color = Colors.Outline}):Play() end end)
                table.insert(floaters, function() if opened then setOpen(false) end end)

                updateText()
                if opts.tooltip then attachTooltip(frame, opts.tooltip) end
                trackComponent(frame, text)
            end)
            return handle
        end

        function target:CreateInput(text, placeholder, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            local handle = {value = ""}
            local box
            function handle.Set(v, silent)
                handle.value = tostring(v or "")
                if box then box.Text = handle.value end
                if not silent then pcall(callback, handle.value) end
            end
            function handle.Get() return handle.value end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v) end)

            defer(function()
                local f, s = row(parentOf(), 38)
                local off = opts.icon and 40 or 14
                label(f, text, UDim2.new(0, off, 0, 0), UDim2.new(0.42, -off + 14, 1, 0))
                if opts.icon then makeIcon(f, opts.icon, 16, 14, 11) end
                box = new("TextBox", {
                    Size = UDim2.new(0.55, -12, 0, 26), Position = UDim2.new(0.42, 4, 0.5, -13),
                    BackgroundColor3 = Colors.Background, PlaceholderText = placeholder or "Type here...",
                    PlaceholderColor3 = Colors.TextMuted, Text = handle.value, TextColor3 = Colors.Text,
                    Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false, BorderSizePixel = 0,
                }, f)
                track(box, "BackgroundColor3", "Background")
                track(box, "TextColor3", "Text")
                corner(box, 5)
                local bs = stroke(box, "Outline", 1)
                box.Focused:Connect(function()
                    tween(bs, {Color = Colors.Accent}):Play()
                    tween(s, {Color = Colors.Accent}):Play()
                end)
                box.FocusLost:Connect(function()
                    tween(bs, {Color = Colors.Outline}):Play()
                    tween(s, {Color = Colors.Outline}):Play()
                    handle.value = box.Text
                    pcall(callback, box.Text)
                end)
                if opts.tooltip then attachTooltip(f, opts.tooltip) end
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateKeybind(text, defaultKey, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            local handle = {key = defaultKey}
            local btn
            local listening, listenConn, boundAt = false, nil, 0

            local function showKey()
                if btn then btn.Text = handle.key and tostring(handle.key.Name) or "None" end
            end
            local function stopListening()
                listening = false
                if listenConn then listenConn:Disconnect(); listenConn = nil end
                showKey()
            end
            function handle.Set(key, silent)
                handle.key = key
                showKey()
                if not silent and opts.onChange then pcall(opts.onChange, key) end
            end
            function handle.Get() return handle.key end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v, true) end)

            defer(function()
                local f = row(parentOf(), 38)
                local off = opts.icon and 40 or 14
                label(f, text, UDim2.new(0, off, 0, 0), UDim2.new(0.55, 0, 1, 0))
                if opts.icon then makeIcon(f, opts.icon, 16, 14, 11) end
                btn = new("TextButton", {
                    Size = UDim2.new(0, 90, 0, 26), Position = UDim2.new(1, -100, 0.5, -13),
                    BackgroundColor3 = Colors.Background, Text = "", TextColor3 = Colors.Accent,
                    Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false, BorderSizePixel = 0,
                }, f)
                track(btn, "BackgroundColor3", "Background")
                track(btn, "TextColor3", "Accent")
                corner(btn, 5)
                stroke(btn, "Outline", 1)
                showKey()

                btn.MouseButton1Click:Connect(function()
                    if listening then stopListening() return end
                    listening = true
                    btn.Text = "Press key..."
                    listenConn = give(UIS.InputBegan:Connect(function(input)
                        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
                        if input.KeyCode == Enum.KeyCode.Escape then stopListening() return end
                        boundAt = tick()
                        handle.key = input.KeyCode
                        stopListening()
                        if opts.onChange then pcall(opts.onChange, handle.key) end
                    end))
                end)

                give(UIS.InputBegan:Connect(function(input, gpe)
                    if gpe or listening or tick() - boundAt < 0.15 then return end
                    if handle.key and input.KeyCode == handle.key then
                        pcall(callback, handle.key)
                    end
                end))

                if opts.tooltip then attachTooltip(f, opts.tooltip) end
                trackComponent(f, text)
            end)
            return handle
        end

        function target:CreateColorPicker(text, defaultColor, callback, opts)
            opts = opts or {}
            callback = callback or function() end
            local handle = {color = defaultColor or Color3.fromHSV(0.6, 0.85, 1)}
            local applyColor

            function handle.Set(c, silent)
                handle.color = c
                if applyColor then applyColor() end
                if not silent then pcall(callback, c) end
            end
            function handle.Get() return handle.color end
            handle.Set = method(handle, handle.Set)
            handle.Get = method(handle, handle.Get)
            reg(text, handle.Get, function(v) handle.Set(v) end)

            defer(function()
                local pickerFrame = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 40), BackgroundColor3 = Colors.ElementBg,
                    BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(pickerFrame, "BackgroundColor3", "ElementBg")
                corner(pickerFrame, 7)
                stroke(pickerFrame, "Outline", 1.1)

                local off = opts.icon and 40 or 14
                label(pickerFrame, text, UDim2.new(0, off, 0, 0), UDim2.new(1, -off - 60, 1, 0))
                if opts.icon then makeIcon(pickerFrame, opts.icon, 16, 14, 12) end

                local preview = new("TextButton", {
                    Size = UDim2.new(0, 36, 0, 20), Position = UDim2.new(1, -50, 0.5, -10),
                    BackgroundColor3 = handle.color, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
                }, pickerFrame)
                corner(preview, 5)
                stroke(preview, "Outline", 1.2)

                -- floating overlay: lives in the global top-layer ScreenGui
                local overlay = new("Frame", {
                    Size = UDim2.new(0, 250, 0, 150), BackgroundColor3 = Colors.Background,
                    BorderSizePixel = 0, Visible = false, ZIndex = 650,
                }, FloatingLayer)
                track(overlay, "BackgroundColor3", "Background")
                corner(overlay, 8)
                stroke(overlay, "Outline", 1.2)

                -- saturation/value box (pure gradients, no image assets)
                local svBox = new("Frame", {
                    Size = UDim2.new(1, -50, 1, -20), Position = UDim2.new(0, 10, 0, 10),
                    BackgroundColor3 = Color3.new(1, 0, 0), BorderSizePixel = 0, ZIndex = 651,
                }, overlay)
                corner(svBox, 6)
                local white = new("Frame", {
                    Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1),
                    BorderSizePixel = 0, ZIndex = 652,
                }, svBox)
                corner(white, 6)
                new("UIGradient", {
                    Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)}),
                }, white)
                local black = new("Frame", {
                    Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0),
                    BorderSizePixel = 0, ZIndex = 653,
                }, svBox)
                corner(black, 6)
                new("UIGradient", {
                    Rotation = 90,
                    Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0)}),
                }, black)
                local dot = new("Frame", {
                    Size = UDim2.new(0, 12, 0, 12), BackgroundColor3 = Color3.new(1, 1, 1),
                    BorderSizePixel = 0, ZIndex = 655,
                }, svBox)
                corner(dot, 99)
                local ds = Instance.new("UIStroke")
                ds.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                ds.Thickness = 1.8; ds.Color = Color3.new(0, 0, 0); ds.Parent = dot
                local svHit = new("TextButton", {
                    Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
                    AutoButtonColor = false, ZIndex = 660,
                }, svBox)

                -- hue bar
                local hue = new("Frame", {
                    Size = UDim2.new(0, 18, 1, -20), Position = UDim2.new(1, -30, 0, 10),
                    BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 651,
                }, overlay)
                corner(hue, 5)
                local seq = {}
                for i = 0, 6 do
                    table.insert(seq, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 >= 1 and 0.999 or i / 6, 1, 1)))
                end
                new("UIGradient", {Rotation = 90, Color = ColorSequence.new(seq)}, hue)
                local arrowMark = new("Frame", {
                    Size = UDim2.new(1, 8, 0, 5), Position = UDim2.new(0, -4, 0, 0),
                    BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 655,
                }, hue)
                corner(arrowMark, 2)
                local as = Instance.new("UIStroke")
                as.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                as.Color = Color3.new(0, 0, 0); as.Parent = arrowMark
                local hueHit = new("TextButton", {
                    Size = UDim2.new(1, 8, 1, 0), Position = UDim2.new(0, -4, 0, 0),
                    BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 660,
                }, hue)

                local curH, curS, curV = Color3.toHSV(handle.color)
                local function syncVisuals()
                    svBox.BackgroundColor3 = Color3.fromHSV(curH, 1, 1)
                    dot.Position = UDim2.new(curS, -6, 1 - curV, -6)
                    arrowMark.Position = UDim2.new(0, -4, curH, -2)
                    preview.BackgroundColor3 = handle.color
                end
                applyColor = function()
                    curH, curS, curV = Color3.toHSV(handle.color)
                    syncVisuals()
                end
                syncVisuals()

                local function refresh(commit)
                    handle.color = Color3.fromHSV(curH, curS, curV)
                    syncVisuals()
                    if commit or not opts.commitOnly then pcall(callback, handle.color) end
                end

                local trackBox, trackHue = false, false
                local function boxInput(input)
                    curS = math.clamp((input.Position.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
                    curV = 1 - math.clamp((input.Position.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
                    refresh(false)
                end
                local function hueInput(input)
                    curH = math.clamp((input.Position.Y - hue.AbsolutePosition.Y) / math.max(1, hue.AbsoluteSize.Y), 0, 1)
                    refresh(false)
                end
                svHit.InputBegan:Connect(function(input) if isPress(input) then trackBox = true; boxInput(input) end end)
                hueHit.InputBegan:Connect(function(input) if isPress(input) then trackHue = true; hueInput(input) end end)
                give(UIS.InputChanged:Connect(function(input)
                    if not isMove(input) then return end
                    if trackBox then boxInput(input) elseif trackHue then hueInput(input) end
                end))
                give(UIS.InputEnded:Connect(function(input)
                    if isPress(input) and (trackBox or trackHue) then
                        trackBox, trackHue = false, false
                        if opts.commitOnly then refresh(true) end
                    end
                end))

                local function hide() overlay.Visible = false end
                table.insert(floaters, hide)

                local function positionOverlay()
                    local abs, psz = preview.AbsolutePosition, preview.AbsoluteSize
                    local vp = workspace.CurrentCamera.ViewportSize
                    local w, h = 250, 150
                    local x = abs.X - w - 10                 -- left of the swatch
                    local y = abs.Y + psz.Y / 2 - h / 2
                    if x < 4 then
                        x = abs.X + psz.X + 10               -- right of the swatch
                        if x + w > vp.X - 4 then             -- no room: above/below
                            x = math.clamp(abs.X + psz.X - w, 4, math.max(4, vp.X - w - 4))
                            y = abs.Y + psz.Y + 6
                            if y + h > vp.Y - 4 then y = abs.Y - h - 6 end
                        end
                    end
                    y = math.clamp(y, 4, math.max(4, vp.Y - h - 4))
                    overlay.Position = UDim2.new(0, x + 12, 0, y)
                    tween(overlay, {Position = UDim2.new(0, x, 0, y)}, 0.18, Enum.EasingStyle.Quint):Play()
                end
                preview.MouseButton1Click:Connect(function()
                    if overlay.Visible then
                        hide()
                    else
                        closeFloaters()
                        positionOverlay()
                        overlay.Visible = true
                    end
                end)

                -- click outside closes (ignores the preview button itself)
                give(UIS.InputBegan:Connect(function(input)
                    if not overlay.Visible then return end
                    if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Return then hide() return end
                    if not isPress(input) then return end
                    local p = Vector2.new(input.Position.X, input.Position.Y)
                    local function inside(g)
                        local a, s2 = g.AbsolutePosition, g.AbsoluteSize
                        return p.X >= a.X and p.X <= a.X + s2.X and p.Y >= a.Y and p.Y <= a.Y + s2.Y
                    end
                    if not inside(overlay) and not inside(preview) then hide() end
                end))

                if opts.tooltip then attachTooltip(pickerFrame, opts.tooltip) end
                trackComponent(pickerFrame, text)
            end)
            return handle
        end

        function target:CreateCollapsible(text, icon)
            local section = {expanded = false, Name = text}
            local inner
            local sectionCont = newContainer(function() return inner end)

            defer(function()
                local container = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 34), BackgroundColor3 = Colors.ElementBg,
                    BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(container, "BackgroundColor3", "ElementBg")
                corner(container, 7)
                stroke(container, "Outline", 1.1)

                local hdr = new("TextButton", {
                    Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
                }, container)
                label(hdr, text, UDim2.new(0, icon and 40 or 14, 0, 0), UDim2.new(1, -66, 1, 0),
                    {font = Enum.Font.GothamBold, size = 12})
                if icon then makeIcon(hdr, icon, 16, 14, 9) end
                local arrow = label(hdr, ">", UDim2.new(1, -26, 0, 0), UDim2.new(0, 20, 1, 0),
                    {font = Enum.Font.GothamBold, size = 12, key = "TextMuted", align = Enum.TextXAlignment.Center})

                inner = new("Frame", {
                    Size = UDim2.new(1, -8, 0, 0), Position = UDim2.new(0, 4, 0, 38),
                    BackgroundTransparency = 1, ClipsDescendants = true,
                }, container)
                local il = new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, inner)

                local function resize()
                    local h = section.expanded and il.AbsoluteContentSize.Y or 0
                    tween(container, {Size = UDim2.new(1, -4, 0, section.expanded and 44 + h or 34)}, 0.28, Enum.EasingStyle.Quint):Play()
                    tween(inner, {Size = UDim2.new(1, -8, 0, h)}, 0.28, Enum.EasingStyle.Quint):Play()
                end
                il:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)
                hdr.MouseButton1Click:Connect(function()
                    section.expanded = not section.expanded
                    tween(arrow, {Rotation = section.expanded and 90 or 0}, 0.2):Play()
                    resize()
                end)

                sectionCont.flush()
            end)

            attachComponents(section, sectionCont)
            return section
        end

        function target:CreateSubTab(subName)
            local sub = {Name = subName}
            local subCont = newContainer(function() return nil end)
            local bar
            local pages, activeName = {}, nil

            local function paint()
                for name, p in pairs(pages) do
                    local on = (name == activeName)
                    p.frame.Visible = on
                    tween(p.btn, {
                        BackgroundColor3 = on and Colors.Accent or Colors.Background,
                        TextColor3 = on and Colors.Text or Colors.TextMuted,
                    }, 0.18):Play()
                end
            end

            defer(function()
                bar = new("Frame", {
                    Size = UDim2.new(1, -4, 0, 30), BackgroundColor3 = Colors.ElementBg,
                    BorderSizePixel = 0, LayoutOrder = nextOrder(),
                }, parentOf())
                track(bar, "BackgroundColor3", "ElementBg")
                corner(bar, 6)
                new("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                }, bar)
                new("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4)}, bar)
                table.insert(refreshers, paint)
                subCont.flush()
            end)

            function sub:CreatePage(name)
                local page = {Name = name}
                local frame
                local pageCont = newContainer(function() return frame end)
                subCont.defer(function()
                    local btn = new("TextButton", {
                        Size = UDim2.new(0, 80, 1, -8), BackgroundColor3 = Colors.Background,
                        Text = name, TextColor3 = Colors.TextMuted, Font = Enum.Font.GothamMedium,
                        TextSize = 11, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 2,
                        LayoutOrder = nextOrder(),
                    }, bar)
                    corner(btn, 4)
                    frame = new("Frame", {
                        Size = UDim2.new(1, -4, 0, 0), BackgroundTransparency = 1,
                        AutomaticSize = Enum.AutomaticSize.Y, Visible = false, LayoutOrder = nextOrder(),
                    }, parentOf())
                    new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
                    pages[name] = {btn = btn, frame = frame}
                    btn.MouseButton1Click:Connect(function()
                        closeFloaters()
                        activeName = name
                        paint()
                    end)
                    if not activeName then activeName = name end
                    paint()
                    pageCont.flush()
                end)
                attachComponents(page, pageCont)
                return page
            end

            return sub
        end
    end

    -- ============================================================
    -- TABS
    -- ============================================================
    function WindowObj:CreateTab(tabName)
        local TabButton = new("TextButton", {
            Size = UDim2.new(1, -16, 0, 34), BackgroundColor3 = Colors.ElementBg,
            Text = tabName, TextColor3 = Colors.TextMuted, Font = Enum.Font.GothamMedium,
            TextSize = 12, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = nextOrder(),
        }, Sidebar)
        corner(TabButton, 6)
        local ButtonStroke = stroke(TabButton, "Outline", 1)

        local ScrollingFrame = new("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 4, ScrollBarImageColor3 = Colors.Outline,
            CanvasSize = UDim2.new(0, 0, 0, 0), Visible = false, ClipsDescendants = true,
        }, TabsContainer)
        track(ScrollingFrame, "ScrollBarImageColor3", "Outline")
        local ContentLayout = new("UIListLayout", {
            Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
        }, ScrollingFrame)
        new("UIPadding", {PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 2)}, ScrollingFrame)
        ContentLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, ContentLayout.AbsoluteContentSize.Y + 12)
        end)
        ScrollingFrame:GetPropertyChangedSignal("CanvasPosition"):Connect(closeFloaters)

        local cont = newContainer(function() return ScrollingFrame end)
        local TabObj = {Frame = ScrollingFrame, Button = TabButton, Stroke = ButtonStroke, Name = tabName}

        local function select()
            closeFloaters()
            selectedTab = TabObj
            for _, t in ipairs(WindowObj.Tabs) do t.Frame.Visible = (t == TabObj) end
            refreshTabs()
            cont.flush() -- lazy render on first open
        end
        TabObj.Select = select

        TabButton.MouseEnter:Connect(function()
            if selectedTab ~= TabObj then tween(TabButton, {BackgroundColor3 = Colors.ElementHover}):Play() end
        end)
        TabButton.MouseLeave:Connect(function()
            if selectedTab ~= TabObj then tween(TabButton, {BackgroundColor3 = Colors.ElementBg}):Play() end
        end)
        TabButton.MouseButton1Click:Connect(select)

        attachComponents(TabObj, cont)

        table.insert(WindowObj.Tabs, TabObj)
        if not WindowObj.FirstTab then WindowObj.FirstTab = TabObj end
        refreshTabs()
        return TabObj
    end

    function WindowObj:Init()
        if WindowObj.FirstTab then WindowObj.FirstTab.Select() end
    end

    -- ============================================================
    -- HOTKEY / THEME / CONFIG
    -- ============================================================
    local guiVisible = true
    WindowObj.ToggleKey = Enum.KeyCode.RightShift
    function WindowObj:SetToggleKey(key) WindowObj.ToggleKey = key end
    function WindowObj:Toggle(state)
        if state == nil then state = not guiVisible end
        guiVisible = state
        MainFrame.Visible = guiVisible
        if not guiVisible then closeFloaters() end
    end
    give(UIS.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == WindowObj.ToggleKey then WindowObj:Toggle() end
    end))

    local ThemeState = {theme = "Dark", accent = Themes.Dark.Accent}
    function WindowObj:SetTheme(name)
        ThemeState.theme = name
        applyTheme(name, ThemeState.accent)
    end
    function WindowObj:SetAccent(color)
        ThemeState.accent = color
        applyTheme(ThemeState.theme, color)
    end

    -- Adds Theme dropdown, accent picker (commit-only) and GUI toggle key to a tab
    function WindowObj:CreateThemeControls(tab)
        tab = tab or WindowObj.Tabs[1]
        if not tab then return end
        tab:CreateDivider("Appearance")
        tab:CreateDropdown("Theme", {"Dark", "Light", "Midnight"}, function(v)
            WindowObj:SetTheme(v)
        end, {default = "Dark"})
        tab:CreateColorPicker("Accent", Colors.Accent, function(c)
            WindowObj:SetAccent(c)
        end, {commitOnly = true})
        tab:CreateKeybind("GUI Toggle Key", WindowObj.ToggleKey, function() end, {
            onChange = function(k) if k then WindowObj.ToggleKey = k end end,
        })
    end

    function WindowObj:CreateConfigSection(tab)
        tab = tab or WindowObj.Tabs[1]
        if not tab then return end
        tab:CreateButton("Save Config (default)", function() UILib:SaveConfig("default") end,
            {tooltip = "Save current state to JSON"})
        tab:CreateButton("Load Config (default)", function() UILib:LoadConfig("default") end,
            {tooltip = "Load JSON state"})
        tab:CreateButton("Save Named Preset", function()
            UILib:Prompt("Preset name", "Enter preset name...", function(name)
                if name and name ~= "" then UILib:SaveConfig(name) end
            end)
        end)
        tab:CreateButton("Load Named Preset", function()
            UILib:Prompt("Preset name", "Enter preset name...", function(name)
                if name and name ~= "" then UILib:LoadConfig(name) end
            end)
        end)
    end

    -- ============================================================
    -- DESTROY: disable toggles, disconnect everything, clear registries
    -- ============================================================
    local threads, closeCallbacks = {}, {}
    -- run loops through these so they die with the window
    function WindowObj:Spawn(fn, ...)
        local th = task.spawn(fn, ...)
        table.insert(threads, th)
        return th
    end
    function WindowObj:Connect(signal, fn) return give(signal:Connect(fn)) end
    function WindowObj:OnClose(fn) table.insert(closeCallbacks, fn) end
    function WindowObj:IsAlive() return not destroyed end

    function WindowObj:Destroy(instant)
        if destroyed then return end
        destroyed = true
        if UILib.ActiveWindow == WindowObj then UILib.ActiveWindow = nil end

        -- 1) switch every enabled toggle OFF (fires callback(false))
        for _, h in ipairs(toggles) do
            if h.state then pcall(h.Set, false) end
        end

        for _, fn in ipairs(closeCallbacks) do pcall(fn) end
        for _, th in ipairs(threads) do pcall(task.cancel, th) end
        table.clear(threads); table.clear(closeCallbacks)

        -- 2) stop all input handling
        dragging, resizing = false, nil
        ThemeHooks[WindowObj] = nil
        cleanMaid()

        -- 3) kill floating UI (tooltips, pickers, dialogs)
        pcall(function() FloatingLayer:ClearAllChildren() end)

        -- 4) clear registries / config state owned by this window
        for _, k in ipairs(stateKeys) do GlobalState[k] = nil end
        table.clear(stateKeys); table.clear(refreshers); table.clear(floaters)
        table.clear(AllComponentFrames); table.clear(toggles)

        local function finish()
            pcall(function() ScreenGui:Destroy() end)
            pruneRegistry()
        end
        if instant then
            finish()
        else
            tween(MainFrame, {Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0.5, 0, 0.5, 0)}, 0.22,
                Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
            task.delay(0.25, finish)
        end
    end

    CloseBtn.MouseButton1Click:Connect(function() WindowObj:Destroy() end)
    ScreenGui.Destroying:Connect(function()
        if not destroyed then WindowObj:Destroy(true) end
    end)

    ThemeHooks[WindowObj] = function()
        for _, fn in ipairs(refreshers) do pcall(fn) end
    end

    UILib.ActiveWindow = WindowObj
    return WindowObj
end

return UILib
