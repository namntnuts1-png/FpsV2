-- InfoHUD 1.4.0 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- Ẩn tin ẩn thanh dưới. Ẩn map ẩn cảnh tĩnh. 6 mục mở chi tiết.
-- Giữ DISABLE_3D=false để thấy quái. HIDE_MAP=true để ẩn ngay. SHOW_INFO=false để bắt đầu với thanh dưới ẩn.
-- Chỉ xác nhận đủ khi LV >= 2800 và đủ sáu bằng chứng. ? là chưa biết.
-- SHOW_ACCOUNT = false để ẩn tên. SHOW_STATS = false để ẩn cấp và tiền.
-- Mặc định đọc LocalPlayer.Data hoặc leaderstats. "--" là chưa có dữ liệu.
-- Có thể đặt _G.CONFIG.READ_STAT = function(player,key) ... return number end
-- key = "Level", "Beli", "Fragments". Không gửi thông tin ra ngoài.
-- Khi đổi từ bản cũ, mở lại game một lần để xóa tác vụ cũ.
-- Mặc định giới hạn 15 FPS, đổi _G.CONFIG.FPS_LIMIT trước khi chạy nếu cần.
-- Dừng HUD và các tác vụ của bản này bằng _G.UGAF_InfoHUD.stop().
-- Dừng không khôi phục vật liệu/ánh sáng. Mở lại game để khôi phục.
-- Khi cần AutoFarm đọc màn hình, hãy bật Hiện tin và đóng bảng chi tiết.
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
-- Chốt riêng từng lần nạp. Đổi cấu hình rồi chạy lại HUD nếu muốn đổi mức.
local FPS_LIMIT = tonumber(cfg("FPS_LIMIT", 15)) or 0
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
local releaseMap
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
    if releaseMap then releaseMap() end
    if session.disabled3D then pcall(function() RunService:Set3dRenderingEnabled(true) end) end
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
-- Cấu hình không đổi nhưng game có thể đặt lại giới hạn khi chuyển cảnh.
-- Kiểm tra FPS kể cả khi tắt nhãn, không tạo thêm vòng lặp nền.
local nextCap, highSamples, capProblem = 0, 0, false
local function applyLimit(force)
    local now = os.clock()
    if not alive or FPS_LIMIT <= 0 or (not force and now < nextCap) then return end
    nextCap = now + 5
    local cap = type(setfpscap) == "function" and setfpscap or set_fps_cap
    if type(cap) ~= "function" then
        capProblem = true
        return
    end
    local success, result = pcall(cap, FPS_LIMIT)
    capProblem = not success or result == false
end
applyLimit(true)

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


end

-- Chỉ thay đổi độ hiển thị cục bộ. Không xóa đối tượng, thay đổi va chạm hay địa hình.
local mapHidden = cfg("HIDE_MAP", false) == true
local hidden = setmetatable({}, {__mode="k"})
local effects = {ParticleEmitter=true, Trail=true, Beam=true, Smoke=true,
    Fire=true, Sparkles=true, PointLight=true, SpotLight=true, SurfaceLight=true}
local skip = {Enemies=true, NPCs=true, Characters=true, Players=true, Boats=true,
    SeaBeasts=true, Bosses=true, Monsters=true, Mobs=true}
local function restore(obj, value)
    if obj.LocalTransparencyModifier == 1 then obj.LocalTransparencyModifier = value end
end
releaseMap = function()
    for obj, value in pairs(hidden) do pcall(restore,obj,value) end
    hidden = setmetatable({}, {__mode="k"})
end
local function scenery(obj)
    local node = obj.Parent
    while node and node ~= Workspace do
        if skip[node.Name] or node:FindFirstChildOfClass("Humanoid") or
            node:FindFirstChildOfClass("AnimationController") then return false end
        if node.Parent == Workspace then return node.Name == "Map" end
        node = node.Parent
    end
    return false
end
local function optimize(obj)
    local class = obj.ClassName
    if effects[class] then
        if FIX_LAG and obj.Enabled then obj.Enabled = false end
    elseif class ~= "Terrain" and obj:IsA("BasePart") and obj.Anchored and scenery(obj) then
        if mapHidden and hidden[obj]==nil and obj.Transparency<1 then
            hidden[obj]=obj.LocalTransparencyModifier
            obj.LocalTransparencyModifier=1
        end
        if FIX_LAG then
            if obj.Material~=Enum.Material.Plastic then obj.Material=Enum.Material.Plastic end
            if obj.Reflectance~=0 then obj.Reflectance=0 end
            if obj.CastShadow then obj.CastShadow=false end
        end
    end
