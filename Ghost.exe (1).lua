-- Ghost.exe | UI redesign — Aimbot / Player / Misc / Settings
-- all features OFF by default + configs
-- loadstring(game:HttpGet("YOUR_RAW_URL_HERE"))()

local ok, err = pcall(function()

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")
local Camera           = workspace.CurrentCamera
local LocalPlayer      = Players.LocalPlayer

local S = {
    Aimbot = false, VisibleCheck = false, KnockedCheck = false, TeamCheck = false,
    ShowFOV = false, FOV = 180, Smoothness = 0.22, AimPart = "Head",
    ESP = false, BoxESP = false, SkeletonESP = false, HighlightESP = false,
    NameESP = false, DistESP = false, HealthESP = false, ArmorESP = false,
    Snaplines = false, MaxDistance = 2000,
    NoRecoil = false, NoSpread = false, AutoReload = false, Freecam = false,
    FreecamKey = Enum.KeyCode.N, FreecamSpeed = 2,
    Tracers = false, TracerColor = Color3.fromRGB(80, 220, 255), TracerLife = 0.45,
    MenuColor = Color3.fromRGB(255, 255, 255), MinimizeKey = Enum.KeyCode.RightShift,
    AccentLight = Color3.fromRGB(255, 255, 255),
    BoxColor = Color3.fromRGB(180, 80, 255), SkeletonColor = Color3.fromRGB(200, 160, 255),
    FOVColor = Color3.fromRGB(200, 180, 255), SnapColor = Color3.fromRGB(160, 100, 255),
    Streamproof = false,
}

local HoldingAim, Minimized, Unloaded = false, false, false
local CurrentTab, FreecamOn, WaitingKey = "Aimbot", false, nil
local Connections, CharCache, ESPData = {}, {}, {}
local ToggleRefs, SliderRefs = {}, {}
local ScreenGui, Window, TabBar, Content, TabButtons = nil, nil, nil, {}, {}
local FOVCircle, FreecamConn, OriginalCameraType
local FCPos, FCYaw, FCPitch = nil, 0, 0
local ConfigListFrame, ConfigNameBox
local CONFIG_DIR, CONFIG_PATH = "GhostExe", "GhostExe/configs"

local COL = {
    bg = Color3.fromRGB(18, 18, 20), panel = Color3.fromRGB(28, 28, 30),
    panel2 = Color3.fromRGB(24, 24, 26), tabBar = Color3.fromRGB(22, 22, 24),
    text = Color3.fromRGB(230, 230, 235), textDim = Color3.fromRGB(140, 140, 150),
    textMute = Color3.fromRGB(100, 100, 110), stroke = Color3.fromRGB(40, 40, 44),
    trackOff = Color3.fromRGB(50, 50, 55), white = Color3.fromRGB(255, 255, 255),
}

local function EnsureConfigFolder()
    if type(isfolder) ~= "function" or type(makefolder) ~= "function" then return false end
    if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    if not isfolder(CONFIG_PATH) then makefolder(CONFIG_PATH) end
    return true
end

local function SerializeSettings()
    local data = {}
    for k, v in pairs(S) do
        if typeof(v) == "Color3" then data[k] = {__type = "Color3", r = v.R, g = v.G, b = v.B}
        elseif typeof(v) == "EnumItem" then data[k] = {__type = "KeyCode", name = v.Name}
        else data[k] = v end
    end
    return data
end

local function DeserializeSettings(data)
    if type(data) ~= "table" then return end
    for k, v in pairs(data) do
        if type(v) == "table" and v.__type == "Color3" then S[k] = Color3.new(v.r, v.g, v.b)
        elseif type(v) == "table" and v.__type == "KeyCode" then
            local okk, key = pcall(function() return Enum.KeyCode[v.name] end)
            if okk and key then S[k] = key end
        elseif S[k] ~= nil then S[k] = v end
    end
end

local function ApplyConfigToUI()
    for key, ref in pairs(ToggleRefs) do if S[key] ~= nil and ref.set then ref.set(S[key]) end end
    for key, ref in pairs(SliderRefs) do if S[key] ~= nil and ref.set then ref.set(S[key]) end end
    if _G.GhostKeyBtns then
        if _G.GhostKeyBtns.Freecam then _G.GhostKeyBtns.Freecam.Text = S.FreecamKey.Name end
        if _G.GhostKeyBtns.Minimize then _G.GhostKeyBtns.Minimize.Text = S.MinimizeKey.Name end
    end
end

local function SaveConfig(name)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "enter a name" end
    name = name:gsub("[^%w%_%-%s]", ""):sub(1, 32)
    if name == "" then return false, "invalid name" end
    if not EnsureConfigFolder() then return false, "filesystem not supported" end
    if not pcall(writefile, CONFIG_PATH .. "/" .. name .. ".json", HttpService:JSONEncode(SerializeSettings())) then
        return false, "write failed"
    end
    return true, name
end

local function LoadConfig(name)
    if not EnsureConfigFolder() then return false, "filesystem not supported" end
    local path = CONFIG_PATH .. "/" .. name .. ".json"
    if type(isfile) == "function" and not isfile(path) then return false, "not found" end
    local okr, raw = pcall(readfile, path)
    if not okr or type(raw) ~= "string" then return false, "read failed" end
    local okd, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okd or type(data) ~= "table" then return false, "corrupt config" end
    DeserializeSettings(data); ApplyConfigToUI(); return true, name
end

local function DeleteConfig(name)
    if not EnsureConfigFolder() then return false end
    local path = CONFIG_PATH .. "/" .. name .. ".json"
    if type(delfile) == "function" and type(isfile) == "function" and isfile(path) then
        pcall(delfile, path); return true
    end
    pcall(writefile, path, "{}"); return true
end

local function ListConfigs()
    local list = {}
    if not EnsureConfigFolder() or type(listfiles) ~= "function" then return list end
    local okk, files = pcall(listfiles, CONFIG_PATH)
    if not okk or type(files) ~= "table" then return list end
    for _, f in ipairs(files) do
        local name = tostring(f):match("([^/\\]+)%.json$")
        if name and name ~= "" then table.insert(list, name) end
    end
    table.sort(list); return list
end

local function RefreshConfigList()
    if not ConfigListFrame then return end
    for _, child in ipairs(ConfigListFrame:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    local y = 0
    for _, name in ipairs(ListConfigs()) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -8, 0, 30); row.Position = UDim2.new(0, 4, 0, y)
        row.BackgroundColor3 = COL.panel2; row.BorderSizePixel = 0; row.Parent = ConfigListFrame
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -120, 1, 0); lbl.Position = UDim2.new(0, 10, 0, 0)
        lbl.BackgroundTransparency = 1; lbl.Text = name; lbl.TextColor3 = COL.text
        lbl.TextSize = 12; lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd; lbl.Parent = row
        local loadBtn = Instance.new("TextButton")
        loadBtn.Size = UDim2.new(0, 50, 0, 22); loadBtn.Position = UDim2.new(1, -108, 0.5, -11)
        loadBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 50); loadBtn.BorderSizePixel = 0
        loadBtn.Text = "Load"; loadBtn.TextColor3 = COL.text; loadBtn.TextSize = 11
        loadBtn.Font = Enum.Font.GothamBold; loadBtn.Parent = row
        Instance.new("UICorner", loadBtn).CornerRadius = UDim.new(0, 5)
        loadBtn.MouseButton1Click:Connect(function()
            local okL, msg = LoadConfig(name)
            if okL then print("Ghost.exe config loaded:", msg) else warn("load failed:", msg) end
        end)
        local delBtn = Instance.new("TextButton")
        delBtn.Size = UDim2.new(0, 50, 0, 22); delBtn.Position = UDim2.new(1, -54, 0.5, -11)
        delBtn.BackgroundColor3 = Color3.fromRGB(90, 40, 40); delBtn.BorderSizePixel = 0
        delBtn.Text = "Del"; delBtn.TextColor3 = COL.text; delBtn.TextSize = 11
        delBtn.Font = Enum.Font.GothamBold; delBtn.Parent = row
        Instance.new("UICorner", delBtn).CornerRadius = UDim.new(0, 5)
        delBtn.MouseButton1Click:Connect(function() DeleteConfig(name); RefreshConfigList() end)
        y = y + 34
    end
    ConfigListFrame.CanvasSize = UDim2.new(0, 0, 0, math.max(y, 40))
