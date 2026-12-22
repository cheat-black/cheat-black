--[[
    CHEAT BLACK UI — Multi-Game Edition (RIVALS & ARSENAL) v9.9
    Perbaikan watermark:
    - Watermark jalan begitu State.unlocked = true + State.selectedGame terpilih
    - TIDAK lagi menunggu panelVisible / panel kebuka
    - Siklus tetap: tampil 2 detik → hilang 3 detik (total 5 detik)
    - Efek: gradient sweep, glow pulse, floating Y
    - Ukuran 160x52, teks "CHEAT BLACK" + "VIP"
    - Semua fitur v9.6 utuh: FOV locked 50, Aimbot max 100m, Key Gate, Splash, Selector, ESP, Safety
]]

local RENDER_STEP_NAME = "CheatBlack_Step"
local LAYOUT_FILE      = "cheat_black_layout.json"
local VALID_KEY        = "BLACKX3MK"
local SPLASH_TIME      = 10
local FOV_LOCKED       = 50
local AIM_MAX_DIST     = 100

-- ========== CLEANUP OLD ==========
pcall(function() game:GetService("RunService"):UnbindFromRenderStep(RENDER_STEP_NAME) end)
pcall(function()
    local lp = game:GetService("Players").LocalPlayer
    local pg = lp and lp:FindFirstChild("PlayerGui")
    if pg then
        for _, name in ipairs({ "RivalsIMRAGE_Gui", "RivalsIMRAGE_ESP", "RivalsFovGui", "RivalsToast", "CheatBlack_UI", "CheatBlack_Watermark" }) do
            local old = pg:FindFirstChild(name)
            if old then old:Destroy() end
        end
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Highlight") and obj.Name == "RivalsIMRAGE_HL" then obj:Destroy() end
    end
end)

-- ========== SERVICES ==========
local Players      = game:GetService("Players")
local Workspace    = game:GetService("Workspace")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInput    = game:GetService("UserInputService")
local VirtualUser  = game:GetService("VirtualUser")
local Lighting     = game:GetService("Lighting")
local HttpService  = game:GetService("HttpService")
local LocalPlayer  = Players.LocalPlayer

-- ========== GAME PROFILES ==========
local BASE_CFG = {
    aimbot_enabled    = false,
    aim_instant       = false,
    silent_aim        = false,
    team_check        = true,
    wall_check        = true,
    sticky_target     = true,
    prediction        = true,
    aim_part          = "Head",
    target_priority   = "FOV",

    fov_radius        = FOV_LOCKED,
    fov_visible       = true,
    fov_color         = Color3.fromRGB(255, 140, 40),
    max_distance      = AIM_MAX_DIST,

    esp_enabled       = true,
    esp_highlight     = true,
    esp_box           = true,
    esp_name          = true,
    esp_distance      = true,
    esp_health_bar    = true,
    esp_health_text   = true,
    esp_tracer        = false,
    esp_head_dot      = false,
    esp_offscreen     = true,
    esp_lobby_hide    = true,
    esp_skeleton      = false,
    esp_max_dist      = 1200,
    esp_team_check    = true,

    round_filter      = true,
    fps_guard_enabled = true,
    fps_guard_min     = 24,
    layout_edit_mode  = false,
    toggle_pos_offset = { 120, 90 },
    fps_pos_offset    = { 234, 90 },
    panel_pos_offset  = { 140, 130 },

    vip_anim_bg       = true,
    speed_enabled     = false,
    speed_value       = 24,
    jump_enabled      = false,
    jump_value        = 60,
    anti_afk          = true,
    anti_lag_mc       = false,
}

local GAME_PROFILES = {
    RIVALS = {
        title          = "RIVALS // CHEAT BLACK",
        accent         = Color3.fromRGB(255, 145, 45),
        esp_lobby_hide = true,
        esp_max_dist   = 1200,
        team_attr_keys = { "Team", "Squad", "Alliance", "TeamId", "Group" },
    },
    ARSENAL = {
        title          = "ARSENAL // CHEAT BLACK",
        accent         = Color3.fromRGB(90, 210, 255),
        esp_lobby_hide = false,
        esp_max_dist   = 900,
        team_attr_keys = { "Team", "Squad", "TeamId", "Faction" },
    },
}

local function cloneCfg(src)
    local out = {}
    for k, v in pairs(src) do
        if type(v) == "table" then
            local t = {}
            for i, x in pairs(v) do t[i] = x end
            out[k] = t
        else
            out[k] = v
        end
    end
    return out
end

local function makeGameCfg(gameKey)
    local cfg = cloneCfg(BASE_CFG)
    local prof = GAME_PROFILES[gameKey]
    if prof then
        for k, v in pairs(prof) do
            if k ~= "title" and k ~= "accent" and k ~= "team_attr_keys" then
                cfg[k] = v
            end
        end
    end
    cfg.fov_radius = FOV_LOCKED
    cfg.max_distance = AIM_MAX_DIST
    return cfg
end

local State = {
    unlocked       = false,
    unloaded       = false,
    selectedGame   = nil,
    cfg            = cloneCfg(BASE_CFG),
    espCache       = {},
    espGui         = nil,
    fovGui         = nil,
    fovCircle      = nil,
    panelGui       = nil,
    panelFrame     = nil,
    selectorFrame  = nil,
    animPanelBg    = nil,
    toggleBtn      = nil,
    fpsLabel       = nil,
    panelVisible   = true,
    activeTab      = "Aim",
    tabs           = {},
    pages          = {},
    connections    = {},
    lightingBackup = nil,
    effectBackup   = {},
    emitterBackup  = {},
    lastLagSweep   = 0,
    lastEspScan    = 0,
    fpsFrames      = 0,
    fpsAccum       = 0,
    fpsValue       = 60,

    currentTarget  = nil,
    targetLockTime = 0,
    lockedPlayer   = nil,

    wmGui          = nil,
    wmFrame        = nil,
    wmStroke       = nil,
    wmGradient     = nil,
    wmAnimConn     = nil,
    wmThread       = nil,
    wmActive       = false,
    wmBasePos      = nil,
    wmVisible      = false,
}

local function trackConn(conn)
    table.insert(State.connections, conn)
    return conn
end

local function getParent()
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg then return pg end
    if LocalPlayer then
        pg = LocalPlayer:WaitForChild("PlayerGui", 5)
        if pg then return pg end
    end
    if type(gethui) == "function" then
        local ok, ui = pcall(gethui)
        if ok and ui then return ui end
    end
    return game:GetService("CoreGui")
end

local function getCam() return Workspace.CurrentCamera end
local function dist(a, b) return (a - b).Magnitude end

local function getProfile()
    return GAME_PROFILES[State.selectedGame] or GAME_PROFILES.RIVALS
end

-- ========== TEAM & MATCH CHECKS ==========
local function isTeammate(p)
    if not p or p == LocalPlayer then return true end
    if p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team then return true end
    if p.TeamColor and LocalPlayer.TeamColor and p.TeamColor == LocalPlayer.TeamColor and tostring(p.TeamColor) ~= "White" then
        return true
    end
    local prof = getProfile()
    for _, key in ipairs(prof.team_attr_keys or {}) do
        local a, b = LocalPlayer:GetAttribute(key), p:GetAttribute(key)
        if a ~= nil and b ~= nil and a == b then return true end
    end
    return false
end

local function isInActiveMatch()
    local lpChar = LocalPlayer.Character
    local lpHum = lpChar and lpChar:FindFirstChildOfClass("Humanoid")
    if not lpChar or not lpHum or lpHum.Health <= 0 then return false end
    for _, p in ipairs(Players:GetPlayers()) do
        if isTeammate(p) then continue end
        local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
        if h and h.Health > 0 then return true end
    end
    return false
