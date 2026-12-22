-- InfoHUD 1.1.0 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- SHOW_ACCOUNT = false để ẩn tên. SHOW_STATS = false để ẩn cấp và tiền.
-- Mặc định đọc LocalPlayer.Data hoặc leaderstats. "--" là chưa có dữ liệu.
-- Có thể đặt _G.CONFIG.READ_STAT = function(player,key) ... return number end
-- key = "Level", "Beli", "Fragments". Không gửi thông tin ra ngoài.
-- Khi đổi từ bản cũ, mở lại game một lần để xóa tác vụ cũ.
-- Mặc định giới hạn 15 FPS, đổi _G.CONFIG.FPS_LIMIT trước khi chạy nếu cần.
-- Dừng HUD và các tác vụ của bản này bằng _G.UGAF_InfoHUD.stop().
-- Dừng không khôi phục vật liệu/ánh sáng. Mở lại game để khôi phục.
-- HUD riêng cho bước thử 4/8. Chrome 1.0.22 chưa đọc hai dòng mới.
local function cfg(key, default)
    if _G.CONFIG and _G.CONFIG[key] ~= nil then
        return _G.CONFIG[key]
    end
    return default
end

local SHOW_FPS     = cfg("SHOW_FPS",     true)
local SHOW_PLAYERS = cfg("SHOW_PLAYERS", true)
local SHOW_PING    = cfg("SHOW_PING",    true)
local FIX_LAG      = cfg("FIX_LAG",      true)
local FPS_LIMIT    = cfg("FPS_LIMIT",    15)
local DISABLE_3D   = cfg("DISABLE_3D",   false)

repeat task.wait(1) until game:IsLoaded()
local Players = game:GetService("Players")
repeat task.wait(0.5) until Players.LocalPlayer

local RunService  = game:GetService("RunService")
local Stats       = game:GetService("Stats")
local Lighting    = game:GetService("Lighting")
local Workspace   = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer


local SHOW_ACCOUNT = cfg("SHOW_ACCOUNT", true)
local SHOW_STATS = cfg("SHOW_STATS", true)
local previous = _G.UGAF_InfoHUD
if type(previous) == "table" and type(previous.stop) == "function" then
    pcall(previous.stop)
end
local session, connections = {}, {}
local alive = true
local gui
local function listen(signal, callback)
    if not alive then return end
    connections[#connections + 1] = signal:Connect(function(...)
        if alive then callback(...) end
    end)
end
local function stop(destroying)
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do c:Disconnect() end
    connections = {}
    if _G.UGAF_InfoHUD == session then _G.UGAF_InfoHUD = nil end
    if gui and not destroying then gui:Destroy() end
end
session.stop = function() stop(false) end
_G.UGAF_InfoHUD = session

-- Một GUI làm mốc vòng đời, kể cả khi chỉ bật tối ưu đồ họa.
gui = Instance.new("ScreenGui")
gui.Name = "InfoHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2147483647
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() gui.OnTopOfCoreBlur = true end)
local function mount(parent)
    if not parent or not alive then return false end
    local old = parent:FindFirstChild("InfoHUD")
    gui.Parent = parent
    if old and old ~= gui then old:Destroy() end
    return true
end
local ok, mounted = pcall(function()
    return mount((gethui and gethui()) or game:GetService("CoreGui"))
end)
if not ok or not mounted then
    local playerGui = LocalPlayer:WaitForChild("PlayerGui", 12)
    if not mount(playerGui) then stop(false) return end
end
listen(gui.Destroying, function() stop(true) end)

if DISABLE_3D or (previous and previous.disabled3D) then
    local applied = pcall(function() RunService:Set3dRenderingEnabled(not DISABLE_3D) end)
    session.disabled3D = applied and DISABLE_3D
end
local cap = setfpscap or set_fps_cap
local lastLimit
local function applyLimit()
    if type(cap) ~= "function" then return end
    local n = tonumber(cfg("FPS_LIMIT", FPS_LIMIT))
    if n and n > 0 and n ~= lastLimit and pcall(cap, n) then lastLimit = n end