end

local function FindRoot(m)
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Torso")
        or m:FindFirstChild("UpperTorso") or m:FindFirstChildWhichIsA("BasePart")
end

local function CacheCharacter(player)
    local char = player.Character
    if not char or not char.Parent then CharCache[player] = nil return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then CharCache[player] = nil return nil end
    local root = FindRoot(char)
    if not root then CharCache[player] = nil return nil end
    CharCache[player] = {char = char, hum = hum, root = root, head = char:FindFirstChild("Head") or root}
    return CharCache[player]
end

local function GetChar(player, force)
    if not force then
        local c = CharCache[player]
        if c and c.char and c.char.Parent and c.hum and c.hum.Parent and c.hum.Health > 0 and c.root and c.root.Parent then
            return c.char, c.hum, c.root, c.head
        end
    end
    local c = CacheCharacter(player)
    if c then return c.char, c.hum, c.root, c.head end
    return nil
end

local function IsKnocked(hum, char)
    if not hum or hum.Health <= 0 then return true end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Dead or st == Enum.HumanoidStateType.Physics then return true end
    if char:GetAttribute("Knocked") or char:GetAttribute("Downed")
    or char:FindFirstChild("Knocked") or char:FindFirstChild("Downed") then return true end
    return false
end

local function IsVisible(from, to)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = {LocalPlayer.Character, Camera}
    return workspace:Raycast(from, to - from, p) == nil
end

local function IsEnemy(p)
    if p == LocalPlayer then return false end
    if not S.TeamCheck then return true end
    return not (LocalPlayer.Team and p.Team and LocalPlayer.Team == p.Team)
end

local function W2S(pos)
    local v, on = Camera:WorldToViewportPoint(pos)
    return Vector2.new(v.X, v.Y), on
end

local function GetArmor(char)
    local a = char:GetAttribute("Armor") or char:GetAttribute("armor")
    return type(a) == "number" and math.clamp(a, 0, 100) or 0
end

local function GetClosest()
    local best, bestD = nil, S.FOV
    local mouse = UserInputService:GetMouseLocation()
    local camPos = Camera.CFrame.Position
    for _, plr in ipairs(Players:GetPlayers()) do
        if not IsEnemy(plr) then continue end
        local char, hum, root, head = GetChar(plr, false)
        if not char then char, hum, root, head = GetChar(plr, true) end
        if not char and plr.Character then
            local c = plr.Character
            local h = c:FindFirstChildOfClass("Humanoid")
            local r = FindRoot(c)
            if h and r and h.Health > 0 then char, hum, root, head = c, h, r, c:FindFirstChild("Head") or r end
        end
        if not char then continue end
        if S.KnockedCheck and IsKnocked(hum, char) then continue end
        local part = (S.AimPart == "Head" and head) or root
        if not part then part = root end
        if not part then continue end
        if S.VisibleCheck and not IsVisible(camPos, part.Position) then continue end
        local sp, on = W2S(part.Position)
        if not on then continue end
        local d = (sp - mouse).Magnitude
        if d < bestD then bestD = d; best = part end
    end
    return best
end

local function AimAt(part)
    if not part then return end
    local sp, on = W2S(part.Position)
    if not on then return end
    local mouse = UserInputService:GetMouseLocation()
    local delta = (sp - mouse) * S.Smoothness
    if typeof(mousemoverel) == "function" then pcall(mousemoverel, delta.X, delta.Y) return end
    if typeof(mousemoveabs) == "function" then pcall(mousemoveabs, mouse.X + delta.X, mouse.Y + delta.Y) return end
    local cf = Camera.CFrame
    Camera.CFrame = cf:Lerp(CFrame.new(cf.Position, part.Position), math.clamp(S.Smoothness * 0.9, 0.05, 1))
end

local SKELETON = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}

local function ClearESP(player)
    local d = ESPData[player]
    if not d then return end
    if d.hl then pcall(function() d.hl:Destroy() end) end
    for _, k in ipairs({"box","name","dist","hpBg","hpFill","arBg","arFill","snap"}) do
        if d[k] then pcall(function() d[k]:Remove() end) end
    end
    if d.skel then for _,l in pairs(d.skel) do pcall(function() l:Remove() end) end end
    ESPData[player] = nil
end

local function EnsureESP(player)
    if ESPData[player] or not Drawing then return end
    local d = {}
    d.box = Drawing.new("Square"); d.box.Thickness=1; d.box.Filled=false; d.box.Color=S.BoxColor; d.box.Visible=false
    d.name = Drawing.new("Text"); d.name.Size=13; d.name.Center=true; d.name.Outline=true; d.name.Color=Color3.fromRGB(240,230,255); d.name.Visible=false
    d.dist = Drawing.new("Text"); d.dist.Size=12; d.dist.Center=true; d.dist.Outline=true; d.dist.Color=Color3.fromRGB(180,180,200); d.dist.Visible=false
    d.hpBg = Drawing.new("Square"); d.hpBg.Filled=true; d.hpBg.Color=Color3.fromRGB(25,25,25); d.hpBg.Visible=false
    d.hpFill = Drawing.new("Square"); d.hpFill.Filled=true; d.hpFill.Visible=false
    d.arBg = Drawing.new("Square"); d.arBg.Filled=true; d.arBg.Color=Color3.fromRGB(25,25,25); d.arBg.Visible=false
    d.arFill = Drawing.new("Square"); d.arFill.Filled=true; d.arFill.Color=Color3.fromRGB(70,150,255); d.arFill.Visible=false
    d.snap = Drawing.new("Line"); d.snap.Thickness=1; d.snap.Color=S.SnapColor; d.snap.Visible=false
    d.skel = {}
    for i = 1, 14 do
        local l = Drawing.new("Line"); l.Thickness=1.4; l.Color=S.SkeletonColor; l.Visible=false
        d.skel[i] = l
    end
    if S.Streamproof then
        local function flag(obj)
            if not obj then return end
            pcall(function() obj.StreamProof = true end)
            pcall(function() obj.Streamproof = true end)
        end
        for _, k in ipairs({"box","name","dist","hpBg","hpFill","arBg","arFill","snap"}) do
            flag(d[k])
        end
        for _, l in pairs(d.skel) do flag(l) end
    end
    ESPData[player] = d