end

local function getRoot(char)
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
end

-- ========== ANTI-LAG / MC MODE ==========
local EFFECT_CLASSES  = { BloomEffect=true, BlurEffect=true, SunRaysEffect=true, DepthOfFieldEffect=true, ColorCorrectionEffect=true }
local EMITTER_CLASSES = { ParticleEmitter=true, Trail=true, Beam=true, Fire=true, Smoke=true, Sparkles=true }

local function backupLightingOnce()
    if State.lightingBackup then return end
    State.lightingBackup = {
        GlobalShadows = Lighting.GlobalShadows, Brightness = Lighting.Brightness,
        Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
        FogEnd = Lighting.FogEnd, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
        EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
    }
    pcall(function() State.lightingBackup.Technology = Lighting.Technology end)
end

local function sweepEffects(enableMc)
    for _, obj in ipairs(Lighting:GetDescendants()) do
        if EFFECT_CLASSES[obj.ClassName] then
            if enableMc then
                if State.effectBackup[obj] == nil then State.effectBackup[obj] = obj.Enabled end
                obj.Enabled = false
            elseif State.effectBackup[obj] ~= nil then
                obj.Enabled = State.effectBackup[obj]
            end
        end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if EMITTER_CLASSES[obj.ClassName] then
            if enableMc then
                if State.emitterBackup[obj] == nil then State.emitterBackup[obj] = obj.Enabled end
                obj.Enabled = false
            elseif State.emitterBackup[obj] ~= nil then
                obj.Enabled = State.emitterBackup[obj]
            end
        end
    end
end

local function applyAntiLag(enableMc)
    backupLightingOnce()
    if enableMc then
        Lighting.GlobalShadows, Lighting.Brightness = false, 2
        Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190), Color3.fromRGB(205, 205, 205)
        Lighting.FogEnd, Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale = 1e6, 0, 0
        pcall(function() Lighting.Technology = Enum.Technology.Compatibility end)
        sweepEffects(true)
        State.lastLagSweep = os.clock()
    else
        local b = State.lightingBackup
        if b then
            Lighting.GlobalShadows, Lighting.Brightness = b.GlobalShadows, b.Brightness
            Lighting.Ambient, Lighting.OutdoorAmbient = b.Ambient, b.OutdoorAmbient
            Lighting.FogEnd = b.FogEnd
            Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale = b.EnvironmentSpecularScale, b.EnvironmentDiffuseScale
            if b.Technology then pcall(function() Lighting.Technology = b.Technology end) end
        end
        sweepEffects(false)
    end
end

-- ========== WATERMARK (aktif saat main, bukan nunggu panel kebuka) ==========
local function initWatermark()
    if State.wmGui and State.wmGui.Parent then return end
    local pg = getParent()

    local gui = Instance.new("ScreenGui")
    gui.Name           = "CheatBlack_Watermark"
    gui.ResetOnSpawn   = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder   = 200
    gui.Parent         = pg
    State.wmGui        = gui

    local frame = Instance.new("Frame")
    frame.Name                   = "WatermarkFrame"
    frame.AnchorPoint            = Vector2.new(0.5, 0)
    frame.Position               = UDim2.new(0.5, 0, 0.06, 0)
    frame.Size                   = UDim2.fromOffset(160, 52)
    frame.BackgroundColor3       = Color3.fromRGB(12, 13, 19)
    frame.BackgroundTransparency = 0.18
    frame.BorderSizePixel        = 0
    frame.ZIndex                 = 201
    frame.Parent                 = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent       = frame

    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 140, 40)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(175, 95, 255)),
        ColorSequenceKeypoint.new(0.70, Color3.fromRGB(255, 210, 95)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(40, 200, 120)),
    })
    grad.Rotation = 35
    grad.Offset   = Vector2.new(0, 0)
    grad.Parent   = frame
    State.wmGradient = grad

    local stroke = Instance.new("UIStroke")
    stroke.Color        = Color3.fromRGB(255, 140, 40)
    stroke.Thickness    = 1.4
    stroke.Transparency = 0.2
    stroke.Parent       = frame
    State.wmStroke      = stroke

    local title = Instance.new("TextLabel")
    title.Size                   = UDim2.new(1, -10, 0, 22)
    title.Position               = UDim2.fromOffset(5, 4)
    title.BackgroundTransparency = 1
    title.Text                   = "CHEAT BLACK"
    title.TextColor3             = Color3.new(1, 1, 1)
    title.Font                   = Enum.Font.GothamBlack
    title.TextScaled             = true
    title.ZIndex                 = 202
    title.Parent                 = frame

    local titleStroke = Instance.new("UIStroke")
    titleStroke.Color        = Color3.fromRGB(255, 140, 40)
    titleStroke.Thickness    = 1.0
    titleStroke.Transparency = 0.35
    titleStroke.Parent       = title

    local sub = Instance.new("TextLabel")
    sub.Size                   = UDim2.new(1, -10, 0, 16)
    sub.Position               = UDim2.fromOffset(5, 30)
    sub.BackgroundTransparency = 1
    sub.Text                   = "V I P"
    sub.TextColor3             = Color3.fromRGB(255, 200, 95)
    sub.Font                   = Enum.Font.GothamBold
    sub.TextScaled             = true
    sub.ZIndex                 = 202
    sub.Parent                 = frame

    local subStroke = Instance.new("UIStroke")
    subStroke.Color        = Color3.fromRGB(255, 140, 40)
    subStroke.Thickness    = 0.8
    subStroke.Transparency = 0.4
    subStroke.Parent       = sub

    State.wmFrame   = frame
    State.wmActive  = true
    State.wmBasePos = frame.Position
end

local function startWatermarkLoop()
    if State.wmThread then return end
    initWatermark()
    if not State.wmFrame then return end

    local frame  = State.wmFrame
    local stroke = State.wmStroke
    local grad   = State.wmGradient
    frame.Visible = false
    State.wmVisible = false

    State.wmAnimConn = RunService.RenderStepped:Connect(function(dt)
        if State.unloaded or not State.wmFrame or not State.wmVisible then return end
        local t = os.clock()

        if grad then
            grad.Offset = Vector2.new(math.sin(t * 1.5) * 0.5, 0)
            grad.Rotation = 35 + math.sin(t * 0.9) * 25
        end
        if stroke then
            stroke.Thickness    = 1.2 + math.abs(math.sin(t * 2.2)) * 0.8
            stroke.Transparency = 0.15 + math.abs(math.sin(t * 2.2)) * 0.35
        end
        if State.wmBasePos then
            local yOff = math.sin(t * 1.6) * 3
            frame.Position = UDim2.new(State.wmBasePos.X.Scale, State.wmBasePos.X.Offset, State.wmBasePos.Y.Scale, State.wmBasePos.Y.Offset + yOff)
        end
    end)

    State.wmThread = task.spawn(function()
        while not State.unloaded do
            -- FIX: watermark aktif begitu unlocked + game dipilih, tidak nunggu panelVisible
            if State.unlocked and State.selectedGame then
                frame.Visible = true
                State.wmVisible = true
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.fromOffset(130, 42)
                local showTween = TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    BackgroundTransparency = 0.18,
                    Size = UDim2.fromOffset(160, 52),
                })
                showTween:Play()
                showTween.Completed:Wait()

                task.wait(2)

                if not State.unloaded then
                    State.wmVisible = false
                    local hideTween = TweenService:Create(frame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                        BackgroundTransparency = 1,
                        Size = UDim2.fromOffset(120, 38),
                    })
                    hideTween:Play()
                    hideTween.Completed:Wait()
                    frame.Visible = false
                end

                task.wait(3)
            else
                frame.Visible = false
                State.wmVisible = false
                task.wait(0.4)
            end
        end
    end)