end
applyLimit()

if FIX_LAG then
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)

    pcall(function()
        Lighting.GlobalShadows            = false
        Lighting.FogEnd                   = 9e9
        Lighting.EnvironmentDiffuseScale  = 0
        Lighting.EnvironmentSpecularScale = 0
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") then
                pcall(function() v.Enabled = false end)
            elseif v:IsA("Atmosphere") then
                pcall(function() v.Density = 0 v.Haze = 0 v.Glare = 0 end)
            end
        end
    end)

    pcall(function()
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            terrain.WaterWaveSize     = 0
            terrain.WaterWaveSpeed    = 0
            terrain.WaterReflectance  = 0
            terrain.WaterTransparency = 0
        end
    end)


    local effects = {ParticleEmitter=true, Trail=true, Beam=true, Smoke=true,
        Fire=true, Sparkles=true, PointLight=true, SpotLight=true, SurfaceLight=true}
    local function optimizeObject(obj, initial)
        local class = obj.ClassName
        if effects[class] then
            if obj.Enabled then obj.Enabled = false end
        elseif class == "Decal" or class == "Texture" then
            if obj.Transparency ~= 1 then obj.Transparency = 1 end
        elseif initial and class == "Explosion" then
            obj.Visible = false
        elseif initial and class ~= "Terrain" and obj:IsA("BasePart") then
            if obj.Material ~= Enum.Material.Plastic then obj.Material = Enum.Material.Plastic end
            if obj.Reflectance ~= 0 then obj.Reflectance = 0 end
            if obj.CastShadow then obj.CastShadow = false end
        end
    end
    listen(Workspace.DescendantAdded, function(obj)
        local k = obj.ClassName
        if effects[k] or k == "Decal" or k == "Texture" then
            pcall(optimizeObject, obj, false)
        end
    end)
    -- Duyệt từng nhánh thay vì giữ một mảng toàn bộ bản đồ.
    task.spawn(function()
        local stack = {Workspace}
        local count, started = 0, os.clock()
        local function budget()
            count = count + 1
            if count >= 500 or (count % 20 == 0 and os.clock() - started >= 0.002) then
                task.wait()
                count, started = 0, os.clock()
            end
        end
        while alive and #stack > 0 do
            local parent = table.remove(stack)
            for _, obj in ipairs(parent:GetChildren()) do
                if not alive then return end
                pcall(optimizeObject, obj, true)
                stack[#stack + 1] = obj
                budget()
            end
            budget()
        end
    end)
end

local function makeLabel(y, size, x)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Position               = UDim2.new(0, x or 16, 0, y)
    l.Size                   = UDim2.new(0, 320, 0, size + 6)
    l.Font                   = Enum.Font.FredokaOne
    l.TextSize               = size
    l.TextXAlignment         = Enum.TextXAlignment.Left
    l.TextStrokeColor3       = Color3.new(0, 0, 0)
    l.TextStrokeTransparency = 0.2
    l.ZIndex                 = 1000
    l.Text                   = ""
    l.Parent                 = gui
    return l
end

local MAX_PLAYERS  = Players.MaxPlayers > 0 and Players.MaxPlayers or 12
local PING_GAP     = 18
local fpsLabel     = SHOW_FPS     and makeLabel(14, 44) or nil
local pingLabel    = SHOW_PING    and makeLabel(24, 34) or nil
local playersLabel = SHOW_PLAYERS and makeLabel(66, 34) or nil

local function repositionPing()
    if not (pingLabel and fpsLabel) then return end
    pingLabel.Position = UDim2.new(0, 16 + fpsLabel.TextBounds.X + PING_GAP, 0, 24)
end

if SHOW_PLAYERS then
    local function updatePlayers()
        local n = #Players:GetPlayers()
        playersLabel.Text = string.format("Người: %d/%d", n, MAX_PLAYERS)
        if n >= MAX_PLAYERS then
            playersLabel.TextColor3 = Color3.fromRGB(255, 85, 85)
        elseif n >= 9 then
            playersLabel.TextColor3 = Color3.fromRGB(255, 200, 60)
        else
            playersLabel.TextColor3 = Color3.fromRGB(85, 230, 130)
        end
    end
    updatePlayers()
    listen(Players.PlayerAdded, updatePlayers)
    listen(Players.PlayerRemoving, function()
        task.defer(function() if alive then updatePlayers() end end)
    end)
end


-- Hai dòng riêng, chữ trắng trên nền tối, số nguyên không rút gọn.
local function strip(name, y, height)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.BackgroundColor3 = Color3.fromRGB(7, 12, 20)
    label.BackgroundTransparency = 0
    label.Position = UDim2.new(0.01, 0, y, 0)
    label.Size = UDim2.new(0.98, 0, height, 0)
    label.Font = Enum.Font.RobotoMono
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextScaled = true
    label.TextWrapped = false
    label.Text = ""
    label.Active = false
    label.ZIndex = 1000
    label.Parent = gui
    return label
end
local nameLine = SHOW_ACCOUNT and strip("Account", SHOW_STATS and 0.82 or 0.91, 0.09)
local valueLine = SHOW_STATS and strip("Stats", 0.91, 0.085)
local function readStat(key)
    local custom = cfg("READ_STAT", nil)
    if type(custom) == "function" then
        local value = custom(LocalPlayer, key)
        if value ~= nil then return value end
    end
    for _, folder in ipairs({"Data", "leaderstats"}) do
        local group = LocalPlayer:FindFirstChild(folder)
        local item = group and group:FindFirstChild(key)
        if item and item:IsA("ValueBase") then return item.Value end
    end
end
local function stat(key)
    local found, value = pcall(readStat, key)
    local n = found and tonumber(value)
    if n and n >= 0 and n < math.huge and n % 1 == 0 then return string.format("%.0f", n) end
    return "--"
end
local function updateStats()
    if nameLine then
        local text = "@" .. LocalPlayer.Name
        if SHOW_STATS then text = text .. "  LV " .. stat("Level") end
        if alive and nameLine.Text ~= text then nameLine.Text = text end
    end
    if valueLine then
        local text = (not nameLine and "LV " .. stat("Level") .. "  " or "")
            .. "BELI " .. stat("Beli") .. "  F " .. stat("Fragments")
        if alive and valueLine.Text ~= text then valueLine.Text = text end
    end
end

local function getPing()
    local ok, v = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok and type(v) == "number" and v >= 0 and v <= 3000 then return v end
    local ok2, p = pcall(function() return LocalPlayer:GetNetworkPing() * 2000 end)
    if ok2 and type(p) == "number" and p >= 0 and p <= 3000 then return p end
    return nil
end

local function updatePing()
    local ms = getPing()
    local val = ms and math.floor(ms + 0.5)
    local text = val and ("Ping: " .. val .. "ms") or "Ping: --"
    if pingLabel.Text == text then return end
    pingLabel.Text = text
    pingLabel.TextColor3 = not val and Color3.fromRGB(180,180,180)
        or val < 80 and Color3.fromRGB(85,230,130)
        or val < 150 and Color3.fromRGB(255,200,60) or Color3.fromRGB(255,85,85)
    repositionPing()
end
task.spawn(function()
    while alive and gui.Parent do
        applyLimit()
        if pingLabel then updatePing() end
        updateStats()
        task.wait(2)
    end
    if alive then stop(false) end
end)

if SHOW_FPS then
    local frames, last = 0, os.clock()
    listen(RunService.RenderStepped, function()
        frames = frames + 1
        local t = os.clock()
        if t - last >= 1 then
            local fps = math.floor(frames / (t - last) + 0.5)
            fpsLabel.Text = "FPS: " .. fps
            if fps >= 10 then
                fpsLabel.TextColor3 = Color3.fromRGB(85, 230, 130)
            elseif fps >= 5 then
                fpsLabel.TextColor3 = Color3.fromRGB(255, 200, 60)
            else
                fpsLabel.TextColor3 = Color3.fromRGB(255, 85, 85)
            end
            repositionPing()
            frames = 0
            last   = t
        end
    end)
end