end

local function HideESP(d)
    d.box.Visible=false; d.name.Visible=false; d.dist.Visible=false
    d.hpBg.Visible=false; d.hpFill.Visible=false; d.arBg.Visible=false; d.arFill.Visible=false
    d.snap.Visible=false
    if d.skel then for _,l in pairs(d.skel) do l.Visible=false end end
    if d.hl then d.hl.Enabled = false end
end

local function UpdateESP()
    local screenBottom = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        EnsureESP(player)
        local d = ESPData[player]
        if not d then continue end
        if not S.ESP or not IsEnemy(player) then
            HideESP(d)
            if d.hl then pcall(function() d.hl:Destroy() end) d.hl=nil end
            continue
        end
        local char, hum, root, head = GetChar(player)
        if not char or not root or not hum then HideESP(d) continue end
        if S.KnockedCheck and IsKnocked(hum, char) then HideESP(d) continue end
        local dist = (root.Position - Camera.CFrame.Position).Magnitude
        if dist > S.MaxDistance then HideESP(d) continue end
        local topW = (head and head.Position or root.Position) + Vector3.new(0, 1.2, 0)
        local botW = root.Position - Vector3.new(0, 3.0, 0)
        local top, on1 = W2S(topW)
        local bot, on2 = W2S(botW)
        if not on1 and not on2 then HideESP(d) continue end
        local h = math.abs(top.Y - bot.Y)
        local w = h * 0.55
        local x, y = top.X - w/2, top.Y
        if S.HighlightESP then
            if not d.hl or d.hl.Parent ~= char then
                if d.hl then pcall(function() d.hl:Destroy() end) end
                local hl = Instance.new("Highlight")
                hl.Adornee = char; hl.FillColor = S.BoxColor
                hl.OutlineColor = Color3.fromRGB(220, 180, 255)
                hl.FillTransparency = 0.7; hl.OutlineTransparency = 0.15
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = char
                d.hl = hl
            else d.hl.Enabled = true end
        elseif d.hl then d.hl.Enabled = false end
        if S.BoxESP then d.box.Size = Vector2.new(w, h); d.box.Position = Vector2.new(x, y); d.box.Visible = true
        else d.box.Visible = false end
        if S.NameESP then d.name.Text = player.Name; d.name.Position = Vector2.new(top.X, y - 16); d.name.Visible = true
        else d.name.Visible = false end
        if S.DistESP then d.dist.Text = math.floor(dist) .. "m"; d.dist.Position = Vector2.new(top.X, bot.Y + 3); d.dist.Visible = true
        else d.dist.Visible = false end
        local hpPct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        if S.HealthESP then
            d.hpBg.Size = Vector2.new(3, h); d.hpBg.Position = Vector2.new(x - 6, y); d.hpBg.Visible = true
            local fh = h * hpPct
            d.hpFill.Size = Vector2.new(3, fh); d.hpFill.Position = Vector2.new(x - 6, y + h - fh)
            d.hpFill.Color = Color3.fromRGB(220,50,50):Lerp(Color3.fromRGB(50,220,90), hpPct); d.hpFill.Visible = true
        else d.hpBg.Visible=false; d.hpFill.Visible=false end
        local armor = GetArmor(char)
        if S.ArmorESP and armor > 0 then
            d.arBg.Size = Vector2.new(3, h); d.arBg.Position = Vector2.new(x + w + 3, y); d.arBg.Visible = true
            local fh = h * (armor / 100)
            d.arFill.Size = Vector2.new(3, fh); d.arFill.Position = Vector2.new(x + w + 3, y + h - fh); d.arFill.Visible = true
        else d.arBg.Visible=false; d.arFill.Visible=false end
        if S.Snaplines then d.snap.From = screenBottom; d.snap.To = Vector2.new(top.X, bot.Y); d.snap.Visible = true
        else d.snap.Visible = false end
        if S.SkeletonESP and d.skel then
            local idx = 1
            for _, pair in ipairs(SKELETON) do
                if idx > #d.skel then break end
                local a = char:FindFirstChild(pair[1], true)
                local b = char:FindFirstChild(pair[2], true)
                local line = d.skel[idx]
                if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
                    local p1, o1 = W2S(a.Position); local p2, o2 = W2S(b.Position)
                    if o1 and o2 then line.From=p1; line.To=p2; line.Visible=true else line.Visible=false end
                else line.Visible = false end
                idx = idx + 1
            end
            for i = idx, #d.skel do d.skel[i].Visible = false end
        elseif d.skel then for _, l in pairs(d.skel) do l.Visible = false end end
    end
end

local ActiveTracers = {}

local function SpawnTracer()
    if not S.Tracers then return end
    local char = LocalPlayer.Character
    if not char then return end
    local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    if not head then return end

    local origin = head.Position
    local dir = Camera.CFrame.LookVector
    local dist = 280
    local target = origin + dir * dist

    -- ray for impact point
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = {char, Camera}
    local hit = workspace:Raycast(origin, dir * dist, rp)
    if hit then target = hit.Position end

    local att0 = Instance.new("Attachment")
    att0.WorldPosition = origin
    att0.Parent = workspace.Terrain

    local att1 = Instance.new("Attachment")
    att1.WorldPosition = target
    att1.Parent = workspace.Terrain

    local beam = Instance.new("Beam")
    beam.Attachment0 = att0
    beam.Attachment1 = att1
    beam.Color = ColorSequence.new(S.TracerColor)
    beam.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.15),
        NumberSequenceKeypoint.new(1, 0.55),
    })
    beam.Width0 = 0.18
    beam.Width1 = 0.06
    beam.FaceCamera = true
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.Parent = workspace.Terrain

    table.insert(ActiveTracers, {beam = beam, a0 = att0, a1 = att1, t = tick()})

    task.spawn(function()
        local life = S.TracerLife or 0.45
        local start = tick()
        while tick() - start < life do
            local a = (tick() - start) / life
            if beam and beam.Parent then
                beam.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.15 + a * 0.85),
                    NumberSequenceKeypoint.new(1, 0.55 + a * 0.45),
                })
            end
            task.wait(0.03)
        end
        pcall(function() beam:Destroy() end)
        pcall(function() att0:Destroy() end)
        pcall(function() att1:Destroy() end)
    end)
end