end

local function stopWatermark()
    if State.wmAnimConn then pcall(function() State.wmAnimConn:Disconnect() end); State.wmAnimConn = nil end
    if State.wmFrame then pcall(function() State.wmFrame:Destroy() end); State.wmFrame = nil end
    if State.wmGui then pcall(function() State.wmGui:Destroy() end); State.wmGui = nil end
    State.wmStroke = nil
    State.wmGradient = nil
    State.wmVisible = false
end

-- ========== FOV CIRCLE ==========
local function initFOV()
    if State.fovGui and State.fovGui.Parent then return end
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "RivalsFovGui", false, true, 3
    gui.Parent = getParent()
    local circle = Instance.new("Frame")
    circle.Name, circle.AnchorPoint, circle.Position, circle.BackgroundTransparency = "FovCircle", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1
    circle.Parent = gui
    Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
    local stroke = Instance.new("UIStroke")
    stroke.Name, stroke.Thickness, stroke.Color = "Stroke", 2, getProfile().accent
    stroke.Parent = circle
    State.fovGui, State.fovCircle = gui, circle
end

local function stepFOV()
    local cfg = State.cfg
    initFOV()
    cfg.fov_radius = FOV_LOCKED
    if State.fovCircle then
        State.fovCircle.Visible = cfg.fov_visible
        State.fovCircle.Size = UDim2.fromOffset(FOV_LOCKED * 2, FOV_LOCKED * 2)
        local stroke = State.fovCircle:FindFirstChild("Stroke")
        if stroke then
            stroke.Color = State.lockedPlayer and Color3.fromRGB(255, 60, 60) or getProfile().accent
        end
    end
end

-- ========== AIMBOT ENGINE ==========
local function angleBetween(v1, v2)
    return math.acos(math.clamp(v1:Dot(v2), -1, 1))
end

local function clampAngle(currentDir, targetDir, maxRad)
    local ang = angleBetween(currentDir, targetDir)
    if ang <= maxRad then return targetDir end
    local axis = currentDir:Cross(targetDir)
    if axis.Magnitude < 1e-6 then return targetDir end
    axis = axis.Unit
    local cosA, sinA = math.cos(maxRad), math.sin(maxRad)
    return (currentDir * cosA + axis:Cross(currentDir) * sinA + axis * (axis:Dot(currentDir)) * (1 - cosA)).Unit
end

local function getAimPart(char, hum)
    if not char then return nil end
    local mode = State.cfg.aim_part
    if mode == "Auto" then mode = (hum and hum.Health <= 45) and "Torso" or "Head" end
    if mode == "Torso" then
        return char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
    end
    return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
end

local function isVisible(part)
    local cfg = State.cfg
    if not cfg.wall_check then return true end
    local cam = getCam()
    if not cam then return false end

    local origin = cam.CFrame.Position
    local targetPos = part.Position
    local dir = targetPos - origin
    if dir.Magnitude < 1e-3 then return true end

    local ignore = { LocalPlayer.Character, part.Parent }
    for _ = 1, 6 do
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = ignore
        rp.IgnoreWater = true

        local hit = Workspace:Raycast(origin, dir, rp)
        if not hit then return true end
        local inst = hit.Instance
        if not inst then return true end
        if inst:IsDescendantOf(part.Parent) then return true end
        if inst.Transparency >= 0.55 or not inst.CanCollide then
            table.insert(ignore, inst)
        else
            return false
        end
    end
    return false
end

local function getBestTarget()
    local cam = getCam()
    local cfg = State.cfg
    if not cam then return nil end

    local radius = FOV_LOCKED
    local maxDist = math.min(cfg.max_distance or AIM_MAX_DIST, AIM_MAX_DIST)
    local camPos, camLook = cam.CFrame.Position, cam.CFrame.LookVector
    local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
    local best, bestScore = nil, math.huge

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LocalPlayer then continue end
        if cfg.team_check and isTeammate(p) then continue end
        local char = p.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then continue end
        local part = getAimPart(char, hum)
        if not part then continue end

        local d = dist(camPos, part.Position)
        if d > maxDist then continue end

        local toTarget = part.Position - camPos
        if toTarget.Magnitude < 1e-3 then continue end
        toTarget = toTarget.Unit

        local angDeg = math.deg(angleBetween(camLook, toTarget))
        if angDeg > 90 then continue end

        local sp, onScreen = cam:WorldToViewportPoint(part.Position)
        if not onScreen or sp.Z <= 0 then continue end

        local fovDist = (center - Vector2.new(sp.X, sp.Y)).Magnitude
        if fovDist > radius then continue end
        if not isVisible(part) then continue end

        local score
        if cfg.target_priority == "LowestHP" then
            score = hum.Health * 2.5 + fovDist * 0.4 + d * 0.02
        else
            score = fovDist + angDeg * 0.6 + d * 0.02
        end
        if cfg.sticky_target and State.lockedPlayer == p then
            score = score * 0.72
        end
        if score < bestScore then
            best = {
                player = p, char = char, hum = hum,
                part = part, dist = d,
                screen = Vector2.new(sp.X, sp.Y),
                fovDist = fovDist,
            }
            bestScore = score
        end
    end
    return best
end

local function stepAimbot()
    local cfg = State.cfg
    local cam = getCam()
    if not cam or State.unloaded then return end
    if not State.unlocked or not State.selectedGame then return end

    cfg.fov_radius = FOV_LOCKED
    cfg.max_distance = math.min(cfg.max_distance or AIM_MAX_DIST, AIM_MAX_DIST)

    if not cfg.aimbot_enabled then
        State.currentTarget = nil
        State.lockedPlayer = nil
        return
    end

    local t = State.currentTarget
    if t then
        local d = 0
        if t.part and t.part.Parent then
            d = dist(cam.CFrame.Position, t.part.Position)
        end
        local ok = t.player and t.player.Parent
            and t.part and t.part.Parent
            and t.hum and t.hum.Health > 0
            and not (cfg.team_check and isTeammate(t.player))
            and isVisible(t.part)
            and d <= AIM_MAX_DIST
        if not ok then t = nil end
    end

    local now = os.clock()
    if not t or (now - State.targetLockTime > (cfg.sticky_target and 0.25 or 0.05)) then
        local nt = getBestTarget()
        if nt then
            t = nt
            State.targetLockTime = now
        end
    end

    State.currentTarget = t
    State.lockedPlayer = t and t.player or nil

    if not t or not t.part then return end
    if cfg.silent_aim then return end

    local camPos = cam.CFrame.Position
    local aimPos = t.part.Position

    if cfg.prediction and t.char then
        local root = getRoot(t.char)
        if root then
            local vel = root.AssemblyLinearVelocity
            local spd = math.min(vel.Magnitude, 70)
            if spd > 0.1 then
                aimPos = aimPos + vel.Unit * (spd * 0.05)
            end
        end
    end

    local toTarget = aimPos - camPos
    if toTarget.Magnitude < 1e-3 then return end
    toTarget = toTarget.Unit

    local curDir = cam.CFrame.LookVector.Unit
    if math.deg(angleBetween(curDir, toTarget)) < 0.2 then return end

    local newDir
    if cfg.aim_instant then
        newDir = toTarget
    else
        newDir = clampAngle(curDir, toTarget, 0.35)
    end

    cam.CameraType = Enum.CameraType.Custom
    cam.CFrame = CFrame.lookAt(camPos, camPos + newDir)
end

-- ========== ESP ==========
local function destroyESP(p)
    local e = State.espCache[p]
    if not e then return end
    for _, key in ipairs({ "hl", "bb", "box", "arrow" }) do
        if e[key] then pcall(function() e[key]:Destroy() end) end
    end
    State.espCache[p] = nil
