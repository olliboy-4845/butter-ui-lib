local uilib = loadstring(game:HttpGet("https://raw.githubusercontent.com/olliboy-4845/butter-ui-lib/refs/heads/main/lib.luau"))()

local testkey = "ass-library"

uilib:Notification("vibecoded", "this ui library is 100% vibecoded. no human wrote this.", 6, "warning")
uilib:Notification("key system", "your test key is: " .. testkey, 10, "info")

uilib:KeySystem(testkey, function()
    uilib:Notification("success", "key verified. loading...", 3, "success")

    local window = uilib:CreateWindow("Butter UI — vibecoded edition")

    -- ============================================================
    -- COMBAT TAB — original features + new stuff
    -- ============================================================
    local combattab = window:CreateTab("combat")
    combattab:CreateDivider("aim settings")

    combattab:CreateToggle("silent aim", function(state)
        print("silent aim:", state)
    end, {icon = "🎯", tooltip = "silently aims at target part"})

    combattab:CreateSlider("hitbox size", 10, 300, 120, function(value)
        print("hitbox radius:", value)
    end, {icon = "📏", tooltip = "size of the hitbox in studs"})

    combattab:CreateDropdown("target part", {"Head", "HumanoidRootPart", "UpperTorso", "LowerTorso"}, function(item)
        print("target part selected:", item)
    end, {icon = "🦴", tooltip = "which body part to target"})

    combattab:CreateDivider("new combat features")

    combattab:CreateKeybind("toggle aimbot key", Enum.KeyCode.Q, function(key)
        print("aimbot key:", key and key.Name or "none")
    end, {icon = "⌨", tooltip = "press to rebind"})

    combattab:CreateLabel("vibecoded combat module v2", {icon = "ℹ"})

    local aimProgress = combattab:CreateProgressBar("aim charge", 0, function(v)
        print("charge:", v)
    end, {icon = "⚡"})

    -- simulate charge animation
    task.spawn(function()
        while true do
            task.wait(0.1)
            if aimProgress then
                local cur = aimProgress:Get()
                aimProgress:Set((cur + 5) % 100)
            end
        end
    end)

    -- ============================================================
    -- VISUALS TAB — original + new
    -- ============================================================
    local visualstab = window:CreateTab("visuals")
    visualstab:CreateDivider("esp settings")

    visualstab:CreateToggle("box esp", function(state)
        print("box esp:", state)
    end, {icon = "📦"})

    visualstab:CreateInput("esp text tag", "target", function(text)
        print("esp text updated:", text)
    end, {icon = "🏷", tooltip = "label shown above target"})

    visualstab:CreateDivider("colors")

    visualstab:CreateColorPicker("esp color", Color3.fromRGB(0, 140, 255), function(color)
        print(string.format("esp color: rgb(%d, %d, %d)",
            math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255)))
    end, {icon = "🎨", tooltip = "click the swatch — wheel floats, won't push siblings"})

    visualstab:CreateDivider("new visual features")

    visualstab:CreateImage("vibecoded logo", "rbxassetid://125284870275978", {height = 100})

    visualstab:CreateDropdown("esp style",
        {"Box", "Corner", "Circle", "Skeleton", "Chams"},
        function(item) print("esp style:", item) end,
        {icon = "🖼", tooltip = "single-select style"}
    )

    visualstab:CreateDropdown("esp parts to show",
        {"Head", "Torso", "Arms", "Legs", "Weapon", "Name", "Health"},
        function(selected)
            print("showing parts:", table.concat(selected, ", "))
        end,
        {icon = "✅", multiselect = true, tooltip = "check multiple parts"}
    )

    -- ============================================================
    -- SETTINGS TAB — config + theme + misc
    -- ============================================================
    local settingstab = window:CreateTab("settings")
    settingstab:CreateDivider("configuration")

    settingstab:CreateButton("save config", function()
        uilib:SaveConfig("default")
    end, {icon = "💾", tooltip = "writes ButterUI/config.json in workspace"})

    settingstab:CreateButton("load config", function()
        uilib:LoadConfig("default")
    end, {icon = "📂"})

    settingstab:CreateButton("save named preset", function()
        uilib:Prompt("preset name", "e.g. pvp, farming, rage...", function(name)
            if name and name ~= "" then uilib:SaveConfig(name) end
        end)
    end, {icon = "🏷"})

    settingstab:CreateButton("load named preset", function()
        uilib:Prompt("preset name", "type a preset you saved...", function(name)
            if name and name ~= "" then uilib:LoadConfig(name) end
        end)
    end, {icon = "📥"})

    settingstab:CreateButton("danger: reset everything", function()
        uilib:Confirm(
            "are you sure?",
            "this will clear your current config and can't be undone.",
            function()
                uilib:Notification("config", "reset confirmed (not actually implemented yet)", 3, "success")
            end,
            function()
                uilib:Notification("config", "reset cancelled", 3, "info")
            end
        )
    end, {icon = "⚠", tooltip = "destructive — asks first"})

    settingstab:CreateDivider("theme")

    -- accent color picker — commit-only, applies when you release
    settingstab:CreateColorPicker("accent color", Color3.fromRGB(0, 145, 255), function(color)
        window:SetAccent(color)
        print("accent changed on commit")
    end, {icon = "🎨", commitOnly = true, tooltip = "applies when you let go, not mid-drag"})

    settingstab:CreateDropdown("theme preset", {"Dark", "Light", "Midnight"}, function(name)
        window:SetTheme(name)
        uilib:Notification("theme", "switched to " .. name, 3, "success")
    end, {icon = "🌓"})

    settingstab:CreateDivider("gui")

    settingstab:CreateLabel("press RightShift to hide/show this gui", {icon = "⌨"})

    settingstab:CreateKeybind("toggle gui key", Enum.KeyCode.RightShift, function(key)
        print("gui toggle key set to:", key and key.Name or "none")
    end, {icon = "👁"})

    settingstab:CreateDivider("testing")

    settingstab:CreateButton("send 5 notifications (test cap)", function()
        uilib:Notification("test", "info notif", 3, "info")
        uilib:Notification("test", "success notif", 3, "success")
        uilib:Notification("test", "warning notif", 3, "warning")
        uilib:Notification("test", "error notif", 3, "error")
        uilib:Notification("test", "fifth — extra goes to console", 3, "info")
    end, {icon = "🔔"})

    settingstab:CreateButton("trigger config error (test 3-cap)", function()
        uilib:LoadConfig("this_preset_does_not_exist")
    end, {icon = "🧪", tooltip = "shows 1 error notif, rest go to console"})

    -- ============================================================
    -- COLLAPSIBLE SECTION TAB
    -- ============================================================
    local collapsetab = window:CreateTab("sections")
    collapsetab:CreateDivider("collapsible test")

    local sec1 = collapsetab:CreateCollapsible("advanced aim", "⚙")
    sec1:CreateToggle("predictive aim", function(v) print("predictive:", v) end, {icon = "🔮"})
    sec1:CreateSlider("prediction ms", 0, 500, 120, function(v) print("prediction:", v) end, {icon = "⏱"})

    local sec2 = collapsetab:CreateCollapsible("performance", "🚀")
    sec2:CreateToggle("low graphics", function(v) print("low graphics:", v) end, {icon = "🖥"})
    sec2:CreateSlider("max fps", 30, 240, 144, function(v) print("max fps:", v) end, {icon = "📈"})

    -- ============================================================
    -- SUB-TABS
    -- ============================================================
    local subtabtest = window:CreateTab("sub-tabs")
    subtabtest:CreateDivider("nested pages")

    local sub = subtabtest:CreateSubTab("main")
    local pageA = sub:CreatePage("page a")
    local pageB = sub:CreatePage("page b")

    -- NOTE: pages are Frames; components still append to the tab frame.
    -- this is the known limitation — tells you they exist, doesn't nest yet.
    subtabtest:CreateLabel("page A has content below (known limitation: not nested yet)", {icon = "⚠"})
    subtabtest:CreateToggle("page A toggle", function(v) print("A:", v) end, {icon = "🅰"})
    subtabtest:CreateToggle("page B toggle", function(v) print("B:", v) end, {icon = "🅱"})

    window:Init()

    -- auto-init theme
    window:SetTheme("Dark")

    uilib:Notification("ready", "butter ui loaded. vibecoded with love.", 4, "success")
end)