local function ApplyNoRecoil()
    if not S.NoRecoil then return end
    pcall(function()
        for _, v in ipairs(Camera:GetChildren()) do
            if v:IsA("NumberValue") or v:IsA("Vector3Value") then
                local n = string.lower(v.Name)
                if string.find(n, "recoil") or string.find(n, "shake") then
                    if v:IsA("NumberValue") then v.Value = 0 end
                    if v:IsA("Vector3Value") then v.Value = Vector3.zero end
                end
            end
        end
    end)
end

local function ApplyNoSpread()
    if not S.NoSpread then return end
    local char = LocalPlayer.Character
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end
    for _, v in ipairs(tool:GetDescendants()) do
        if v:IsA("NumberValue") then
            local n = string.lower(v.Name)
            if string.find(n, "spread") or string.find(n, "bloom") or string.find(n, "accuracy") then
                pcall(function() v.Value = 0 end)
            end
        end
    end
    pcall(function()
        if tool:GetAttribute("Spread") then tool:SetAttribute("Spread", 0) end
        if tool:GetAttribute("spread") then tool:SetAttribute("spread", 0) end
    end)
end

local function TryAutoReload()
    if not S.AutoReload then return end
    local char = LocalPlayer.Character
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end
    local ammo = tool:GetAttribute("Ammo") or tool:GetAttribute("ammo")
        or (tool:FindFirstChild("Ammo") and tool.Ammo.Value)
        or (tool:FindFirstChild("Bullets") and tool.Bullets.Value)
    if ammo ~= nil and tonumber(ammo) == 0 then
        pcall(function() if keypress then keypress(0x52) task.wait(0.05) keyrelease(0x52) end end)
        pcall(function()
            if tool:FindFirstChild("Reload") and tool.Reload:IsA("RemoteEvent") then tool.Reload:FireServer() end
        end)
    end
end

local function StopFreecam()
    FreecamOn = false
    if FreecamConn then FreecamConn:Disconnect() FreecamConn = nil end
    Camera.CameraType = OriginalCameraType or Enum.CameraType.Custom
end

local function StartFreecam()
    if FreecamOn then StopFreecam() return end
    FreecamOn = true
    OriginalCameraType = Camera.CameraType
    Camera.CameraType = Enum.CameraType.Scriptable
    FCPos = Camera.CFrame.Position
    local look = Camera.CFrame.LookVector
    FCYaw = math.atan2(-look.X, -look.Z)
    FCPitch = math.asin(look.Y)
    FreecamConn = RunService.RenderStepped:Connect(function(dt)
        if not FreecamOn or Unloaded then return end
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + Vector3.new(0,0,-1) end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move + Vector3.new(0,0,1) end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move + Vector3.new(-1,0,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + Vector3.new(1,0,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move = move + Vector3.new(0,-1,0) end
        local speed = S.FreecamSpeed * 40 * dt
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then speed = speed * 2.5 end
        local cf = CFrame.Angles(0, FCYaw, 0) * CFrame.Angles(FCPitch, 0, 0)
        FCPos = FCPos + cf:VectorToWorldSpace(move * speed)
        Camera.CFrame = CFrame.new(FCPos) * CFrame.Angles(0, FCYaw, 0) * CFrame.Angles(FCPitch, 0, 0)
    end)
end

table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
    if not FreecamOn then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        FCYaw = FCYaw - input.Delta.X * 0.004
        FCPitch = math.clamp(FCPitch - input.Delta.Y * 0.004, -1.4, 1.4)
    end
end))

-- Streamproof helpers (hide GUI + drawings from OBS/Medal/Discord/Twitch where supported)
local function ProtectGui(gui)
    if not gui then return end
    pcall(function()
        if syn and syn.protect_gui then syn.protect_gui(gui) end
    end)
    pcall(function()
        if protect_gui then protect_gui(gui) end
    end)
    pcall(function()
        if protectgui then protectgui(gui) end
    end)
    pcall(function()
        if gethui then gui.Parent = gethui() end
    end)
end

local function ApplyDrawingStreamproof(obj)
    if not obj then return end
    -- executor-specific flags (try all known names)
    pcall(function() obj.StreamProof = S.Streamproof end)
    pcall(function() obj.Streamproof = S.Streamproof end)
    pcall(function() obj.ZIndex = S.Streamproof and -1 or 0 end)
end

local function SetStreamproof(state)
    S.Streamproof = state and true or false
    -- protect / unprotect menu
    if ScreenGui then
        if S.Streamproof then
            ProtectGui(ScreenGui)
        else
            pcall(function()
                ScreenGui.Parent = CoreGui
            end)
            if not ScreenGui.Parent then
                pcall(function() ScreenGui.Parent = LocalPlayer.PlayerGui end)
            end
        end
    end
    -- flag existing drawings
    if FOVCircle then ApplyDrawingStreamproof(FOVCircle) end
    for _, d in pairs(ESPData) do
        for _, k in ipairs({"box","name","dist","hpBg","hpFill","arBg","arFill","snap"}) do
            if d[k] then ApplyDrawingStreamproof(d[k]) end
        end
        if d.skel then
            for _, l in pairs(d.skel) do ApplyDrawingStreamproof(l) end
        end
    end
    -- global drawing flag some executors expose
    pcall(function()
        if getgenv then
            getgenv().DrawingStreamProof = S.Streamproof
            getgenv().StreamProof = S.Streamproof
        end
    end)
    pcall(function()
        if Drawing and Drawing.set_streamproof then Drawing.set_streamproof(S.Streamproof) end
    end)
    pcall(function()
        if Drawing then Drawing.StreamProof = S.Streamproof end
    end)
end

if Drawing then
    FOVCircle = Drawing.new("Circle")
    FOVCircle.Thickness = 1; FOVCircle.NumSides = 48; FOVCircle.Filled = false
    FOVCircle.Color = S.FOVColor; FOVCircle.Visible = false
    ApplyDrawingStreamproof(FOVCircle)
end

local function Cleanup()
    if Unloaded then return end
    Unloaded = true
    StopFreecam()
    for _, c in pairs(Connections) do pcall(function() c:Disconnect() end) end
    Connections = {}
    for p in pairs(ESPData) do ClearESP(p) end
    ESPData = {}; CharCache = {}
    if FOVCircle then pcall(function() FOVCircle:Remove() end) FOVCircle = nil end
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) ScreenGui = nil end
    pcall(function()
        for _, g in ipairs(CoreGui:GetChildren()) do
            if g.Name == "GhostExe" then g:Destroy() end
        end
    end)
end

-- GUI
ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "GhostExe"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() ScreenGui.Parent = CoreGui end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

Window = Instance.new("Frame")
Window.Size = UDim2.new(0, 720, 0, 440)
Window.Position = UDim2.new(0.5, -360, 0.5, -220)
Window.BackgroundColor3 = COL.bg
Window.BorderSizePixel = 0
Window.Active = true
Window.Parent = ScreenGui
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 14)
local WinStroke = Instance.new("UIStroke")
WinStroke.Color = COL.stroke; WinStroke.Thickness = 1; WinStroke.Parent = Window

TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -24, 0, 44)
TabBar.Position = UDim2.new(0, 12, 0, 10)
TabBar.BackgroundColor3 = COL.tabBar
TabBar.BorderSizePixel = 0
TabBar.Parent = Window
Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, 10)

local dragging, dragStart, startPos
TabBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true; dragStart = input.Position; startPos = Window.Position
    end
end)
TabBar.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)
table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local d = input.Position - dragStart
        Window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end))

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -36, 0.5, -14)
CloseBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "x"; CloseBtn.TextColor3 = Color3.fromRGB(200, 90, 90)
CloseBtn.TextSize = 16; CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.Parent = TabBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 7)
CloseBtn.MouseButton1Click:Connect(Cleanup)

local TabDefs = {
    {id = "Aimbot", label = "Aimbot", icon = "O"},
    {id = "Player", label = "Player", icon = "P"},
    {id = "Misc", label = "Misc", icon = "="},
    {id = "Settings", label = "Settings", icon = "*"},
}

local tabX = 12
for i, def in ipairs(TabDefs) do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 110, 1, -8)
    btn.Position = UDim2.new(0, tabX, 0, 4)
    btn.BackgroundTransparency = 1; btn.Text = ""; btn.Parent = TabBar
    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 20, 1, 0); icon.Position = UDim2.new(0, 8, 0, 0)
    icon.BackgroundTransparency = 1; icon.Text = def.icon
    icon.TextColor3 = COL.textDim; icon.TextSize = 14; icon.Font = Enum.Font.GothamBold; icon.Parent = btn
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -30, 1, 0); lbl.Position = UDim2.new(0, 28, 0, 0)
    lbl.BackgroundTransparency = 1; lbl.Text = def.label
    lbl.TextColor3 = COL.textDim; lbl.TextSize = 13; lbl.Font = Enum.Font.GothamMedium
    lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = btn
    local under = Instance.new("Frame")
    under.Size = UDim2.new(0, 50, 0, 2); under.Position = UDim2.new(0, 28, 1, -4)
    under.BackgroundColor3 = COL.white; under.BorderSizePixel = 0; under.Visible = false; under.Parent = btn
    TabButtons[def.id] = {btn = btn, icon = icon, lbl = lbl, under = under}
    if i < #TabDefs then
        local sep = Instance.new("Frame")
        sep.Size = UDim2.new(0, 1, 0, 18); sep.Position = UDim2.new(0, tabX + 112, 0.5, -9)
        sep.BackgroundColor3 = Color3.fromRGB(50, 50, 55); sep.BorderSizePixel = 0; sep.Parent = TabBar
    end
    tabX = tabX + 120
end

local ContentHost = Instance.new("Frame")
ContentHost.Size = UDim2.new(1, -24, 1, -70)
ContentHost.Position = UDim2.new(0, 12, 0, 62)
ContentHost.BackgroundTransparency = 1
ContentHost.Parent = Window

for _, def in ipairs(TabDefs) do
    local page = Instance.new("Frame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = ContentHost
    Content[def.id] = page
end

local function SwitchTab(tab)
    CurrentTab = tab
    for id, refs in pairs(TabButtons) do
        local active = (id == tab)
        refs.lbl.TextColor3 = active and COL.white or COL.textDim
        refs.icon.TextColor3 = active and COL.white or COL.textDim
        refs.under.Visible = active
        Content[id].Visible = active
    end
    if tab == "Misc" then task.defer(RefreshConfigList) end
end

for id, refs in pairs(TabButtons) do
    refs.btn.MouseButton1Click:Connect(function() SwitchTab(id) end)
end

local function MakePanel(parent, xS, xO, yS, yO, wS, wO, hS, hO)
    local p = Instance.new("Frame")
    p.Size = UDim2.new(wS, wO, hS, hO)
    p.Position = UDim2.new(xS, xO, yS, yO)
    p.BackgroundColor3 = COL.panel
    p.BorderSizePixel = 0
    p.Parent = parent
    Instance.new("UICorner", p).CornerRadius = UDim.new(0, 10)
    return p
end

local function PanelTitle(panel, text)
    local t = Instance.new("TextLabel")
    t.Size = UDim2.new(1, -20, 0, 22); t.Position = UDim2.new(0, 12, 0, 10)
    t.BackgroundTransparency = 1; t.Text = text; t.TextColor3 = COL.textMute
    t.TextSize = 11; t.Font = Enum.Font.GothamBold; t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = panel
end

local function AddToggle(parent, text, y, default, cb, settingsKey)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -24, 0, 28); row.Position = UDim2.new(0, 12, 0, y)
    row.BackgroundTransparency = 1; row.Parent = parent
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -50, 1, 0); label.BackgroundTransparency = 1
    label.Text = text; label.TextColor3 = COL.text; label.TextSize = 13
    label.Font = Enum.Font.Gotham; label.TextXAlignment = Enum.TextXAlignment.Left; label.Parent = row
    local track = Instance.new("Frame")
    track.Size = UDim2.new(0, 40, 0, 20); track.Position = UDim2.new(1, -40, 0.5, -10)
    track.BackgroundColor3 = default and COL.white or COL.trackOff
    track.BorderSizePixel = 0; track.Parent = row
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = default and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = default and Color3.fromRGB(30, 30, 32) or Color3.fromRGB(200, 200, 205)
    knob.BorderSizePixel = 0; knob.Parent = track
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local state = default
    local function setVisual(v)
        state = v and true or false
        track.BackgroundColor3 = state and COL.white or COL.trackOff
        knob.BackgroundColor3 = state and Color3.fromRGB(30, 30, 32) or Color3.fromRGB(200, 200, 205)
        knob.Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    end
    if settingsKey then ToggleRefs[settingsKey] = {set = setVisual} end
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1; btn.Text = ""; btn.Parent = track
    btn.MouseButton1Click:Connect(function() state = not state; setVisual(state); cb(state) end)
    return y + 32
end

local function AddSlider(parent, text, y, min, max, default, cb, settingsKey)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -24, 0, 18); label.Position = UDim2.new(0, 12, 0, y)
    label.BackgroundTransparency = 1
    label.Text = text .. ": " .. (max <= 1 and string.format("%.2f", default) or tostring(math.floor(default)))
    label.TextColor3 = COL.textDim; label.TextSize = 12; label.Font = Enum.Font.Gotham
    label.TextXAlignment = Enum.TextXAlignment.Left; label.Parent = parent
    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, -24, 0, 6); bg.Position = UDim2.new(0, 12, 0, y + 22)
    bg.BackgroundColor3 = Color3.fromRGB(40, 40, 44); bg.BorderSizePixel = 0; bg.Parent = parent
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 3)
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
    fill.BackgroundColor3 = COL.white; fill.BorderSizePixel = 0; fill.Parent = bg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)
    local function setVisual(val)
        val = math.clamp(val, min, max)
        fill.Size = UDim2.new((val - min) / (max - min), 0, 1, 0)
        label.Text = text .. ": " .. (max <= 1 and string.format("%.2f", val) or tostring(math.floor(val)))
    end
    if settingsKey then SliderRefs[settingsKey] = {set = setVisual} end
    local sliding = false
    bg.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then sliding = true end
    end)
    table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then sliding = false end
    end))
    table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
        if sliding and input.UserInputType == Enum.UserInputType.MouseMovement then
            local rel = math.clamp((input.Position.X - bg.AbsolutePosition.X) / bg.AbsoluteSize.X, 0, 1)
            local val = min + (max - min) * rel
            setVisual(val); cb(val)
        end
    end))
    return y + 40