end

local function clearAllESP()
    for p in pairs(State.espCache) do destroyESP(p) end
end

local function initESP()
    if State.espGui and State.espGui.Parent then return end
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "RivalsIMRAGE_ESP", false, true, 4
    gui.Parent = getParent()
    State.espGui = gui
end

local function createESP(p)
    local parentGui = getParent()
    initESP()
    local hl = Instance.new("Highlight")
    hl.Name, hl.FillTransparency, hl.OutlineTransparency, hl.DepthMode, hl.Enabled = "RivalsIMRAGE_HL", 0.72, 0.15, Enum.HighlightDepthMode.AlwaysOnTop, false
    hl.Parent = workspace

    local bb = Instance.new("BillboardGui")
    bb.Name, bb.AlwaysOnTop, bb.Size, bb.StudsOffset, bb.Enabled = "RivalsESP_BB", true, UDim2.fromOffset(170, 52), Vector3.new(0, 3.2, 0), false
    bb.Parent = parentGui

    local info = Instance.new("TextLabel")
    info.Size, info.BackgroundTransparency, info.Font, info.TextSize, info.TextColor3, info.TextStrokeTransparency = UDim2.fromScale(1, 0.55), 1, Enum.Font.GothamBold, 12, Color3.new(1, 1, 1), 0.35
    info.Parent = bb

    local hpBg = Instance.new("Frame")
    hpBg.Position, hpBg.Size, hpBg.BackgroundColor3, hpBg.BorderSizePixel = UDim2.fromOffset(15, 32), UDim2.fromOffset(140, 6), Color3.fromRGB(25, 25, 30), 0
    hpBg.Parent = bb
    local hpFill = Instance.new("Frame")
    hpFill.Size, hpFill.BackgroundColor3, hpFill.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(70, 220, 110), 0
    hpFill.Parent = hpBg

    local box = Instance.new("Frame")
    box.BackgroundTransparency, box.Visible, box.Parent = 1, false, State.espGui
    local boxStroke = Instance.new("UIStroke")
    boxStroke.Thickness, boxStroke.Color, boxStroke.Parent = 1.5, Color3.fromRGB(255, 80, 80), box

    local arrow = Instance.new("TextLabel")
    arrow.AnchorPoint, arrow.Size, arrow.BackgroundTransparency, arrow.Font, arrow.TextSize, arrow.Text, arrow.TextColor3, arrow.Visible, arrow.Parent = Vector2.new(0.5, 0.5), UDim2.fromOffset(28, 28), 1, Enum.Font.GothamBlack, 20, "^", Color3.fromRGB(255, 90, 90), false, State.espGui

    local entry = { hl=hl, bb=bb, info=info, hpBg=hpBg, hpFill=hpFill, box=box, boxStroke=boxStroke, arrow=arrow }
    State.espCache[p] = entry
    return entry
end

local function stepESP()
    local cam = getCam()
    local cfg = State.cfg
    if not cam or State.unloaded or not State.unlocked or not State.selectedGame then return end
    if not cfg.esp_enabled or (cfg.esp_lobby_hide and not isInActiveMatch()) then
        clearAllESP()
        return
    end

    local now = os.clock()
    if (now - State.lastEspScan) < 0.04 then return end
    State.lastEspScan = now

    local lowFps = cfg.fps_guard_enabled and (State.fpsValue < cfg.fps_guard_min)
    local useHighlight = cfg.esp_highlight and not lowFps
    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local accent = getProfile().accent

    for p in pairs(State.espCache) do
        if not p.Parent or not Players:FindFirstChild(p.Name) then destroyESP(p) end
    end

    for _, p in ipairs(Players:GetPlayers()) do
        if p == LocalPlayer or (cfg.esp_team_check and isTeammate(p)) then destroyESP(p); continue end
        local char = p.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = getRoot(char)
        if not char or not hum or hum.Health <= 0 or not root then destroyESP(p); continue end
        local d = dist(cam.CFrame.Position, root.Position)
        if d > cfg.esp_max_dist then destroyESP(p); continue end

        local e = State.espCache[p] or createESP(p)
        e.hl.Adornee, e.hl.FillColor, e.hl.OutlineColor, e.hl.Enabled = char, accent, accent, useHighlight

        local sp, onScreen = cam:WorldToViewportPoint(root.Position)
        if onScreen and sp.Z > 0 then
            e.arrow.Visible = false
            local height = math.clamp(2400 / sp.Z, 28, 320)
            local width = height * 0.6
            e.box.Visible = cfg.esp_box
            if cfg.esp_box then
                e.box.Position = UDim2.fromOffset(sp.X - width * 0.5, sp.Y - height * 0.5)
                e.box.Size = UDim2.fromOffset(width, height)
                e.boxStroke.Color = accent
            end

            local parts = {}
            if cfg.esp_name then table.insert(parts, p.DisplayName) end
            if cfg.esp_distance then table.insert(parts, math.floor(d) .. "m") end
            if cfg.esp_health_text then table.insert(parts, math.floor(hum.Health) .. "HP") end
            e.info.Text, e.info.TextColor3 = table.concat(parts, " | "), accent

            local hpRatio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
            e.hpBg.Visible = cfg.esp_health_bar
            e.hpFill.Size = UDim2.fromScale(hpRatio, 1)
            e.hpFill.BackgroundColor3 = Color3.fromRGB(255 * (1 - hpRatio), 220 * hpRatio, 80)
            e.bb.Adornee = root
            e.bb.Enabled = (cfg.esp_name or cfg.esp_distance or cfg.esp_health_bar or cfg.esp_health_text)
        else
            e.box.Visible, e.bb.Enabled = false, false
            if cfg.esp_offscreen then
                local rel = cam.CFrame:PointToObjectSpace(root.Position)
                local dir = Vector2.new(rel.X, -rel.Y)
                dir = dir.Magnitude < 1e-3 and Vector2.new(0, -1) or dir.Unit
                local pos = center + dir * math.min(vp.X, vp.Y) * 0.36
                e.arrow.Position, e.arrow.Rotation, e.arrow.TextColor3, e.arrow.Visible = UDim2.fromOffset(pos.X, pos.Y), math.deg(math.atan2(dir.Y, dir.X)) + 90, accent, true
            else
                e.arrow.Visible = false
            end
        end
    end
end