end
local scanVersion=0
local mapLink
local function watchMap(root)
    if mapLink then mapLink:Disconnect() mapLink=nil end
    if not root then return end
    mapLink=root.DescendantRemoving:Connect(function(obj)
        local value=hidden[obj]
        if alive and value~=nil then hidden[obj]=nil pcall(restore,obj,value) end
    end)
end
watchMap(Workspace:FindFirstChild("Map"))
listen(Workspace.ChildAdded,function(obj)
    if obj.Name=="Map" then watchMap(obj) end
end)
connections[#connections+1]={Disconnect=function() watchMap(nil) end}
local function scan(root,version)
    if not root then return end
    local stack={root}
    local n,t=0,os.clock()
    while alive and #stack>0 and (not version or version==scanVersion) do
        local obj=table.remove(stack)
        pcall(optimize,obj)
        for _,v in ipairs(obj:GetChildren()) do stack[#stack+1]=v end
        n=n+1
        if n>=240 or (n%16==0 and os.clock()-t>.0015) then
            task.wait()
            n,t=0,os.clock()
        end
    end
end
listen(Workspace.DescendantAdded,function(obj)
    if (FIX_LAG and effects[obj.ClassName]) or ((FIX_LAG or mapHidden) and obj:IsA("BasePart") and obj.Anchored) then
        pcall(optimize,obj)
    end
end)
listen(Workspace.DescendantRemoving,function(obj)
    local value=hidden[obj]
    if value~=nil then hidden[obj]=nil pcall(restore,obj,value) end
end)
if FIX_LAG or mapHidden then task.spawn(scan, FIX_LAG and Workspace or Workspace:FindFirstChild("Map")) end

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
local PING_GAP     = 14
local fpsLabel     = SHOW_FPS     and makeLabel(14, 44) or nil
local pingLabel    = SHOW_PING    and makeLabel(24, 29) or nil
local playersLabel = SHOW_PLAYERS and makeLabel(66, 29) or nil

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


-- Thanh dưới chia cột. Các dòng vẫn nằm ngoài vùng ACCOUNT PROGRESS.
local TextService = game:GetService("TextService")
local rgb = Color3.fromRGB
local function round(node, amount)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(amount,0)
    corner.Parent = node
end
local function box(parent,x,y,w,h,color)
    local f = Instance.new("Frame")
    f.Position = UDim2.new(x,0,y,0)
    f.Size = UDim2.new(w,0,h,0)
    f.BackgroundColor3 = color
    f.BorderSizePixel = 0
    f.Active = false
    f.ZIndex = 1000
    f.Parent = parent
    return f
end
local dock
local nameLine,levelLine,valueLine,fragLine,readyLine,rail
if SHOW_ACCOUNT or SHOW_STATS then
    local panel = box(gui,.009,.867,.982,.128,rgb(11,19,34))
    dock = panel
    panel.Name = "InfoDock"
    panel.BackgroundTransparency = .045
    round(panel,.18)
    rail = box(panel,.012,.17,.006,.66,rgb(83,199,255))
    round(rail,.5)
    local function field(name,x,y,w,h,color)
        local label = Instance.new("TextLabel")
        label.Name = name
        label.BackgroundTransparency = 1
        label.BorderSizePixel = 0
        label.Position = UDim2.new(x,0,y,0)
        label.Size = UDim2.new(w,0,h,0)
        label.Font = Enum.Font.GothamBold
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextColor3 = color
        label.TextScaled = false
        label.TextWrapped = false
        label.TextSize = 22
        label.Text = ""
        label.Active = false
        label.ZIndex = 1001
        label.Parent = panel
        return label
    end
    if SHOW_ACCOUNT then
        nameLine = field("Account",.036,SHOW_STATS and .025 or .24,SHOW_STATS and .46 or .93,.51,rgb(241,248,255))
    end
    if SHOW_STATS then
        box(panel,.507,.15,.0025,.70,rgb(49,68,91))
        levelLine = field("Level",SHOW_ACCOUNT and .533 or .036,.035,.30,.49,rgb(108,210,255))
        valueLine = field("Stats",.036,.526,.46,.435,rgb(92,255,94))
        fragLine = field("Fragments",.533,.526,.30,.435,rgb(174,92,255))
        readyLine = field("Progress",.843,.115,.142,.77,rgb(226,234,249))
        readyLine.TextXAlignment = Enum.TextXAlignment.Center
        readyLine.BackgroundTransparency = 0
        round(readyLine,.24)
    end
end
local dimensions = {}
local function write(label, text)
    local size = label.AbsoluteSize
    if not size or size.X < 1 or size.Y < 1 then label.Text = text return end
    if label.Text == text and dimensions[label] == size then return end
    dimensions[label] = size
    local px = math.max(1,math.floor(size.Y * (label==readyLine and .67 or .91)))
    local width = math.max(1,size.X-6)
    local measured, bounds = pcall(function()
        return TextService:GetTextSize(text,px,label.Font,Vector2.new(10000,1000))
    end)
    local span = measured and bounds.X or (#text * px * 0.69)
    if span > width then px = math.max(1,math.floor(px * width / span)) end
    label.TextSize = px
    label.Text = text
end

-- Chỉ dùng dữ liệu người chơi có sẵn ở máy. Không quét GUI hoặc gọi lệnh mua đồ.
local targets = {
    {"Godhuman","God Human"},
    {"Cursed Dual Katana","CursedDualKatana"},
    {"Valkyrie Helm","ValkyrieHelm"},
    {"Skull Guitar","Soul Guitar","SkullGuitar","SoulGuitar"},
    {"Mirror Fractal","MirrorFractal"},
    {"Pull Lever","PulledLever","LeverPulled","HasPulledLever"}
}
local function verdict(v,lever)
    if type(v)=="boolean" then return v end
    if not lever and type(v)=="number" and v>=0 then return v>0 end
end
local function check(folder,alias,lever)
    local node=folder:FindFirstChild(alias)
    if not alias:find(" ") then
        local v=verdict(folder:GetAttribute(alias),lever)
        if v~=nil then return v end
    end
    if not node then return end
    if not lever and node:IsA("Tool") then return true end
    if node:IsA("ValueBase") then return verdict(node.Value,lever) end
    for _,key in ipairs(lever and {"Pulled"} or {"Owned","Count","Amount"}) do
        local item=node:FindFirstChild(key)
        local v=verdict(node:GetAttribute(key),lever)
        if v==nil and item and item:IsA("ValueBase") then v=verdict(item.Value,lever) end
        if v~=nil then return v end
    end
end
local function progressCount()
    local roots={LocalPlayer}
    for _,key in ipairs({"Data","Inventory","Backpack","Materials","QuestProgress"}) do
        local folder=LocalPlayer:FindFirstChild(key)
        if folder then roots[#roots+1]=folder end
    end
    if LocalPlayer.Character then roots[#roots+1]=LocalPlayer.Character end
    local initial=#roots
    for j=2,initial do
        for _,key in ipairs({"Inventory","Materials","Weapons","Accessories","FightingStyles","Quests","Progress","Unlocks"}) do
            local f=roots[j]:FindFirstChild(key)
            if f then roots[#roots+1]=f end
        end
    end
    local results,yes,unknown={},0,0
    for i,keys in ipairs(targets) do
        local positive,negative=false,false
        for _,root in ipairs(roots) do
            for _,key in ipairs(keys) do
                local found=check(root,key,i==6)
                if found==true then positive=true elseif found==false then negative=true end
            end
        end
        local state="?"
        if positive and not negative then state="OK" yes=yes+1
        elseif negative and not positive then state="NO"
        else unknown=unknown+1 end
        results[i]=state.."   "..keys[1]
    end
    return yes,unknown,table.concat(results,"\n")
end
local infoVisible=cfg("SHOW_INFO",true)~=false
local function button(x,width)
    local btn=Instance.new("TextButton")
    btn.Size=UDim2.new(0,width,0,28)
    btn.Position=UDim2.new(1,x,0,7)
    btn.Font=Enum.Font.GothamBold
    btn.TextSize=12
    btn.TextColor3=rgb(221,239,255)
    btn.BackgroundColor3=rgb(17,32,51)
    btn.BackgroundTransparency=.08
    btn.BorderSizePixel=0
    btn.ZIndex=1010
    btn.Parent=gui
    round(btn,.25)
    return btn
end
local info=button(-65,59)
local map=button(-137,67)
local list=button(-197,55)
list.Text="6 mục"
local detail=Instance.new("TextLabel")
detail.Size=UDim2.new(0,196,0,135)
detail.Position=UDim2.new(1,-202,0,40)
detail.Font=Enum.Font.Code
detail.TextSize=14
detail.TextColor3=rgb(223,242,255)
detail.BackgroundColor3=rgb(12,23,38)
detail.Text="Đang đọc…"
detail.ZIndex=1010
detail.Visible=false
detail.Parent=gui
round(detail,.08)
local function refresh()
    if dock then dock.Visible=infoVisible end
    info.Visible=dock~=nil
    info.Text=infoVisible and "Ẩn tin" or "Hiện tin"
    map.Text=mapHidden and "Hiện map" or "Ẩn map"
    session.mapHidden=mapHidden
    session.infoVisible=infoVisible
end
session.setInfo=function(on)
    if not alive then return end
    infoVisible=on==true
    refresh()
end
session.setMapHidden=function(on)
    if not alive or mapHidden==(on==true) then return end
    mapHidden=on==true
    refresh()
    scanVersion=scanVersion+1
    if mapHidden then task.spawn(scan,Workspace:FindFirstChild("Map"),scanVersion) else releaseMap() end
end
listen(info.Activated,function() session.setInfo(not infoVisible) end)
listen(map.Activated,function() session.setMapHidden(not mapHidden) end)
listen(list.Activated,function() detail.Visible=not detail.Visible end)
refresh()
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
    local level = stat("Level")
    if nameLine then
        local text = "Name: " .. LocalPlayer.Name

        if alive then write(nameLine,text) end
    end
    local success,count,unknown,summary=pcall(progressCount)
    if not success then count,unknown,summary=0,6,"Chưa đọc được dữ liệu" end
    if detail.Text~=summary then detail.Text=summary end
    session.details=summary
    session.unknown=unknown
    session.progress=count
    session.eligible=count==6 and (tonumber(level) or 0)>=2800
    if valueLine then
        local beli, frag = stat("Beli"), stat("Fragments")
        if not alive then return end
        write(levelLine,"LV " .. level)
        write(valueLine,"BELI  " .. beli)
        write(fragLine,"F  " .. frag)
        local lv = tonumber(level)
        local qualified = session.eligible
        local accent = qualified and rgb(93,248,183)
            or (unknown==0 and lv) and rgb(255,202,112) or rgb(177,197,225)
        rail.BackgroundColor3 = accent
        readyLine.TextColor3 = accent
        readyLine.BackgroundColor3 = qualified and rgb(9,71,59)
            or (unknown==0 and lv) and rgb(75,48,23) or rgb(34,49,72)
        write(readyLine, unknown==0 and (count .. "/6") or (count .. "+?"))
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

if SHOW_FPS or FPS_LIMIT > 0 then
    local frames, last = 0, os.clock()
    listen(RunService.RenderStepped, function()
        frames = frames + 1
        local t = os.clock()
        if t - last >= 1 then
            local fps = math.floor(frames / (t - last) + 0.5)
            local high = FPS_LIMIT > 0 and fps > FPS_LIMIT + math.max(2, FPS_LIMIT * 0.15)
            highSamples = high and (highSamples + 1) or 0
            if highSamples >= 2 then
                applyLimit(true)
                highSamples = 0
            end
            session.fps, session.limit, session.capProblem = fps, FPS_LIMIT, capProblem
            if fpsLabel then
                fpsLabel.Text = "FPS: " .. fps .. (capProblem and "!" or "")
                if fps >= 10 then
                    fpsLabel.TextColor3 = Color3.fromRGB(85, 230, 130)
                elseif fps >= 5 then
                    fpsLabel.TextColor3 = Color3.fromRGB(255, 200, 60)
                else
                    fpsLabel.TextColor3 = Color3.fromRGB(255, 85, 85)
                end
                repositionPing()
            end
            frames = 0
            last   = t
        end
    end)
end