end

local function AddKeybind(parent, text, y, currentKey, id)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -24, 0, 28); row.Position = UDim2.new(0, 12, 0, y)
    row.BackgroundTransparency = 1; row.Parent = parent
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -100, 1, 0); label.BackgroundTransparency = 1
    label.Text = text; label.TextColor3 = COL.text; label.TextSize = 13
    label.Font = Enum.Font.Gotham; label.TextXAlignment = Enum.TextXAlignment.Left; label.Parent = row
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 88, 0, 24); btn.Position = UDim2.new(1, -88, 0.5, -12)
    btn.BackgroundColor3 = Color3.fromRGB(40, 40, 44); btn.BorderSizePixel = 0
    btn.Text = currentKey.Name; btn.TextColor3 = COL.text; btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold; btn.Parent = row
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(function()
        WaitingKey = id; btn.Text = "..."; btn.TextColor3 = COL.white
    end)
    if not rawget(_G, "GhostKeyBtns") then rawset(_G, "GhostKeyBtns", {}) end
    _G.GhostKeyBtns[id] = btn
    return y + 32
end

do
    local left = MakePanel(Content.Aimbot, 0, 0, 0, 0, 0.5, -6, 1, 0)
    local right = MakePanel(Content.Aimbot, 0.5, 6, 0, 0, 0.5, -6, 1, 0)
    PanelTitle(left, "AIMBOT"); PanelTitle(right, "TUNING")
    local y = 36
    y = AddToggle(left, "Enable Aimbot", y, S.Aimbot, function(v) S.Aimbot = v end, "Aimbot")
    y = AddToggle(left, "Visible Check", y, S.VisibleCheck, function(v) S.VisibleCheck = v end, "VisibleCheck")
    y = AddToggle(left, "Skip Knocked", y, S.KnockedCheck, function(v) S.KnockedCheck = v end, "KnockedCheck")
    y = AddToggle(left, "FOV Circle", y, S.ShowFOV, function(v) S.ShowFOV = v end, "ShowFOV")
    local yr = 36
    yr = AddSlider(right, "Smoothness", yr, 0.05, 1, S.Smoothness, function(v) S.Smoothness = v end, "Smoothness")
    yr = AddSlider(right, "FOV Size", yr, 40, 400, S.FOV, function(v) S.FOV = v end, "FOV")
    local hint = Instance.new("TextLabel")
    hint.Size = UDim2.new(1, -24, 0, 20); hint.Position = UDim2.new(0, 12, 0, yr + 8)
    hint.BackgroundTransparency = 1; hint.Text = "Hold RMB to aim"
    hint.TextColor3 = COL.textMute; hint.TextSize = 11; hint.Font = Enum.Font.Gotham
    hint.TextXAlignment = Enum.TextXAlignment.Left; hint.Parent = right
end