-- ========== DRAG & LAYOUT SAVE ==========
local function makeDraggable(handle, target, canDragFn)
    handle.Active = true
    target.Active = true
    local dragging = false
    local dragStart = Vector2.zero
    local startPos = UDim2.new()

    trackConn(handle.InputBegan:Connect(function(input)
        if canDragFn and not canDragFn() then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = Vector2.new(input.Position.X, input.Position.Y)
            startPos = target.Position
        end
    end))

    trackConn(UserInput.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))

    trackConn(UserInput.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

local function saveLayoutOffsets()
    local cfg = State.cfg
    local function readPos(obj, fallback)
        if not obj then return fallback end
        return { math.floor(obj.Position.X.Offset), math.floor(obj.Position.Y.Offset) }
    end
    cfg.toggle_pos_offset = readPos(State.toggleBtn, cfg.toggle_pos_offset)
    cfg.fps_pos_offset    = readPos(State.fpsLabel, cfg.fps_pos_offset)
    cfg.panel_pos_offset  = readPos(State.panelFrame, cfg.panel_pos_offset)
    if type(writefile) == "function" then
        pcall(function()
            writefile(LAYOUT_FILE, HttpService:JSONEncode({
                toggle = cfg.toggle_pos_offset, fps = cfg.fps_pos_offset, panel = cfg.panel_pos_offset,
            }))
        end)
    end
end

local function loadLayoutOffsets()
    local cfg = State.cfg
    if type(isfile) == "function" and type(readfile) == "function" and isfile(LAYOUT_FILE) then
        pcall(function()
            local data = HttpService:JSONDecode(readfile(LAYOUT_FILE))
            if type(data) == "table" then
                if type(data.toggle) == "table" then cfg.toggle_pos_offset = data.toggle end
                if type(data.fps) == "table" then cfg.fps_pos_offset = data.fps end
                if type(data.panel) == "table" then cfg.panel_pos_offset = data.panel end
            end
        end)
    end
    if State.toggleBtn then State.toggleBtn.Position = UDim2.fromOffset(cfg.toggle_pos_offset[1], cfg.toggle_pos_offset[2]) end
    if State.fpsLabel then State.fpsLabel.Position = UDim2.fromOffset(cfg.fps_pos_offset[1], cfg.fps_pos_offset[2]) end
    if State.panelFrame then
        local px, py = cfg.panel_pos_offset[1], cfg.panel_pos_offset[2]
        if px < 0 or px > 1400 or py < 0 or py > 800 then
            State.panelFrame.Position = UDim2.new(0.5, -200, 0.5, -125)
        else
            State.panelFrame.Position = UDim2.fromOffset(px, py)
        end
    end
end

-- ========== VIP PANEL BG ==========
local function attachAnimatedPanelBg(panel, body)
    if panel:FindFirstChild("AnimatedVipBg") then
        panel.AnimatedVipBg:Destroy()
    end

    local bg = Instance.new("Frame")
    bg.Name = "AnimatedVipBg"
    bg.Size = UDim2.new(1, -124, 1, -44)
    bg.Position = UDim2.fromOffset(118, 40)
    bg.BackgroundColor3 = Color3.fromRGB(16, 15, 26)
    bg.BorderSizePixel = 0
    bg.ClipsDescendants = true
    bg.ZIndex = 1
    bg.Parent = panel
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)

    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(32, 18, 56)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(95, 42, 175)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(22, 120, 88)),
    })
    grad.Rotation = 35
    grad.Parent = bg

    local overlay = Instance.new("Frame")
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = Color3.fromRGB(10, 11, 16)
    overlay.BackgroundTransparency = 0.58
    overlay.BorderSizePixel = 0
    overlay.ZIndex = 2
    overlay.Parent = bg

    body.ZIndex = 3
    body.BackgroundTransparency = 1
    State.animPanelBg = bg
end

-- ========== UNLOAD ==========
local function unloadAll()
    if State.unloaded then return end
    State.unloaded = true
    pcall(function() RunService:UnbindFromRenderStep(RENDER_STEP_NAME) end)
    for _, c in ipairs(State.connections) do pcall(function() c:Disconnect() end) end
    State.connections = {}
    clearAllESP()
    stopWatermark()
    if State.cfg.anti_lag_mc then applyAntiLag(false) end
    local pg = getParent()
    if pg then
        for _, name in ipairs({ "RivalsIMRAGE_Gui", "RivalsIMRAGE_ESP", "RivalsFovGui", "RivalsToast", "CheatBlack_UI" }) do
            local old = pg:FindFirstChild(name)
            if old then pcall(function() old:Destroy() end) end
        end
    end
end

-- ========== UI BUILDER ==========
local function addToggle(parent, label, key, onChange)
    local cfg = State.cfg
    local row = Instance.new("TextButton")
    row.Size, row.TextColor3, row.Font, row.TextSize, row.AutoButtonColor, row.ZIndex, row.Parent = UDim2.new(1, -8, 0, 32), Color3.fromRGB(235, 238, 245), Enum.Font.GothamMedium, 12, false, 6, parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    local function refresh()
        local v = cfg[key]
        row.Text = string.format("  %s : %s", label, v and "ON" or "OFF")
        row.BackgroundColor3 = v and Color3.fromRGB(48, 32, 24) or Color3.fromRGB(28, 30, 38)
    end
    refresh()
    row.MouseButton1Click:Connect(function()
        cfg[key] = not cfg[key]
        refresh()
        if onChange then onChange(cfg[key]) end
    end)
    return row
end

local function addCycle(parent, label, key, options, onChange)
    local cfg = State.cfg
    local row = Instance.new("TextButton")
    row.Size, row.BackgroundColor3, row.TextColor3, row.Font, row.TextSize, row.ZIndex, row.Parent = UDim2.new(1, -8, 0, 32), Color3.fromRGB(28, 30, 38), Color3.fromRGB(255, 175, 90), Enum.Font.GothamBold, 12, 6, parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    local function refresh() row.Text = string.format("  %s : %s", label, tostring(cfg[key])) end
    refresh()
    row.MouseButton1Click:Connect(function()
        local idx = 1
        for i, opt in ipairs(options) do if opt == cfg[key] then idx = i break end end
        cfg[key] = options[(idx % #options) + 1]
        refresh()
        if onChange then onChange(cfg[key]) end
    end)
    return row
end

local function addLockedLabel(parent, label, value)
    local row = Instance.new("Frame")
    row.Size, row.BackgroundColor3, row.ZIndex, row.Parent = UDim2.new(1, -8, 0, 32), Color3.fromRGB(28, 30, 38), 6, parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
    local lbl = Instance.new("TextLabel")
    lbl.Size, lbl.Position, lbl.BackgroundTransparency, lbl.TextXAlignment, lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.ZIndex, lbl.Parent =
        UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), 1, Enum.TextXAlignment.Left, Color3.fromRGB(255, 175, 90), Enum.Font.GothamBold, 12, 7, row
    lbl.Text = string.format("  %s : %s", label, tostring(value))
    return row
end

local function addSlider(parent, label, key, minVal, maxVal, step)
    local cfg = State.cfg
    step = step or 1
    local holder = Instance.new("Frame")
    holder.Size, holder.BackgroundColor3, holder.BackgroundTransparency, holder.ZIndex, holder.Parent = UDim2.new(1, -8, 0, 48), Color3.fromRGB(26, 28, 37), 0.15, 6, parent
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Size, lbl.Position, lbl.BackgroundTransparency, lbl.TextXAlignment, lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.ZIndex, lbl.Parent = UDim2.new(1, -12, 0, 20), UDim2.fromOffset(8, 2), 1, Enum.TextXAlignment.Left, Color3.fromRGB(255, 185, 95), Enum.Font.GothamBold, 12, 7, holder

    local track = Instance.new("Frame")
    track.Size, track.Position, track.BackgroundColor3, track.BorderSizePixel, track.ZIndex, track.Parent = UDim2.new(1, -16, 0, 10), UDim2.fromOffset(8, 29), Color3.fromRGB(45, 49, 64), 0, 7, holder
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Size, fill.BackgroundColor3, fill.BorderSizePixel, fill.ZIndex, fill.Parent = UDim2.fromScale(0, 1), Color3.fromRGB(225, 115, 35), 0, 8, track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local function sync()
        local v = math.clamp(tonumber(cfg[key]) or minVal, minVal, maxVal)
        cfg[key] = v
        local ratio = (maxVal > minVal) and ((v - minVal) / (maxVal - minVal)) or 0
        fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
        lbl.Text = string.format("  %s : %d / %d", label, math.floor(v + 0.5), maxVal)
    end
    sync()

    local dragging = false
    local function updateFromX(x)
        local ratio = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local raw = minVal + ratio * (maxVal - minVal)
        cfg[key] = math.clamp(math.floor(raw / step + 0.5) * step, minVal, maxVal)
        sync()
    end

    trackConn(track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromX(input.Position.X)
        end
    end))
    trackConn(UserInput.InputChanged:Connect(function(input)
        if not dragging then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            updateFromX(input.Position.X)
        end
    end))
    trackConn(UserInput.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    return holder, sync
end

local function addAction(parent, label, color, callback)
    local btn = Instance.new("TextButton")
    btn.Size, btn.BackgroundColor3, btn.TextColor3, btn.Font, btn.TextSize, btn.Text, btn.ZIndex, btn.Parent = UDim2.new(1, -8, 0, 32), color, Color3.new(1, 1, 1), Enum.Font.GothamBold, 12, label, 6, parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(callback)
    return btn
end

local function clearGamePanel()
    clearAllESP()
    if State.toggleBtn then State.toggleBtn:Destroy(); State.toggleBtn = nil end
    if State.fpsLabel then State.fpsLabel:Destroy(); State.fpsLabel = nil end
    if State.panelFrame then State.panelFrame:Destroy(); State.panelFrame = nil end
    State.animPanelBg = nil
    State.tabs = {}
    State.pages = {}
end

local showGameSelector

local function buildUI(gui, gameKey)
    State.selectedGame = gameKey
    State.cfg = makeGameCfg(gameKey)
    clearGamePanel()

    local prof = getProfile()
    local cfg = State.cfg

    gui = gui or State.panelGui
    if not gui then
        gui = Instance.new("ScreenGui")
        gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ZIndexBehavior = "CheatBlack_UI", false, true, 50, Enum.ZIndexBehavior.Sibling
        gui.Parent = getParent()
        State.panelGui = gui
    end

    local toggle = Instance.new("TextButton")
    toggle.Name, toggle.Size, toggle.Position, toggle.BackgroundColor3, toggle.TextColor3, toggle.Font, toggle.TextSize, toggle.Text, toggle.ZIndex = "ToggleBtn", UDim2.fromOffset(108, 30), UDim2.fromOffset(120, 90), Color3.fromRGB(20, 22, 28), prof.accent, Enum.Font.GothamBold, 12, gameKey .. ": ON", 10
    toggle.Parent = gui
    State.toggleBtn = toggle
    makeDraggable(toggle, toggle)

    local fps = Instance.new("TextLabel")
    fps.Name, fps.Size, fps.Position, fps.BackgroundColor3, fps.TextColor3, fps.Font, fps.TextSize, fps.Text, fps.ZIndex = "FpsStrip", UDim2.fromOffset(82, 30), UDim2.fromOffset(234, 90), Color3.fromRGB(20, 22, 28), Color3.fromRGB(160, 235, 175), Enum.Font.GothamBold, 12, "60 FPS", 10
    fps.Parent = gui
    State.fpsLabel = fps
    makeDraggable(fps, fps, function() return cfg.layout_edit_mode end)

    local panel = Instance.new("Frame")
    panel.Name, panel.Size, panel.Position, panel.BackgroundColor3, panel.BorderSizePixel, panel.Active, panel.Visible, panel.ZIndex = "Panel", UDim2.fromOffset(400, 250), UDim2.new(0.5, -200, 0.5, -125), Color3.fromRGB(22, 25, 33), 0, true, true, 8
    panel.Parent = gui
    State.panelFrame = panel
    Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 8)
    local pStroke = Instance.new("UIStroke")
    pStroke.Color, pStroke.Thickness, pStroke.Parent = prof.accent, 1, panel

    local header = Instance.new("Frame")
    header.Size, header.BackgroundColor3, header.BorderSizePixel, header.Active, header.ZIndex, header.Parent = UDim2.new(1, 0, 0, 36), Color3.fromRGB(30, 34, 45), 0, true, 5, panel
    makeDraggable(header, panel)

    local title = Instance.new("TextLabel")
    title.Size, title.Position, title.BackgroundTransparency, title.TextXAlignment, title.TextColor3, title.Font, title.TextSize, title.Text, title.ZIndex = UDim2.new(1, -96, 1, 0), UDim2.fromOffset(12, 0), 1, Enum.TextXAlignment.Left, Color3.new(1, 1, 1), Enum.Font.GothamBold, 13, prof.title, 6
    title.Parent = header

    local switchBtn = Instance.new("TextButton")
    switchBtn.Size, switchBtn.Position, switchBtn.BackgroundColor3, switchBtn.TextColor3, switchBtn.Font, switchBtn.TextSize, switchBtn.Text, switchBtn.ZIndex = UDim2.fromOffset(48, 24), UDim2.new(1, -94, 0.5, -12), Color3.fromRGB(48, 54, 72), Color3.new(1, 1, 1), Enum.Font.GothamBold, 10, "GAMES", 6
    switchBtn.Parent = header
    Instance.new("UICorner", switchBtn).CornerRadius = UDim.new(0, 5)
    switchBtn.MouseButton1Click:Connect(function()
        clearGamePanel()
        showGameSelector(gui)
    end)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size, closeBtn.Position, closeBtn.BackgroundColor3, closeBtn.TextColor3, closeBtn.Font, closeBtn.TextSize, closeBtn.Text, closeBtn.ZIndex = UDim2.fromOffset(32, 24), UDim2.new(1, -40, 0.5, -12), Color3.fromRGB(55, 60, 74), Color3.new(1, 1, 1), Enum.Font.GothamBold, 12, "X", 6
    closeBtn.Parent = header
    closeBtn.MouseButton1Click:Connect(function() State.panelVisible = false; panel.Visible = false end)

    toggle.MouseButton1Click:Connect(function()
        State.panelVisible = not State.panelVisible
        panel.Visible = State.panelVisible
        toggle.Text = State.panelVisible and (gameKey .. ": ON") or (gameKey .. ": OFF")
    end)

    local tabBar = Instance.new("Frame")
    tabBar.Size, tabBar.Position, tabBar.BackgroundTransparency, tabBar.ZIndex, tabBar.Parent = UDim2.new(0, 106, 1, -44), UDim2.fromOffset(6, 40), 1, 5, panel
    local tabLayout = Instance.new("UIListLayout")
    tabLayout.Padding = UDim.new(0, 5)
    tabLayout.Parent = tabBar

    local body = Instance.new("Frame")
    body.Size, body.Position, body.BackgroundColor3, body.BackgroundTransparency, body.ZIndex, body.Parent = UDim2.new(1, -124, 1, -44), UDim2.fromOffset(118, 40), Color3.fromRGB(18, 20, 27), 1, 4, panel
    attachAnimatedPanelBg(panel, body)

    local tabNames = { "Aim", "ESP", "Safety" }
    local function selectTab(name)
        State.activeTab = name
        for n, page in pairs(State.pages) do page.Visible = (n == name) end
        for n, btn in pairs(State.tabs) do
            btn.BackgroundColor3 = (n == name) and Color3.fromRGB(210, 105, 30) or Color3.fromRGB(32, 36, 46)
        end
    end

    for _, name in ipairs(tabNames) do
        local tb = Instance.new("TextButton")
        tb.Size, tb.BackgroundColor3, tb.TextColor3, tb.Font, tb.TextSize, tb.Text, tb.ZIndex = UDim2.new(1, 0, 0, 32), Color3.fromRGB(32, 36, 46), Color3.new(1, 1, 1), Enum.Font.GothamBold, 12, name, 5
        tb.Parent = tabBar
        Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
        State.tabs[name] = tb

        local page = Instance.new("ScrollingFrame")
        page.Size, page.CanvasSize, page.AutomaticCanvasSize, page.ScrollBarThickness, page.BackgroundTransparency, page.Active, page.Visible, page.ZIndex = UDim2.fromScale(1, 1), UDim2.new(0, 0, 0, 0), Enum.AutomaticSize.Y, 4, 1, true, false, 5
        page.Parent = body
        local pl = Instance.new("UIListLayout")
        pl.Padding, pl.Parent = UDim.new(0, 5), page
        State.pages[name] = page

        tb.MouseButton1Click:Connect(function() selectTab(name) end)
    end

    local aimP = State.pages.Aim
    addToggle(aimP, "Aimbot", "aimbot_enabled")
    addToggle(aimP, "Instant Aim", "aim_instant")
    addToggle(aimP, "Silent Aim", "silent_aim")

    addLockedLabel(aimP, "FOV", FOV_LOCKED .. " (LOCKED)")
    addLockedLabel(aimP, "Aim Max Dist", AIM_MAX_DIST .. "m (LOCKED)")

    addToggle(aimP, "FOV Circle", "fov_visible")
    addToggle(aimP, "Team Check", "team_check")
    addToggle(aimP, "Wall Check", "wall_check")
    addToggle(aimP, "Sticky Target", "sticky_target")
    addToggle(aimP, "Prediction", "prediction")
    addCycle(aimP, "Aim Part", "aim_part", { "Head", "Torso", "Auto" })
    addCycle(aimP, "Priority", "target_priority", { "FOV", "LowestHP" })

    local espP = State.pages.ESP
    addToggle(espP, "ESP Master", "esp_enabled")
    addToggle(espP, "Highlight", "esp_highlight")
    addToggle(espP, "Box", "esp_box")
    addToggle(espP, "Name", "esp_name")
    addToggle(espP, "Distance", "esp_distance")
    addToggle(espP, "Health Bar", "esp_health_bar")
    addToggle(espP, "Offscreen Arrows", "esp_offscreen")
    addToggle(espP, "Lobby Auto-Hide", "esp_lobby_hide")
    addToggle(espP, "ESP Team Check", "esp_team_check")

    local safeP = State.pages.Safety
    addToggle(safeP, "VIP BG", "vip_anim_bg", function(v)
        if State.animPanelBg then State.animPanelBg.Visible = v end
    end)
    addToggle(safeP, "FPS Guard (<24)", "fps_guard_enabled")
    addToggle(safeP, "Layout Edit Mode", "layout_edit_mode", function(v)
        if State.fpsLabel then State.fpsLabel.Active = v end
        if not v then saveLayoutOffsets() end
    end)
    addToggle(safeP, "Speed", "speed_enabled")
    addToggle(safeP, "Jump", "jump_enabled")
    addToggle(safeP, "Anti-AFK", "anti_afk")
    addToggle(safeP, "Anti-Lag (MC)", "anti_lag_mc", function(v) applyAntiLag(v) end)
    addAction(safeP, "Reset CFG", Color3.fromRGB(55, 65, 85), function()
        State.cfg = makeGameCfg(gameKey)
        applyAntiLag(State.cfg.anti_lag_mc)
    end)
    addAction(safeP, "Panic Unload", Color3.fromRGB(165, 40, 40), unloadAll)

    loadLayoutOffsets()
    State.panelVisible = true
    panel.Visible = true
    selectTab(State.activeTab)