do
    local p1 = MakePanel(Content.Player, 0, 0, 0, 0, 0.42, -4, 1, 0)
    local p2 = MakePanel(Content.Player, 0.42, 4, 0, 0, 0.28, -4, 1, 0)
    local p3 = MakePanel(Content.Player, 0.70, 4, 0, 0, 0.30, -4, 1, 0)
    PanelTitle(p1, "ESP OPTIONS"); PanelTitle(p2, "INFO / EXTRA"); PanelTitle(p3, "ESP PREVIEW")

    local y = 36
    y = AddToggle(p1, "Master ESP", y, S.ESP, function(v) S.ESP = v end, "ESP")
    y = AddToggle(p1, "Box ESP", y, S.BoxESP, function(v) S.BoxESP = v end, "BoxESP")
    y = AddToggle(p1, "Highlight ESP", y, S.HighlightESP, function(v) S.HighlightESP = v end, "HighlightESP")
    y = AddToggle(p1, "Skeleton ESP", y, S.SkeletonESP, function(v) S.SkeletonESP = v end, "SkeletonESP")
    y = AddToggle(p1, "Snaplines", y, S.Snaplines, function(v) S.Snaplines = v end, "Snaplines")
    y = AddSlider(p1, "Max Distance", y, 200, 3000, S.MaxDistance, function(v) S.MaxDistance = v end, "MaxDistance")

    y = 36
    y = AddToggle(p2, "Name ESP", y, S.NameESP, function(v) S.NameESP = v end, "NameESP")
    y = AddToggle(p2, "Distance ESP", y, S.DistESP, function(v) S.DistESP = v end, "DistESP")
    y = AddToggle(p2, "Health ESP", y, S.HealthESP, function(v) S.HealthESP = v end, "HealthESP")
    y = AddToggle(p2, "Armor ESP", y, S.ArmorESP, function(v) S.ArmorESP = v end, "ArmorESP")

    -- live ESP preview (matches your mockup)
    local previewRoot = Instance.new("Frame")
    previewRoot.Size = UDim2.new(1, -16, 1, -40)
    previewRoot.Position = UDim2.new(0, 8, 0, 32)
    previewRoot.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
    previewRoot.BorderSizePixel = 0
    previewRoot.Parent = p3
    Instance.new("UICorner", previewRoot).CornerRadius = UDim.new(0, 8)

    local prevTitle = Instance.new("TextLabel")
    prevTitle.Size = UDim2.new(1, 0, 0, 16)
    prevTitle.Position = UDim2.new(0, 0, 0, 4)
    prevTitle.BackgroundTransparency = 1
    prevTitle.Text = "esp preview"
    prevTitle.TextColor3 = COL.textMute
    prevTitle.TextSize = 10
    prevTitle.Font = Enum.Font.Gotham
    prevTitle.Parent = previewRoot

    -- name label
    local prevName = Instance.new("TextLabel")
    prevName.Size = UDim2.new(1, 0, 0, 16)
    prevName.Position = UDim2.new(0, 0, 0, 22)
    prevName.BackgroundTransparency = 1
    prevName.Text = "npc"
    prevName.TextColor3 = Color3.fromRGB(100, 160, 255)
    prevName.TextSize = 12
    prevName.Font = Enum.Font.GothamBold
    prevName.Visible = false
    prevName.Parent = previewRoot

    -- box outline
    local prevBox = Instance.new("Frame")
    prevBox.Size = UDim2.new(0, 70, 0, 140)
    prevBox.Position = UDim2.new(0.5, -35, 0.5, -55)
    prevBox.BackgroundTransparency = 1
    prevBox.BorderSizePixel = 0
    prevBox.Visible = false
    prevBox.Parent = previewRoot
    local boxStroke = Instance.new("UIStroke")
    boxStroke.Color = Color3.fromRGB(80, 140, 255)
    boxStroke.Thickness = 1.5
    boxStroke.Parent = prevBox

    -- skeleton lines (GUI frames as lines)
    local skelLines = {}
    local function MakeSkelLine(x1, y1, x2, y2)
        local len = math.sqrt((x2-x1)^2 + (y2-y1)^2)
        local ang = math.deg(math.atan2(y2-y1, x2-x1))
        local f = Instance.new("Frame")
        f.Size = UDim2.new(0, len, 0, 1.5)
        f.Position = UDim2.new(0.5, (x1+x2)/2 - len/2, 0.5, (y1+y2)/2)
        f.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
        f.BorderSizePixel = 0
        f.Rotation = ang
        f.Visible = false
        f.Parent = previewRoot
        table.insert(skelLines, f)
        return f
    end
    -- body: head-torso-legs-arms (relative to center)
    MakeSkelLine(0, -50, 0, -30)   -- neck
    MakeSkelLine(0, -30, 0, 10)    -- torso
    MakeSkelLine(0, -20, -25, 0)   -- left arm
    MakeSkelLine(0, -20, 25, 0)    -- right arm
    MakeSkelLine(0, 10, -15, 45)   -- left leg
    MakeSkelLine(0, 10, 15, 45)    -- right leg
    -- feet / hands ticks
    MakeSkelLine(-25, 0, -30, 8)
    MakeSkelLine(25, 0, 30, 8)
    MakeSkelLine(-15, 45, -20, 50)
    MakeSkelLine(15, 45, 20, 50)
    MakeSkelLine(-8, -55, 8, -55)  -- head top
    MakeSkelLine(-8, -55, -8, -42)
    MakeSkelLine(8, -55, 8, -42)

    local prevDist = Instance.new("TextLabel")
    prevDist.Size = UDim2.new(1, 0, 0, 16)
    prevDist.Position = UDim2.new(0, 0, 1, -22)
    prevDist.BackgroundTransparency = 1
    prevDist.Text = "18m"
    prevDist.TextColor3 = Color3.fromRGB(100, 160, 255)
    prevDist.TextSize = 12
    prevDist.Font = Enum.Font.Gotham
    prevDist.Visible = false
    prevDist.Parent = previewRoot

    -- health bar preview
    local prevHpBg = Instance.new("Frame")
    prevHpBg.Size = UDim2.new(0, 4, 0, 140)
    prevHpBg.Position = UDim2.new(0.5, -45, 0.5, -55)
    prevHpBg.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    prevHpBg.BorderSizePixel = 0
    prevHpBg.Visible = false
    prevHpBg.Parent = previewRoot
    local prevHp = Instance.new("Frame")
    prevHp.Size = UDim2.new(1, 0, 0.7, 0)
    prevHp.Position = UDim2.new(0, 0, 0.3, 0)
    prevHp.BackgroundColor3 = Color3.fromRGB(50, 220, 90)
    prevHp.BorderSizePixel = 0
    prevHp.Parent = prevHpBg

    local function RefreshPreview()
        local on = S.ESP
        prevName.Visible = on and S.NameESP
        prevDist.Visible = on and S.DistESP
        prevBox.Visible = on and S.BoxESP
        prevHpBg.Visible = on and S.HealthESP
        for _, l in ipairs(skelLines) do
            l.Visible = on and S.SkeletonESP
        end
        if S.HighlightESP and on then
            boxStroke.Color = Color3.fromRGB(180, 100, 255)
            boxStroke.Thickness = 2
        else
            boxStroke.Color = Color3.fromRGB(80, 140, 255)
            boxStroke.Thickness = 1.5
        end
    end

    -- hook toggles to refresh preview
    local oldToggleRefs = {}
    for _, key in ipairs({"ESP","BoxESP","SkeletonESP","HighlightESP","NameESP","DistESP","HealthESP"}) do
        task.defer(function()
            local ref = ToggleRefs[key]
            if ref and ref.set then
                local orig = ref.set
                ref.set = function(v)
                    orig(v)
                    RefreshPreview()
                end
            end
        end)
    end
    -- also refresh when user clicks any ESP toggle (wrap existing via heartbeat light poll)
    task.spawn(function()
        local last = ""
        while not Unloaded do
            local sig = tostring(S.ESP)..tostring(S.BoxESP)..tostring(S.SkeletonESP)..tostring(S.HighlightESP)
                ..tostring(S.NameESP)..tostring(S.DistESP)..tostring(S.HealthESP)
            if sig ~= last then last = sig; RefreshPreview() end
            task.wait(0.15)
        end
    end)
    RefreshPreview()
end