end

-- ========== GAME SELECTOR ==========
showGameSelector = function(gui)
    State.selectedGame = nil
    clearAllESP()
    if State.selectorFrame then State.selectorFrame:Destroy() end

    local box = Instance.new("Frame")
    box.Name = "GameSelector"
    box.AnchorPoint = Vector2.new(0.5, 0.5)
    box.Position = UDim2.fromScale(0.5, 0.5)
    box.Size = UDim2.fromOffset(340, 190)
    box.BackgroundColor3 = Color3.fromRGB(17, 19, 26)
    box.BorderSizePixel = 0
    box.ZIndex = 80
    box.Parent = gui
    State.selectorFrame = box
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
    local stroke = Instance.new("UIStroke")
    stroke.Color, stroke.Thickness, stroke.Parent = Color3.fromRGB(165, 95, 255), 1.5, box

    local header = Instance.new("Frame")
    header.Size, header.BackgroundColor3, header.BorderSizePixel, header.ZIndex, header.Parent = UDim2.new(1, 0, 0, 40), Color3.fromRGB(27, 30, 40), 0, 81, box
    makeDraggable(header, box)

    local lbl = Instance.new("TextLabel")
    lbl.Size, lbl.Position, lbl.BackgroundTransparency, lbl.TextXAlignment, lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.Text, lbl.ZIndex = UDim2.new(1, -16, 1, 0), UDim2.fromOffset(14, 0), 1, Enum.TextXAlignment.Left, Color3.new(1, 1, 1), Enum.Font.GothamBold, 14, "SELECT GAME PANEL", 82
    lbl.Parent = header

    local rivalsBtn = Instance.new("TextButton")
    rivalsBtn.Size, rivalsBtn.Position, rivalsBtn.BackgroundColor3, rivalsBtn.TextColor3, rivalsBtn.Font, rivalsBtn.TextSize, rivalsBtn.Text, rivalsBtn.ZIndex = UDim2.new(1, -32, 0, 46), UDim2.fromOffset(16, 58), Color3.fromRGB(58, 34, 20), Color3.fromRGB(255, 165, 70), Enum.Font.GothamBlack, 15, "RIVALS", 82
    rivalsBtn.Parent = box
    Instance.new("UICorner", rivalsBtn).CornerRadius = UDim.new(0, 8)

    local arsenalBtn = Instance.new("TextButton")
    arsenalBtn.Size, arsenalBtn.Position, arsenalBtn.BackgroundColor3, arsenalBtn.TextColor3, arsenalBtn.Font, arsenalBtn.TextSize, arsenalBtn.Text, arsenalBtn.ZIndex = UDim2.new(1, -32, 0, 46), UDim2.fromOffset(16, 118), Color3.fromRGB(20, 45, 62), Color3.fromRGB(115, 220, 255), Enum.Font.GothamBlack, 15, "ARSENAL", 82
    arsenalBtn.Parent = box
    Instance.new("UICorner", arsenalBtn).CornerRadius = UDim.new(0, 8)

    local function pick(gameKey)
        if State.selectorFrame then State.selectorFrame:Destroy(); State.selectorFrame = nil end
        State.unlocked = true
        local ok, err = pcall(buildUI, gui, gameKey)
        if not ok then warn("[CHEAT BLACK] buildUI error: " .. tostring(err)) end
        startWatermarkLoop()
    end

    rivalsBtn.MouseButton1Click:Connect(function() pick("RIVALS") end)
    arsenalBtn.MouseButton1Click:Connect(function() pick("ARSENAL") end)
end

-- ========== SPLASH ==========
local function showWelcomeSplash(gui, onDone)
    local backdrop = Instance.new("Frame")
    backdrop.Name = "WelcomeBackdrop"
    backdrop.Size = UDim2.fromScale(1, 1)
    backdrop.BackgroundColor3 = Color3.fromRGB(7, 8, 12)
    backdrop.BackgroundTransparency = 0.12
    backdrop.BorderSizePixel = 0
    backdrop.ZIndex = 100
    backdrop.Parent = gui

    local card = Instance.new("Frame")
    card.Name = "WelcomeCard"
    card.AnchorPoint = Vector2.new(0.5, 0.5)
    card.Position = UDim2.fromScale(0.5, 0.5)
    card.Size = UDim2.new(0.72, 0, 0, 210)
    card.BackgroundColor3 = Color3.fromRGB(16, 17, 25)
    card.BorderSizePixel = 0
    card.ClipsDescendants = true
    card.ZIndex = 101
    card.Parent = backdrop
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)

    local cardStroke = Instance.new("UIStroke")
    cardStroke.Color, cardStroke.Thickness, cardStroke.Parent = Color3.fromRGB(175, 95, 255), 2, card

    local welcomeTitle = Instance.new("TextLabel")
    welcomeTitle.Size, welcomeTitle.Position, welcomeTitle.BackgroundTransparency, welcomeTitle.TextScaled, welcomeTitle.Font, welcomeTitle.TextColor3, welcomeTitle.Text, welcomeTitle.ZIndex = UDim2.new(1, -24, 0, 64), UDim2.new(0, 12, 0, 24), 1, true, Enum.Font.GothamBlack, Color3.new(1, 1, 1), "WELCOME TO PANEL BLACK", 102
    welcomeTitle.Parent = card

    local sub = Instance.new("TextLabel")
    sub.Size, sub.Position, sub.BackgroundTransparency, sub.Font, sub.TextSize, sub.TextColor3, sub.Text, sub.ZIndex = UDim2.new(1, -24, 0, 26), UDim2.new(0, 12, 0, 94), 1, Enum.Font.GothamBold, 14, Color3.fromRGB(215, 190, 255), "LOADING VIP MODULES... 10s", 102
    sub.Parent = card

    local barBg = Instance.new("Frame")
    barBg.Size, barBg.Position, barBg.BackgroundColor3, barBg.BorderSizePixel, barBg.ZIndex = UDim2.new(1, -44, 0, 18), UDim2.new(0, 22, 0, 138), Color3.fromRGB(30, 33, 46), 0, 102
    barBg.Parent = card
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local barFill = Instance.new("Frame")
    barFill.Size, barFill.BackgroundColor3, barFill.BorderSizePixel, barFill.ZIndex = UDim2.new(0, 0, 1, 0), Color3.fromRGB(165, 85, 245), 0, 103
    barFill.Parent = barBg
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

    local tween = TweenService:Create(barFill, TweenInfo.new(SPLASH_TIME, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
    tween:Play()

    task.spawn(function()
        local elapsed = 0
        while elapsed < SPLASH_TIME and backdrop.Parent and not State.unloaded do
            local dt = RunService.RenderStepped:Wait()
            elapsed += dt
            local pct = math.clamp(math.floor((elapsed / SPLASH_TIME) * 100), 0, 100)
            local rem = math.max(0, math.ceil(SPLASH_TIME - elapsed))
            sub.Text = string.format("LOADING VIP MODULES... %d%% (%ds)", pct, rem)
        end

        if backdrop.Parent then
            local fade = TweenService:Create(backdrop, TweenInfo.new(0.35), { BackgroundTransparency = 1 })
            fade:Play()
            fade.Completed:Wait()
            backdrop:Destroy()
        end
        if onDone and not State.unloaded then onDone() end
    end)
end

-- ========== KEY GATE ==========
local function buildKeyGate()
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ZIndexBehavior = "CheatBlack_UI", false, true, 60, Enum.ZIndexBehavior.Sibling
    gui.Parent = getParent()
    State.panelGui = gui

    local keyBox = Instance.new("Frame")
    keyBox.Name, keyBox.Size, keyBox.Position, keyBox.BackgroundColor3, keyBox.BorderSizePixel = "KeyFrame", UDim2.fromOffset(330, 180), UDim2.new(0.5, -165, 0.5, -90), Color3.fromRGB(17, 19, 26), 0
    keyBox.Parent = gui
    Instance.new("UICorner", keyBox).CornerRadius = UDim.new(0, 10)
    local kStroke = Instance.new("UIStroke")
    kStroke.Color, kStroke.Thickness, kStroke.Parent = Color3.fromRGB(165, 95, 255), 1.4, keyBox

    local kHeader = Instance.new("Frame")
    kHeader.Size, kHeader.BackgroundColor3, kHeader.BorderSizePixel, kHeader.Parent = UDim2.new(1, 0, 0, 38), Color3.fromRGB(27, 30, 40), 0, keyBox
    makeDraggable(kHeader, keyBox)

    local kTitle = Instance.new("TextLabel")
    kTitle.Size, kTitle.Position, kTitle.BackgroundTransparency, kTitle.TextXAlignment, kTitle.TextColor3, kTitle.Font, kTitle.TextSize, kTitle.Text = UDim2.new(1, -16, 1, 0), UDim2.fromOffset(12, 0), 1, Enum.TextXAlignment.Left, Color3.new(1, 1, 1), Enum.Font.GothamBold, 14, "CHEAT BLACK"
    kTitle.Parent = kHeader

    local input = Instance.new("TextBox")
    input.Size, input.Position, input.BackgroundColor3, input.TextColor3, input.PlaceholderText, input.PlaceholderColor3, input.Font, input.TextSize, input.ClearTextOnFocus, input.Text = UDim2.new(1, -28, 0, 38), UDim2.fromOffset(14, 54), Color3.fromRGB(28, 31, 42), Color3.new(1, 1, 1), "Enter Key...", Color3.fromRGB(145, 150, 168), Enum.Font.GothamBold, 13, false, ""
    input.Parent = keyBox
    Instance.new("UICorner", input).CornerRadius = UDim.new(0, 7)

    local status = Instance.new("TextLabel")
    status.Size, status.Position, status.BackgroundTransparency, status.TextXAlignment, status.TextColor3, status.Font, status.TextSize, status.Text = UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 96), 1, Enum.TextXAlignment.Left, Color3.fromRGB(215, 185, 255), Enum.Font.GothamMedium, 11, "Key required to unlock panel"
    status.Parent = keyBox

    local submit = Instance.new("TextButton")
    submit.Size, submit.Position, submit.BackgroundColor3, submit.TextColor3, submit.Font, submit.TextSize, submit.Text = UDim2.new(1, -28, 0, 36), UDim2.fromOffset(14, 124), Color3.fromRGB(145, 75, 225), Color3.new(1, 1, 1), Enum.Font.GothamBold, 13, "UNLOCK"
    submit.Parent = keyBox
    Instance.new("UICorner", submit).CornerRadius = UDim.new(0, 7)

    local unlocking = false
    submit.MouseButton1Click:Connect(function()
        if unlocking then return end
        local entered = string.gsub(input.Text, "%s+", "")
        if entered == VALID_KEY then
            unlocking = true
            keyBox:Destroy()
            showWelcomeSplash(gui, function()
                showGameSelector(gui)
            end)
        else
            status.TextColor3 = Color3.fromRGB(255, 85, 85)
            status.Text = "Invalid key"
        end
    end)
end

-- ========== MAIN LOOP ==========
local gateOk, gateErr = pcall(buildKeyGate)
if not gateOk then warn("[CHEAT BLACK] KeyGate error: " .. tostring(gateErr)) end

trackConn(LocalPlayer.Idled:Connect(function()
    if State.cfg.anti_afk then pcall(function() VirtualUser:Button2Down(Vector2.zero, getCam().CFrame) end) end
end))

RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
    if State.unloaded then return end
    State.fpsFrames += 1
    State.fpsAccum += dt
    if State.fpsAccum >= 0.5 then
        State.fpsValue = math.floor(State.fpsFrames / State.fpsAccum + 0.5)
        State.fpsFrames, State.fpsAccum = 0, 0
        if State.fpsLabel then State.fpsLabel.Text = State.fpsValue .. " FPS" end
    end

    if not State.unlocked or not State.selectedGame then return end

    local cfg = State.cfg
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        if cfg.speed_enabled then hum.WalkSpeed = cfg.speed_value end
        if cfg.jump_enabled then hum.UseJumpPower = true; hum.JumpPower = cfg.jump_value end
    end

    if cfg.anti_lag_mc and (os.clock() - State.lastLagSweep) >= 4 then
        sweepEffects(true)
        State.lastLagSweep = os.clock()
    end

    stepFOV()
    stepAimbot()
    stepESP()
end)