do
    local left = MakePanel(Content.Misc, 0, 0, 0, 0, 0.5, -6, 1, 0)
    local right = MakePanel(Content.Misc, 0.5, 6, 0, 0, 0.5, -6, 1, 0)
    PanelTitle(left, "COMBAT / MOVEMENT"); PanelTitle(right, "CONFIGS")
    local y = 36
    y = AddToggle(left, "No Recoil", y, S.NoRecoil, function(v) S.NoRecoil = v end, "NoRecoil")
    y = AddToggle(left, "No Spread", y, S.NoSpread, function(v) S.NoSpread = v end, "NoSpread")
    y = AddToggle(left, "Auto Reload", y, S.AutoReload, function(v) S.AutoReload = v end, "AutoReload")
    y = AddToggle(left, "Bullet Tracers", y, S.Tracers, function(v) S.Tracers = v end, "Tracers")
    -- tracer color presets
    do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -24, 0, 28); row.Position = UDim2.new(0, 12, 0, y)
        row.BackgroundTransparency = 1; row.Parent = left
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0, 90, 1, 0); label.BackgroundTransparency = 1
        label.Text = "Tracer Color"; label.TextColor3 = COL.text; label.TextSize = 13
        label.Font = Enum.Font.Gotham; label.TextXAlignment = Enum.TextXAlignment.Left; label.Parent = row
        local cols = {
            Color3.fromRGB(80, 220, 255),
            Color3.fromRGB(180, 80, 255),
            Color3.fromRGB(255, 80, 100),
            Color3.fromRGB(80, 255, 120),
            Color3.fromRGB(255, 220, 80),
            Color3.fromRGB(255, 255, 255),
        }
        for i, col in ipairs(cols) do
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(0, 16, 0, 16); b.Position = UDim2.new(0, 100 + (i-1)*22, 0.5, -8)
            b.BackgroundColor3 = col; b.BorderSizePixel = 0; b.Text = ""; b.Parent = row
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
            b.MouseButton1Click:Connect(function() S.TracerColor = col end)
        end
        y = y + 32
    end
    y = AddToggle(left, "Freecam", y, false, function(v) if v then StartFreecam() else StopFreecam() end end, "Freecam")
    y = AddKeybind(left, "Freecam Key", y, S.FreecamKey, "Freecam")
    y = AddSlider(left, "Freecam Speed", y, 0.5, 6, S.FreecamSpeed, function(v) S.FreecamSpeed = v end, "FreecamSpeed")
    y = 36
    ConfigNameBox = Instance.new("TextBox")
    ConfigNameBox.Size = UDim2.new(1, -90, 0, 28); ConfigNameBox.Position = UDim2.new(0, 12, 0, y)
    ConfigNameBox.BackgroundColor3 = COL.panel2; ConfigNameBox.BorderSizePixel = 0
    ConfigNameBox.PlaceholderText = "config name..."; ConfigNameBox.Text = ""
    ConfigNameBox.TextColor3 = COL.text; ConfigNameBox.PlaceholderColor3 = COL.textMute
    ConfigNameBox.TextSize = 12; ConfigNameBox.Font = Enum.Font.Gotham
    ConfigNameBox.ClearTextOnFocus = false; ConfigNameBox.Parent = right
    Instance.new("UICorner", ConfigNameBox).CornerRadius = UDim.new(0, 6)
    local saveBtn = Instance.new("TextButton")
    saveBtn.Size = UDim2.new(0, 64, 0, 28); saveBtn.Position = UDim2.new(1, -76, 0, y)
    saveBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 50); saveBtn.BorderSizePixel = 0
    saveBtn.Text = "Save"; saveBtn.TextColor3 = COL.text; saveBtn.TextSize = 12
    saveBtn.Font = Enum.Font.GothamBold; saveBtn.Parent = right
    Instance.new("UICorner", saveBtn).CornerRadius = UDim.new(0, 6)
    saveBtn.MouseButton1Click:Connect(function()
        local okS, msg = SaveConfig(ConfigNameBox.Text)
        if okS then print("Ghost.exe config saved:", msg); ConfigNameBox.Text = ""; RefreshConfigList()
        else warn("save failed:", msg) end
    end)
    y = y + 40
    ConfigListFrame = Instance.new("ScrollingFrame")
    ConfigListFrame.Size = UDim2.new(1, -24, 1, -(y + 16)); ConfigListFrame.Position = UDim2.new(0, 12, 0, y)
    ConfigListFrame.BackgroundColor3 = COL.panel2; ConfigListFrame.BorderSizePixel = 0
    ConfigListFrame.ScrollBarThickness = 3; ConfigListFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 90)
    ConfigListFrame.CanvasSize = UDim2.new(0, 0, 0, 40); ConfigListFrame.Parent = right
    Instance.new("UICorner", ConfigListFrame).CornerRadius = UDim.new(0, 6)
    task.defer(RefreshConfigList)
end

do
    local left = MakePanel(Content.Settings, 0, 0, 0, 0, 0.5, -6, 1, 0)
    local right = MakePanel(Content.Settings, 0.5, 6, 0, 0, 0.5, -6, 1, 0)
    PanelTitle(left, "KEYBINDS"); PanelTitle(right, "INFO")
    local y = 36
    y = AddKeybind(left, "Minimize Menu", y, S.MinimizeKey, "Minimize")
    y = AddToggle(left, "Streamproof", y, S.Streamproof, function(v)
        SetStreamproof(v)
    end, "Streamproof")
    local spHint = Instance.new("TextLabel")
    spHint.Size = UDim2.new(1, -24, 0, 36); spHint.Position = UDim2.new(0, 12, 0, y)
    spHint.BackgroundTransparency = 1
    spHint.Text = "hides menu + ESP/FOV from\nOBS / Medal / Discord / Twitch\n(depends on executor support)"
    spHint.TextColor3 = COL.textMute; spHint.TextSize = 10; spHint.Font = Enum.Font.Gotham
    spHint.TextXAlignment = Enum.TextXAlignment.Left; spHint.TextYAlignment = Enum.TextYAlignment.Top
    spHint.Parent = left

    local info = Instance.new("TextLabel")
    info.Size = UDim2.new(1, -24, 0, 100); info.Position = UDim2.new(0, 12, 0, 40)
    info.BackgroundTransparency = 1
    info.Text = "Ghost.exe\n\nRMB = aim\nRightShift = hide (default)\nX = unload menu\nStreamproof = Settings"
    info.TextColor3 = COL.textDim; info.TextSize = 12; info.Font = Enum.Font.Gotham
    info.TextXAlignment = Enum.TextXAlignment.Left; info.TextYAlignment = Enum.TextYAlignment.Top
    info.Parent = right
end

SwitchTab("Aimbot")

table.insert(Connections, UserInputService.InputBegan:Connect(function(input)
    if Unloaded then return end
    if WaitingKey and input.KeyCode ~= Enum.KeyCode.Unknown then
        local btn = _G.GhostKeyBtns and _G.GhostKeyBtns[WaitingKey]
        if WaitingKey == "Freecam" then S.FreecamKey = input.KeyCode
        elseif WaitingKey == "Minimize" then S.MinimizeKey = input.KeyCode end
        if btn then btn.Text = input.KeyCode.Name; btn.TextColor3 = COL.text end
        WaitingKey = nil; return
    end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then HoldingAim = true
    elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
        if S.Tracers and not FreecamOn then SpawnTracer() end
    elseif input.KeyCode == S.MinimizeKey then Minimized = not Minimized; Window.Visible = not Minimized
    elseif input.KeyCode == S.FreecamKey then if FreecamOn then StopFreecam() else StartFreecam() end end
end))

table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then HoldingAim = false end
end))

local function HookPlayer(p)
    if p == LocalPlayer then return end
    CacheCharacter(p)
    table.insert(Connections, p.CharacterAdded:Connect(function()
        CharCache[p] = nil; ClearESP(p); task.wait(0.2); CacheCharacter(p)
    end))
end
for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end
table.insert(Connections, Players.PlayerAdded:Connect(HookPlayer))
table.insert(Connections, Players.PlayerRemoving:Connect(function(p) ClearESP(p); CharCache[p] = nil end))

task.spawn(function()
    while not Unloaded do
        for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then CacheCharacter(p) end end
        task.wait(1)
    end
end)

local espTick = 0
table.insert(Connections, RunService.RenderStepped:Connect(function()
    if Unloaded then return end
    if FOVCircle then
        if S.ShowFOV then
            FOVCircle.Position = UserInputService:GetMouseLocation()
            FOVCircle.Radius = S.FOV; FOVCircle.Visible = true
        else FOVCircle.Visible = false end
    end
    if S.Aimbot and HoldingAim and not FreecamOn then
        local t = GetClosest(); if t then AimAt(t) end
    end
    if S.NoRecoil then ApplyNoRecoil() end
    if S.NoSpread then ApplyNoSpread() end
    if S.AutoReload then TryAutoReload() end
    espTick = espTick + 1
    if espTick >= 2 then espTick = 0; UpdateESP() end
end))

EnsureConfigFolder()
print("Ghost.exe loaded")
end)

if not ok then
    warn("Ghost.exe error:")
    warn(err)
end
