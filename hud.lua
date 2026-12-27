-- InfoHUD 1.4.7 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- Ẩn tin ẩn thanh dưới. Hiện map khôi phục cảnh và hiệu ứng. 6 mục mở chi tiết.
-- Giữ DISABLE_3D=false để thấy quái. HIDE_MAP=false để bắt đầu với map hiện. SHOW_INFO=false để bắt đầu với thanh dưới ẩn.
-- READ_INVENTORY=false nếu muốn tắt bước hỏi kho của người chơi hiện tại.
-- NEAR_RADIUS=140 (stud), đặt 0 để bỏ lượt kiểm tra bổ sung quanh nhân vật.
-- Chỉ xác nhận xanh sau hai lần đọc đủ sáu mục và cùng LV >= 2800.
-- Nếu kho trả nil, thử đọc dữ liệu riêng đã tải và thẻ trong danh sách đồ đã sở hữu.
-- Nếu chưa có thẻ, chọn Vật Phẩm và giữ mỗi nhóm vài giây. Nút 6 mục chỉ mở bảng HUD.
-- Chỉ nhớ trong phiên hiện tại. Dữ liệu cũ không tự cho phép báo xanh.
-- Không ghi đè trạng thái bằng tên nhân vật, cấp hoặc bảng của script khác.
-- SHOW_ACCOUNT = false để ẩn tên. SHOW_STATS = false để ẩn cấp và tiền.
-- Mặc định đọc LocalPlayer.Data hoặc leaderstats. "--" là chưa có dữ liệu.
-- Có thể đặt _G.CONFIG.READ_STAT = function(player,key) ... return number end
-- key = "Level", "Beli", "Fragments". Không gửi dữ liệu tới dịch vụ bên ngoài.
-- Khi đổi từ bản cũ, mở lại game một lần để xóa tác vụ cũ.
-- Mặc định giới hạn 10 FPS, đổi _G.CONFIG.FPS_LIMIT trước khi chạy nếu cần.
-- Dừng HUD và các tác vụ của bản này bằng _G.UGAF_InfoHUD.stop().
-- Dừng không khôi phục vật liệu/ánh sáng. Mở lại game để khôi phục.
-- Khi cần AutoFarm đọc màn hình, hãy bật Hiện tin và đóng bảng chi tiết.
local config={}
if type(_G.CONFIG)=="table" then
    for key,value in pairs(_G.CONFIG) do config[key]=value end
end
local function cfg(key, default)
    if config[key] ~= nil then
        return config[key]
    end
    return default
end

local SHOW_FPS     = cfg("SHOW_FPS",     true)
local SHOW_PLAYERS = cfg("SHOW_PLAYERS", true)
local SHOW_PING    = cfg("SHOW_PING",    true)
local FIX_LAG      = cfg("FIX_LAG",      true)
-- Chốt riêng từng lần nạp. Đổi cấu hình rồi chạy lại HUD nếu muốn đổi mức.
local FPS_LIMIT = tonumber(cfg("FPS_LIMIT", 10)) or 0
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
local session, connections = {version="1.4.7"}, {}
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
            if v:IsA("Atmosphere") then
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
        end
    end)


end

-- Ẩn hình ảnh trên máy này. Không xóa vật thể, đổi va chạm hoặc xóa Terrain.
local mapHidden = cfg("HIDE_MAP", true) == true
local radius=math.min(250,math.max(0,tonumber(cfg("NEAR_RADIUS",140)) or 140))
local effects = {ParticleEmitter=true, Trail=true, Beam=true, Smoke=true,
    Fire=true, Sparkles=true, PointLight=true, SpotLight=true, SurfaceLight=true,
    ColorCorrectionEffect=true, BloomEffect=true, BlurEffect=true,
    DepthOfFieldEffect=true, SunRaysEffect=true}
local protected = {enemy=true,enemies=true,npc=true,npcs=true,characters=true,
    players=true,boat=true,boats=true,seabeasts=true,bosses=true,monsters=true,
    mobs=true,animals=true,summons=true,pets=true,seaevents=true}
local sceneryRoots = {map=true,island=true,islands=true,world=true,
    environment=true,buildings=true,trees=true,props=true,decorations=true,
    ocean=true,sea=true,water=true,rocks=true,terrain=true,foliage=true,
    effects=true,vfx=true,particles=true,_worldorigin=true,structures=true,
    scenery=true,decor=true,vegetation=true,landscape=true,visualeffects=true}
local hidden,hiddenCount={},0
local updateMapLabel
local scanVersion=0
local function restore(obj,record)
    if obj[record.key]==record.target then obj[record.key]=record.old end
end
local function release(obj)
    local record=hidden[obj]
    if not record then return end
    hidden[obj]=nil
    hiddenCount=hiddenCount-1
    pcall(restore,obj,record)
end
releaseMap=function(version)
    -- Lúc bấm Hiện map, chia nhỏ việc khôi phục để tránh khựng trên điện thoại.
    -- Lúc nạp lại / dừng hẳn, phải hoàn tất trước khi phiên sau bắt đầu.
    if version and hiddenCount>320 then
        local pending={}
        for obj in pairs(hidden) do pending[#pending+1]=obj end
        for i,obj in ipairs(pending) do
            if not alive or mapHidden or version~=scanVersion then return end
            release(obj)
            if i%320==0 then task.wait() end
        end
    else
        for obj in pairs(hidden) do release(obj) end
    end
    if alive and updateMapLabel then updateMapLabel() end
end
local function mask(obj,key,target)
    local old=obj[key]
    if old==target or type(old)~=type(target) then return false end
    obj[key]=target
    if obj[key]~=target then return false end
    hidden[obj]={key=key,old=old,target=target}
    hiddenCount=hiddenCount+1
    return true
end
local function hide(obj,key,target)
    local record=hidden[obj]
    if record then
        if obj[record.key]==record.target then return true end
        -- Bản đồ đã tự đổi trạng thái. Ghi lại giá trị mới để khôi phục đúng.
        release(obj)
    end
    if key then return mask(obj,key,target) end
    if obj.Transparency>=1 then return false end
    -- Camera có thể tự ghi đè LocalTransparencyModifier ở sát người chơi.
    local ok,changed=pcall(mask,obj,"Transparency",1)
    if ok and changed then return true end
    return mask(obj,"LocalTransparencyModifier",1)
end
local function actor(node)
    if node==LocalPlayer.Character or protected[node.Name:lower()] then return true end
    local class=node.ClassName
    if class=="Tool" or class=="Accessory" or class=="Camera" or class=="WorldModel" then return true end
    if class=="Model" then
        return node:FindFirstChildOfClass("Humanoid") or node:FindFirstChild("HumanoidRootPart")
            or node:FindFirstChildOfClass("AnimationController")
    end
    return false
end
local function scenery(obj)
    if protected[obj.Name:lower()] or obj.Name=="HumanoidRootPart" then return false end
    local node,named=obj.Parent,false
    while node and node~=Workspace do
        if actor(node) then return false end
        if not named and sceneryRoots[node.Name:lower()] then named=true end
        node=node.Parent
    end
    if node~=Workspace then return false end
    if named or obj.Anchored then return true end
    local root=obj.AssemblyRootPart
    return root~=nil and root.Anchored
end
-- Vật thể CanQuery=false không có trong truy vấn bán kính. Duyệt luân phiên
-- cả nhóm này và các hiệu ứng đã tải, không mở kết nối cho từng vật thể.
local extras,slots,cursor={},{},1
-- Kiểm tra lại các khối đã tải theo từng lô nhỏ, kể cả ngoài vùng gần.
local surfaces,positions,surfaceIndex={},{},1
local function trackSurface(obj)
    if positions[obj] then return end
    surfaces[#surfaces+1]=obj
    positions[obj]=#surfaces
end
local function track(obj)
    if slots[obj] then return end
    extras[#extras+1]=obj
    slots[obj]=#extras
end
local function forget(obj)
    release(obj)
    local index=positions[obj]
    if index then
        local last=surfaces[#surfaces]
        surfaces[index]=last
        positions[last]=index
        surfaces[#surfaces]=nil
        positions[obj]=nil
    end
    local pos=slots[obj]
    if not pos then return end
    local last=extras[#extras]
    extras[pos]=last
    slots[last]=pos
    extras[#extras]=nil
    slots[obj]=nil
end
local function optimize(obj,refreshOnly)
    local class=obj.ClassName
    if class=="Terrain" then
        if mapHidden then track(obj) hide(obj,"WaterTransparency",1) end
    elseif effects[class] then
        if mapHidden then
            track(obj)
            hide(obj,"Enabled",false)
        end
    elseif class=="Decal" or class=="Texture" or class=="SurfaceGui" then
        if not mapHidden then return end
        local part=obj.Parent
        if part and part:IsA("BasePart") and part.ClassName~="Terrain" and scenery(part) then
            track(obj)
            if class=="SurfaceGui" then hide(obj,"Enabled",false) else hide(obj) end
        else
            forget(obj)
        end
    elseif obj:IsA("BasePart") then
        if not scenery(obj) then forget(obj) return false end
        local masked=false
        if mapHidden then
            masked=hide(obj)
            if obj.CanQuery==false then track(obj) else trackSurface(obj) end
        end
        if FIX_LAG and not refreshOnly and not masked then
            if obj.Material~=Enum.Material.Plastic then obj.Material=Enum.Material.Plastic end
            if obj.Reflectance~=0 then obj.Reflectance=0 end
            if obj.CastShadow then obj.CastShadow=false end
        end
        return masked
    end
end
local mapLink
local function watchMap(root)
    if mapLink then mapLink:Disconnect() mapLink=nil end
    if not root then return end
    mapLink=root.DescendantRemoving:Connect(function(obj)
        if alive then forget(obj) end
    end)
end
watchMap(Workspace:FindFirstChild("Map"))
listen(Workspace.ChildAdded,function(obj)
    if obj.Name=="Map" then watchMap(obj) end
end)
connections[#connections+1]={Disconnect=function() watchMap(nil) end}
-- Khi mới vào, ưu tiên các vật ở sát nhân vật. Lượt toàn cảnh vẫn chạy
-- độc lập kể cả khi nhân vật chưa xuất hiện hoặc truy vấn gần không có kết quả.
local function scan(root,version)
    if not root then return end
    local char=LocalPlayer.Character
    local center=char and char:FindFirstChild("HumanoidRootPart")
    if mapHidden and center and radius>0 then
        local ok,parts=pcall(function()
            return Workspace:GetPartBoundsInRadius(center.Position,math.min(55,radius))
        end)
        if ok then
            local since=os.clock()
            for j,part in ipairs(parts) do
                if not alive or version~=scanVersion then return end
                if char~=LocalPlayer.Character then break end
                if part.ClassName~="Terrain" then pcall(optimize,part,true) end
                if j%16==0 and (os.clock()-since>=.003 or j%448==0) then
                    task.wait()
                    since=os.clock()
                end
            end
        end
    end
    local stack={root}
    local n,t=0,os.clock()
    while alive and #stack>0 and version==scanVersion do
        local obj=table.remove(stack)
        -- Tránh xử lý hai lần những khối đã ẩn trong lượt gần.
        if not hidden[obj] then pcall(optimize,obj) end
        local first
        for _,v in ipairs(obj:GetChildren()) do
            if obj==Workspace and v.Name=="Map" then first=v else stack[#stack+1]=v end
        end
        if first then stack[#stack+1]=first end
        n=n+1
        if n>=1024 or (n%16==0 and os.clock()-t>=.004) then
            task.wait()
            n,t=0,os.clock()
        end
    end
    if alive and version==scanVersion then
        session.scanning=false
        session.scanSeconds=os.clock()-session.scanStarted
        if updateMapLabel then updateMapLabel() end
    end
end
local function startScan()
    session.scanning=true
    session.scanStarted,session.scanSeconds=os.clock(),nil
    for _,obj in ipairs(Lighting:GetChildren()) do
        if effects[obj.ClassName] then pcall(optimize,obj) end
    end
    local terrain=Workspace:FindFirstChildOfClass("Terrain")
    if terrain then pcall(optimize,terrain) end
    task.spawn(scan,Workspace,scanVersion)
end
listen(Lighting.ChildAdded,function(obj)
    if mapHidden and effects[obj.ClassName] then pcall(optimize,obj) end
end)
if Lighting.ChildRemoved then listen(Lighting.ChildRemoved,forget) end
listen(Workspace.DescendantAdded,function(obj)
    local class=obj.ClassName
    if (mapHidden and (class=="Texture" or class=="Decal" or class=="SurfaceGui" or effects[class] or class=="Terrain"))
        or ((FIX_LAG or mapHidden) and obj:IsA("BasePart")) then
        pcall(optimize,obj)
    elseif mapHidden and (class=="Humanoid" or class=="AnimationController") then
        -- Khi một model tải từng phần, Humanoid có thể đến sau thân và đầu.
        local model=obj.Parent
        if model and model.ClassName=="Model" then
            for _,v in ipairs(model:GetDescendants()) do
                if not effects[v.ClassName] then forget(v) end
            end
        end
    end
end)
listen(Workspace.DescendantRemoving,forget)
if FIX_LAG or mapHidden then startScan() end

-- Lượt gần độc lập với lượt quét toàn cảnh. Ưu tiên vùng người chơi vừa đến.
local nearBusy,nextNear=false,0
local function checkNearby()
    if not mapHidden or radius==0 or nearBusy or os.clock()<nextNear then return end
    local char=LocalPlayer.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if not root then session.nearby,session.nearErrors=nil,nil return end
    local version=scanVersion
    nearBusy=true
    nextNear=os.clock()+4
    task.spawn(function()
        local ok,value,errors=pcall(function()
            local parts=Workspace:GetPartBoundsInRadius(root.Position,radius)
            local count,failed=0,0
            local since=os.clock()
            for i,part in ipairs(parts) do
                if not alive or not mapHidden or version~=scanVersion or char~=LocalPlayer.Character then return end
                if part.ClassName~="Terrain" then
                    local safe,wasHidden=pcall(optimize,part,true)
                    if not safe then failed=failed+1
                    elseif wasHidden then count=count+1 end
                end
                if i%16==0 and (os.clock()-since>=.002 or i%320==0) then
                    task.wait()
                    since=os.clock()
                end
            end
            return count,failed
        end)
        nearBusy=false
        if alive and mapHidden and version==scanVersion then
            session.nearby=ok and value or nil
            session.nearErrors=ok and errors or nil
            updateMapLabel()
        end
    end)
end
-- Tải nhân vật chậm hoặc hồi sinh: không đợi hết chu kỳ đọc thông số.
if LocalPlayer.CharacterAdded then
    listen(LocalPlayer.CharacterAdded,function()
        nextNear=0
        session.nearby=nil
    end)
end
local function verifySurface(obj)
    if not obj.Parent then forget(obj) return end
    local record=hidden[obj]
    if record and obj[record.key]==record.target then return end
    if not record and obj.Transparency>=1 then return end
    optimize(obj,true)
end
local function refreshExtras()
    while alive do
        if mapHidden then
            if not session.nearby and not nearBusy then checkNearby() end
            for _=1,math.min(200,#surfaces) do
                if surfaceIndex>#surfaces then surfaceIndex=1 end
                local obj=surfaces[surfaceIndex]
                if not obj then break end
                surfaceIndex=surfaceIndex+1
                pcall(verifySurface,obj)
            end
            for _=1,math.min(96,#extras) do
                if cursor>#extras then cursor=1 end
                local obj=extras[cursor]
                if not obj then break end
                cursor=cursor+1
                if obj.Parent then pcall(optimize,obj,true) else forget(obj) end
            end
        end
        task.wait(.25)
    end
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

-- Chỉ kiểm tra đồ của chính người chơi. Không mua, đổi trang bị hoặc sửa tiến độ.
local targets = {
    {"Godhuman","God Human"},
    {"Cursed Dual Katana","CursedDualKatana"},
    {"Valkyrie Helm","ValkyrieHelm"},
    {"Skull Guitar","Soul Guitar","SkullGuitar","SoulGuitar"},
    {"Mirror Fractal","MirrorFractal"},
    {"Pull Lever","PullLever","Pulled Lever","PulledLever","LeverPulled","HasPulledLever"}
}
local function verdict(v,lever)
    if type(v)=="boolean" then return v end
    if not lever and type(v)=="number" and v>=0 then return v>0 end
end
local function check(folder,alias,lever)
    local node=folder:FindFirstChild(alias)
    local state
    local function merge(v)
        if v==nil then return end
        if state~=nil and v~=state then state="?" else state=v end
    end
    if not alias:find(" ") then
        merge(verdict(folder:GetAttribute(alias),lever))
    end
    if not node then return state end
    if not lever and (node:IsA("Tool") or node:IsA("Accessory")) then merge(true) end
    if node:IsA("ValueBase") then merge(verdict(node.Value,lever)) end
    for _,key in ipairs(lever and {"Pulled","Completed"} or {"Owned","Unlocked","Count","Amount","Quantity"}) do
        local item=node:FindFirstChild(key)
        merge(verdict(node:GetAttribute(key),lever))
        if item and item:IsA("ValueBase") then merge(verdict(item.Value,lever)) end
    end
    return state
end
-- Only visible Roblox inventory entries. Do not read unrelated overlays or shops.
local seenInBag={}
local viLower={}
if utf8 and utf8.codes and utf8.char then
    local upper="ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬĐÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴ"
    local lower="àáảãạăằắẳẵặâầấẩẫậđèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ"
    local names={}
    for _,c in utf8.codes(lower) do names[#names+1]=utf8.char(c) end
    local i=0
    for _,c in utf8.codes(upper) do i=i+1 viLower[utf8.char(c)]=names[i] end
end
local function normalized(text)
    local v=text:lower():gsub("<br%s*/?>"," "):gsub("<[^>]+>",""):gsub(" "," ")
    v=v:gsub("[\194-\244][\128-\191]+",viLower):gsub("%s+"," ")
    return v:match("^%s*(.-)%s*$")
end
local bagNames={}
for i=1,5 do
    for _,name in ipairs(targets[i]) do bagNames[normalized(name)]=i end
end
for i,aliases in ipairs({
    {"Thần Diệt Quyền","Thần diệt quyền"},
    {"Song Kiếm Nhật Bị Nguyền","Song Kiếm Nhật bị nguyền","Song Kiếm Bị Nguyền","Song Kiếm Nhật Bị Nguyền Rủa"},
    {"Mũ Valkyrie","Mũ Chiến Binh Valkyrie"},
    {"Đàn Guitar Linh Hồn","Guitar Linh Hồn","Đàn Guitar Đầu Lâu","Guitar Đầu Lâu","Đàn Linh Hồn"},
    {"Mảnh Gương","Mảnh Vỡ Gương"}
}) do
    for _,name in ipairs(aliases) do bagNames[normalized(name)]=i end
end
-- Kho riêng của người chơi. Không dùng bảng tiến độ bên ngoài hay danh sách bán đồ.
local inventoryEnabled=cfg("READ_INVENTORY",true) and game.GameId==994732206
local inventory,invBusy,invStart,nextRead,invAt={},false,0,0,0
local invStatus=inventoryEnabled and "Kho đang chờ"
    or (not cfg("READ_INVENTORY",true) and "Kho đã tắt" or "Kho ngoài Blox Fruits")
local leverNames={}
for _,alias in ipairs(targets[6]) do leverNames[normalized(alias)]=true end
local groups={owneditems=true,inventory=true,items=true,data=true,materials=true,weapons=true,
    swords=true,guns=true,accessories=true,melee=true,fightingstyles=true,
    fightingstylesowned=true,progress=true,questprogress=true,unlocks=true,quests=true}
local function entryState(index,entry)
    if type(entry)~="table" then
        if type(entry)=="boolean" then return entry end
        if index~=6 then return verdict(tonumber(entry),false) end
        return nil
    end
    if index==6 then
        for _,key in ipairs({"Pulled","pulled","LeverPulled","Completed","completed"}) do
            if type(entry[key])=="boolean" then return entry[key] end
        end
        return nil
    end
    local yes=false
    for _,key in ipairs({"Owned","owned","Unlocked","unlocked","Count","count",
                         "Amount","amount","Quantity","quantity"}) do
        local raw=entry[key]
        if raw~=nil then
            local value=verdict(raw,false)
            if type(raw)=="string" then
                if raw=="true" or raw=="false" then value=raw=="true"
                else value=verdict(tonumber(raw),false) end
            end
            if value~=true then return value end
            yes=true
        end
    end
    -- Vật liệu phải có số lượng dương hoặc cờ sở hữu rõ ràng.
    if yes then return true end
    if index~=5 and type(entry.Name or entry.name)=="string" then return true end
end
local function parseInventory(entries)
    local matches,conflict,visited={},{},{}
    local total,remaining=0,4096
    local function item(name,entry)
        if type(name)~="string" then return end
        local key=normalized(name)
        total=total+1
        local index=bagNames[key] or (leverNames[key] and 6)
        if not index or conflict[index] then return end
        local state=entryState(index,entry)
        if state==nil then return end
        if matches[index]~=nil and state~=matches[index] then
            matches[index]=nil
            conflict[index]=true
        else
            matches[index]=state
        end
    end
    local function visit(rows,depth)
        if depth>5 or visited[rows] then return end
        visited[rows]=true
        for k,v in pairs(rows) do
            remaining=remaining-1
            if remaining<0 then return end
            local key=type(k)=="string" and normalized(k) or ""
            if type(v)=="table" and groups[(key:gsub(" ",""))] then
                visit(v,depth+1)
            elseif type(v)=="table" and type(v.Name or v.name)=="string" then
                item(v.Name or v.name,v)
            elseif bagNames[key] or leverNames[key] then
                item(k,v)
            elseif type(k)=="number" and type(v)=="table" then
                visit(v,depth+1)
            end
        end
    end
    visit(entries,0)
    if remaining<0 then return nil,"Kho quá nhiều dòng" end
    if total==0 then return nil,"Kho trống hoặc sai định dạng" end
    local count=0
    for i=1,6 do
        if conflict[i] then matches[i]="?" end
        if matches[i]==true then count=count+1 end
    end
    return matches,"Kho: "..total.." dòng · "..count.." khớp"
end
-- Một số bản giao diện lưu dữ liệu của chính người chơi trong StringValue
-- hoặc thuộc tính Inventory. Chỉ giải mã JSON ở máy, không gửi yêu cầu mới.
local decodedCache={}
local function localItems()
    local result={}
    for _,owner in ipairs({LocalPlayer,LocalPlayer:FindFirstChild("Data")}) do
        for _,field in ipairs({"Inventory","OwnedItems","Materials","FightingStyles","QuestProgress"}) do
            local obj=owner:FindFirstChild(field)
            local raw=obj and obj:IsA("StringValue") and obj.Value or owner:GetAttribute(field)
            if type(raw)=="string" and #raw<=524288 and raw:match("^%s*[%[{]") then
                local id=owner.Name.."."..field
                local cache=decodedCache[id]
                if not cache or cache.raw~=raw then
                    local ok,rows=pcall(function()
                        local data=game:GetService("HttpService"):JSONDecode(raw)
                        if type(data)=="table" and data.success~=false and data.Success~=false then
                            return parseInventory(data)
                        end
                    end)
                    cache={raw=raw,items=ok and rows or {}}
                    decodedCache[id]=cache
                end
                for i,value in pairs(cache.items) do
                    if result[i]~=nil and result[i]~=value then result[i]="?"
                    else result[i]=value end
                end
            end
        end
    end
    return result
end
local function fetchOwnInventory()
    local storage=game:GetService("ReplicatedStorage")
    local remotes=storage:FindFirstChild("Remotes")
    local reader=remotes and remotes:FindFirstChild("CommF_")
    if not reader or not reader:IsA("RemoteFunction") then return nil,"Kho chưa sẵn sàng" end
    -- Cùng một lần đọc. Phân biệt không có dữ liệu, trả cờ, và dữ liệu JSON.
    -- Không ghi nội dung phản hồi vào nhật ký hay gọi thêm lệnh khác.
    local entries,payload=reader:InvokeServer("getInventory")
    if entries==true and payload~=nil then entries=payload end
    if type(entries)=="string" then
        if #entries>524288 then return nil,"Kho: chuỗi quá dài" end
        if not entries:match("^%s*[%[{]") then return nil,"Kho: chuỗi, chưa có danh sách" end
        local ok,decoded=pcall(function()
            return game:GetService("HttpService"):JSONDecode(entries)
        end)
        if not ok or type(decoded)~="table" then return nil,"Kho: JSON sai định dạng" end
        entries=decoded
    end
    if entries==nil then return nil,"Kho: nil · mở Túi Đồ" end
    if type(entries)=="boolean" then return nil,"Kho: "..tostring(entries).." · mở Túi Đồ" end
    if type(entries)~="table" then return nil,"Kho: "..type(entries).." · mở Túi Đồ" end
    if entries.Success==false or entries.success==false then return nil,"Kho: đọc không thành công" end
    return parseInventory(entries)
end
local function requestInventory()
    if not inventoryEnabled then return end
    local now=os.clock()
    if invBusy then
        if now-invStart>=12 then invStatus="Kho phản hồi chậm" end
        return
    end
    if now<nextRead then return end
    invBusy,invStart=true,now
    invStatus="Đang đọc kho…"
    task.spawn(function()
        local ok,found,status=pcall(fetchOwnInventory)
        if not alive then return end
        invBusy=false
        local fresh=os.clock()-invStart<12
        inventory=(ok and fresh and found) or {}
        invAt=os.clock()
        invStatus=not fresh and "Kho phản hồi chậm" or (ok and status) or "Không đọc được kho"
        -- Nếu game chưa tải xong đối tượng đọc kho, chưa có lệnh nào được gửi.
        local delay=ok and status=="Kho chưa sẵn sàng" and 3 or ((ok and found) and 30 or 45)
        nextRead=os.clock()+delay
    end)
end
-- Xác nhận đúng cửa sổ trước khi đọc nhãn vật phẩm.
-- Không tìm chữ trên toàn màn hình, bảng nhiệm vụ hay menu ngoài.
local bagStatus="Túi: đang tìm cửa sổ"
local bagCurrent,bagPrevious={},{}
local bagRoots={"Inventory","InventoryFrame","InventoryWindow","InventoryMenu",
    "ItemInventory","ItemStorage","Túi Đồ","Túi đồ"}
local ignoreUI={shop=true,store=true,catalog=true,market=true,template=true,
    preview=true,tooltip=true,description=true,recipes=true,crafting=true,
    requirements=true,required=true,locked=true,search=true,searchbar=true,
    searchbox=true,itemdetails=true,details=true,notowned=true,unowned=true}
local function visible(obj)
    if obj:IsA("ScreenGui") then return obj.Enabled~=false end
    if obj:IsA("GuiObject") then return obj.Visible~=false end
    return true
end
local function inside(root,main,checkControl)
    local p=root
    while p and p~=main do
        if not visible(p) or (not checkControl and ignoreUI[p.Name:lower()]) then return false end
        p=p.Parent
    end
    return p==main
end
local function textOf(o)
    if not (o:IsA("TextLabel") or o:IsA("TextButton")) then return "" end
    local text=o.ContentText
    if not text or text=="" then text=o.Text end
    return normalized(text or "")
end
-- Nhận diện bảng Túi Đồ kể cả khi nằm ngoài Main. Chỉ đọc tên món bên
-- trong một bảng đã xác định. Không lấy danh sách từ HUD hay cửa hàng.
-- Chỉ đối chiếu toàn bộ tên, kể cả khi Roblox tách chữ, chèn ký tự
-- không in được, hoặc dùng một tên tiếng Anh và một bản dịch khác nhau.
local baseLetters={}
if utf8 and utf8.codes then
    for letter,chars in pairs({a="áàảãạâấầẩẫậăắằẳẵặ",e="éèẻẽẹêếềểễệ",
        i="íìỉĩị",o="óòỏõọôốồổỗộơớờởỡợ",u="úùủũụưứừửữự",y="ýỳỷỹỵ",d="đ"}) do
        for _,code in utf8.codes(chars) do baseLetters[utf8.char(code)]=letter end
    end
end
local function keyOf(text)
    local s=normalized(text):gsub("[\204\205][\128-\191]",""):gsub("[\194-\244][\128-\191]+",baseLetters)
    s=s:gsub("\226\128[\128-\143]",""):gsub("\226\128\175",""):gsub("\239\187\191","")
    return (s:gsub("[%s_%-]",""))
end
local itemKeys={valkyriehelmet=3}
for alias,i in pairs(bagNames) do itemKeys[keyOf(alias)]=i end
local categories={phukien=true,accessory=true,accessories=true,kiem=true,sword=true,
    swords=true,sung=true,gun=true,guns=true,vatlieu=true,nguyenlieu=true,
    material=true,materials=true,vo=true,melee=true,fightingstyle=true}
local function categoryTab(text)
    local key=keyOf(text)
    local group=key:match("^(.-)%(%d+%)$")
    return group and (categories[group] or group=="tatca" or group=="all")
end
local function nameIndex(text)
    if not text or text=="" or #text>256 then return end
    text=text:gsub("×","x")
    local value,amount=text:match("^(.-)%s+[xX]%s*(%d+)$")
    if not value then value,amount=text:match("^(.-)%s*%((%d+)%)$") end
    local key=keyOf(value or text)
    local index=itemKeys[key]
    if not index then
        local kind,rest=(value or text):match("^([^:]+):%s*(.+)$")
        if kind and categories[keyOf(kind)] then index=itemKeys[keyOf(rest)] end
    end
    return index,tonumber(amount)
end
-- Chẩn đoán chỉ ghi loại nhãn trong Túi Đồ và vị trí tương đối.
-- Không in chữ lạ, ô nhập, tên tài khoản, key hay nội dung từ script khác.
local probe=false
local probeText="Mở Túi Đồ để kiểm tra"
local probeNames={"Godhuman","Song Kiếm","Mũ Valkyrie","Guitar","Mảnh Gương"}
local probeLabels={tuido="Túi Đồ",inventory="Inventory",kiem="Kiếm",sword="Kiếm",
    sung="Súng",gun="Súng",phukien="Phụ kiện",accessory="Phụ kiện",balo="Ba lô",
    khobau="Kho báu",khocatgiu="Kho cất giữ",timkiem="Tìm kiếm",search="Tìm kiếm",
    kiemtushita="Kiếm Tushita",tushita="Tushita",dinhbagai="Đinh Ba Gai",
    songkiem="Song Kiếm (phần)",nhatbi="Nhật Bị (phần)",nguyen="Nguyền (phần)",
    mu="Mũ (phần)",valkyrie="Valkyrie (phần)",tatca="Tất cả",all="Tất cả"}
local function probeName(obj,text)
    local id=nameIndex(text) or nameIndex(obj.Text or "")
    if id then return probeNames[id] end
    local key=keyOf(text):gsub("%(%d+%)$","")
    return probeLabels[key] or (categories[key] and "Loại đồ") or "Chữ khác"
end
local function coords(obj)
    local ok,value=pcall(function()
        local p,size=obj.AbsolutePosition,obj.AbsoluteSize
        local v=Workspace.CurrentCamera.ViewportSize
        if v.X<=0 or v.Y<=0 then return "--" end
        return string.format("%.0f,%.0f",(p.X+size.X/2)*100/v.X,(p.Y+size.Y/2)*100/v.Y)
    end)
    return ok and value or "--"
end
local previousRoot,previousTitle,previousMarker,previousTab
local function heading(obj)
    local t=keyOf(textOf(obj)):gsub("%(%d+%)$","")
    return t=="tuido" or t=="tuivatpham" or t=="inventory" or t=="iteminventory"
end
local function marker(obj)
    if obj:IsA("TextBox") then
        local t=keyOf(obj.PlaceholderText or "")
        return t:find("timkiem",1,true) or t:find("search",1,true)
    end
    local t=keyOf(textOf(obj))
    return t:match("^tatca%(%d+%)$") or t:match("^all%(%d+%)$")
        or t=="khocatgiu" or t=="balo" or t=="backpack" or t=="itemstorage"
        or t=="timkiem" or t=="search" or t:match("^tuychinh%(%d+%)$") or t=="builds"
end
local function findOpenBag(pg,main)
    if previousRoot and previousTitle and previousTab and previousMarker
        and inside(previousRoot,pg) and inside(previousTitle,previousRoot,true)
        and inside(previousMarker,previousRoot,true) and inside(previousTab,previousRoot,true)
        and heading(previousTitle) and marker(previousMarker) and categoryTab(textOf(previousTab)) then
        return previousRoot,nil,true
    end
    previousRoot,previousTitle,previousMarker,previousTab=nil,nil,nil,nil
    local queue={pg}
    local titles,markers,layouts,known,tabs,content={},{},{},{},{},{}
    local function mark(obj,registry)
        local p=obj.Parent
        for _=1,16 do
            if not p or p==pg or p==main then break end
            registry[p]=obj
            p=p.Parent
        end
    end
    local pos,since=1,os.clock()
    while pos<=#queue and pos<=14000 do
        if pos%96==0 and os.clock()-since>.002 then
            task.wait()
            if not alive then return end
            since=os.clock()
        end
        local obj=queue[pos]
        pos=pos+1
        local name=obj.Name:lower()
        if visible(obj) and (not ignoreUI[name] or obj:IsA("TextBox") or name=="searchbar" or name=="search" or name=="template") then
            if obj:IsA("ScrollingFrame") or obj:IsA("UIGridLayout") then
                mark(obj,layouts)
                layouts[obj]=obj
            end
            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                local text=textOf(obj)
                if #text<100 then
                    if heading(obj) then titles[#titles+1]=obj end
                    if marker(obj) then mark(obj,markers) end
                    if categoryTab(text) then mark(obj,tabs) end
                    if categories[keyOf(text)] then mark(obj,content) end
                end
            elseif obj~=pg and obj~=main and not obj:IsA("GuiButton") then
                for _,key in ipairs(bagRoots) do
                    if obj.Name==key then known[#known+1]=obj break end
                end
            end
            for _,child in ipairs(obj:GetChildren()) do
                if #queue>=14001 then break end
                queue[#queue+1]=child
            end
        end
    end
    -- Tiêu đề, ô tìm, thanh lọc và thẻ đồ có thể thuộc bốn nhánh khác nhau.
    -- Không lấy ngay nút Túi Đồ bên trái hay hàng tab ở đầu cửa sổ.
    local best,score,bestTitle,verified=nil,0,nil,false
    local function consider(p,title,named)
        if not p or p==pg or p==main or not inside(p,pg) then return end
        local native=main and inside(p,main)
        local strong=title and markers[p] and tabs[p] and content[p]
        if p:IsA("ScreenGui") and not named and not strong then return end
        if not strong and not (layouts[p] and (native or markers[p])) then return end
        local quality=(strong and 100 or 0)+(content[p] and 24 or 0)+(tabs[p] and 8 or 0)
            +(markers[p] and 4 or 0)+(title and 2 or 0)+(named and 1 or 0)+(native and 1 or 0)
        if quality>score then
            best,score,bestTitle,verified=p,quality,title,not not strong
        end
    end
    for _,title in ipairs(titles) do
        local p=title.Parent
        for _=1,16 do
            if not p or p==pg or p==main then break end
            consider(p,title,false)
            p=p.Parent
        end
    end
    for _,p in ipairs(known) do consider(p,nil,true) end
    if best then
        if verified then
            previousRoot,previousTitle,previousMarker,previousTab=best,bestTitle,markers[best],tabs[best]
        end
        return best,nil,verified
    end
    return nil,pos>14000 and "Túi: giao diện quá lớn"
        or #titles>0 and "Túi: có tên, thiếu vùng đồ"
        or #known>0 and "Túi: chưa có danh sách" or "Túi: chưa thấy tiêu đề"
end
local function quantity(text,allowPlain)
    text=text:gsub("×","x")
    local n=text:match("^x%s*(%d+)$") or text:match("^(%d+)%s*x$")
    if not n and allowPlain then n=text:match("^(%d+)$") end
    return tonumber(n)
end
local function matchCard(obj,root,inList,strong,text,split)
    local index,amount=nameIndex(text)
    local card=obj.Parent
    if obj:IsA("TextLabel") or obj:IsA("TextButton") then
        if not index and obj.Text and obj.Text~="" then index,amount=nameIndex(obj.Text) end
        if not index and split then index,amount=nameIndex(split) end
    elseif (inList or strong) and (obj:IsA("Frame") or obj:IsA("ImageButton") or obj:IsA("ImageLabel")) then
        index=nameIndex(obj.Name)
        if not index then
            local data=obj:GetAttribute("ItemName")
            if type(data)=="string" then index=nameIndex(data) end
        end
        card=obj
    end
    if not index or not card then return end
    if card==root or card:IsA("ScrollingFrame") then
        if not strong or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
        card=obj
    end
    local p=card
    while p and p~=root and p.Parent and not p:IsA("ScrollingFrame") do
        if p.Parent:FindFirstChildOfClass("UIGridLayout") or p.Parent:IsA("ScrollingFrame") then
            card=p
            inList=true
            break
        end
        if p:IsA("GuiButton") then card=p break end
        p=p.Parent
    end
    local count=tonumber(amount)
    for _,child in ipairs(card:GetChildren()) do
        if visible(child) then
            local key=child.Name:lower()
            if key=="locked" or key=="unowned" or key=="notowned" then return end
            if index==5 then
                local num=quantity(textOf(child),key=="count" or key=="quantity" or key=="amount")
                if num then count=count and math.min(num,count) or num end
            end
        end
    end
    if not strong and not inList and not card:IsA("GuiButton") and not card:IsA("ImageButton") then return end
    if index==5 and not count then
        for _,key in ipairs({"Count","Quantity","Amount"}) do
            local label=card:FindFirstChild(key,true)
            if label and inside(label,card) then count=quantity(textOf(label),true) end
            if count then break end
        end
        if not count then return end
    end
    return index,count==nil or count>0
end
-- Lượt đọc thứ hai chỉ trong cửa sổ túi. Trò chơi có thể giữ tên
-- Template/Preview trên thẻ đã điền dữ liệu. Ghép theo nhánh chung
-- nhỏ nhất của loại đồ và tên, không ghép chữ giữa hai thẻ.
local cardKinds={kiem=2,sword=2,swords=2,phukien=3,accessory=3,accessories=3,
    sung=4,gun=4,guns=4,vatlieu=5,nguyenlieu=5,material=5,materials=5}
local function readTypedCards(root,found,lines)
    local nodes,typed,since=0,0,os.clock()
    local function read(obj,depth)
        if depth>40 or nodes>=8000 or not alive or not visible(obj) or obj:IsA("TextBox") then return end
        nodes=nodes+1
        if nodes%96==0 and os.clock()-since>.003 then
            task.wait()
            if not alive then return end
            since=os.clock()
        end
        local key=obj.Name:lower()
        if ignoreUI[key] and key~="template" and key~="preview" and key~="search" and key~="searchbar" then return end
        local kids=obj:GetChildren()
        local blocked=false
        if obj~=root and not obj:IsA("ScrollingFrame") and #kids<=40 then
            for _,child in ipairs(kids) do
                local k=child.Name:lower()
                if visible(child) and (k=="locked" or k=="unowned" or k=="notowned") then return {stop=true} end
            end
        end
        local info
        local function add(kind,id,count,word,origin)
            info=info or {words={}}
            if kind then
                if info.kind and info.kind~=kind then info.mixed=true end
                info.kind=kind
            end
            if id then
                if info.id and info.id~=id then info.mixed=true end
                info.id,info.origin=id,origin
            end
            if count then info.amount=math.min(info.amount or count,count) end
            if word and #info.words<5 then info.words[#info.words+1]={word,origin} end
        end
        local text=textOf(obj)
        if text~="" then
            local kind=cardKinds[keyOf(text)]
            local id,count=nameIndex(text)
            if not id and obj.Text then id,count=nameIndex(obj.Text) end
            if not kind and obj.Text then kind=cardKinds[keyOf(obj.Text)] end
            local amount=count or quantity(text,key=="count" or key=="quantity" or key=="amount")
            if kind then typed=typed+1 end
            local fragment
            if not kind and not id and not amount and #text<=48 then fragment=text end
            add(kind,id,amount,fragment,obj)
        end
        for _,child in ipairs(kids) do
            if nodes>=8000 or not alive then break end
            local k=child.Name:lower()
            if visible(child) and (k=="locked" or k=="unowned" or k=="notowned") then blocked=true end
            local part=read(child,depth+1)
            if part then
                if part.stop then blocked=true
                else
                    add(part.kind,part.id,part.amount,nil,part.origin)
                    for _,pair in ipairs(part.words) do add(nil,nil,nil,pair[1],pair[2]) end
                end
            end
        end
        if not info then return end
        if blocked or info.mixed or obj==root or obj:IsA("ScrollingFrame") then return {stop=true} end
        if not info.kind then return info end
        if not info.id and #info.words>=2 and #info.words<=4 then
            table.sort(info.words,function(a,b)
                local x,y=a[2].AbsolutePosition,b[2].AbsolutePosition
                if x and y and x.Y~=y.Y then return x.Y<y.Y end
                if x and y and x.X~=y.X then return x.X<y.X end
                return (a[2].LayoutOrder or 0)<(b[2].LayoutOrder or 0)
            end)
            local phrases={}
            for _,word in ipairs(info.words) do phrases[#phrases+1]=word[1] end
            info.id=nameIndex(table.concat(phrases," "))
            info.origin=info.words[1][2]
        end
        if not info.id then return info end
        if info.id~=info.kind then return {stop=true} end
        if info.id==5 and not info.amount then return info end
        local value=info.amount==nil or info.amount>0
        if found[info.id]~=nil and found[info.id]~=value then found[info.id]="?"
        else found[info.id]=value end
        if probe and #lines<5 then
            lines[#lines+1]=(value and "+ " or "0 ")..probeNames[info.id].."  "..coords(info.origin)
        end
        return {stop=true}
    end
    read(root,0)
    return typed
end
local function inspectBag()
    probeText="Chưa xác định được vùng túi"
    local lines,skipped={},0
    local skippedTypes={}
    local function skippedBranch(key)
        skipped=skipped+1
        skippedTypes[key]=(skippedTypes[key] or 0)+1
    end
    local pg=LocalPlayer:FindFirstChild("PlayerGui")
    local main=pg and pg:FindFirstChild("Main")
    local root,reason,strong
    if pg then root,reason,strong=findOpenBag(pg,main) end
    session.bagLabels,session.bagHits,session.bagScope=nil,0,nil
    if not root then
        bagPrevious={}
        session.lastBagRoot=nil
        bagStatus=reason or "Túi: chờ giao diện game"
        probeText=bagStatus
        return
    end
    if session.lastBagRoot~=root then bagPrevious={} end
    session.lastBagRoot=root
    local n,found,hits,labels=0,{},0,0
    local since=os.clock()
    local function visit(obj,inList,depth,joined)
        if depth>36 or n>=6000 or not alive then return end
        n=n+1
        if n%96==0 and os.clock()-since>.003 then
            task.wait()
            if not alive then return end
            since=os.clock()
        end
        if not visible(obj) or obj:IsA("TextBox") then return end
        local key=obj.Name:lower()
        if ignoreUI[key] and key~="template" then skippedBranch(key) return end
        local kids=obj:GetChildren()
        local kind,hasIcon=false,obj:IsA("ImageButton") or obj:IsA("ImageLabel")
        local blocked=false
        local first,second
        if #kids>0 and #kids<=40 and not obj:IsA("ScrollingFrame") and obj~=root then
            for _,child in ipairs(kids) do
                if visible(child) then
                    local name=child.Name:lower()
                    if name=="locked" or name=="notowned" or name=="unowned" then blocked=true end
                    if child:IsA("ImageLabel") or child:IsA("ImageButton") then hasIcon=true end
                    if child:IsA("TextLabel") and not ignoreUI[name] then
                        local value=textOf(child)
                        if categories[keyOf(value)] then kind=true
                        elseif #value>0 and #value<=60 and not quantity(value,true) then
                            if not first then first=child elseif second==nil then second=child else second=false end
                        end
                    end
                end
            end
        end
        if blocked and (kind or obj:IsA("GuiButton") or obj:IsA("ImageLabel")) then return end
        -- Chỉ nhận thẻ mẫu đang hiển thị nếu có cả loại đồ và hình minh họa.
        if key=="template" and not (strong and kind and hasIcon) then skippedBranch(key) return end
        local combine
        if first and second and (kind or hasIcon) then
            if (first.LayoutOrder or 0)>(second.LayoutOrder or 0) then first,second=second,first end
            combine=textOf(first).." "..textOf(second)
            if not nameIndex(combine) then combine=textOf(second).." "..textOf(first) end
        end
        inList=inList or obj:IsA("ScrollingFrame")
        local text=textOf(obj)
        if text~="" then labels=labels+1 end
        local idx,owned=matchCard(obj,root,inList,strong,text,joined)
        if probe and text~="" and #lines<8 then
            local item=idx and probeNames[idx] or probeName(obj,text)
            local mark=owned==true and "+" or owned==false and "0" or "-"
            lines[#lines+1]=string.format("%d %s %s  %s",#lines+1,mark,item,coords(obj))
        end
        if idx then
            if found[idx]~=nil and found[idx]~=owned then found[idx]="?"
            else found[idx]=owned end
        end
        for _,child in ipairs(kids) do
            if n>=6000 or not alive then break end
            visit(child,inList,depth+1,child==first and combine or nil)
        end
    end
    visit(root,false,0)
    local cardLines,typed={},0
    if skipped>0 or not strong or next(found)==nil or probe then
        typed=readTypedCards(root,found,cardLines)
    end
    if not alive or not inside(root,pg) then
        bagPrevious={}
        bagStatus="Túi: đã đóng"
        return
    end
    for i=1,5 do
        local value=found[i]
        if value~=nil then
            if value==true then hits=hits+1 end
            -- Ngừng dùng kết quả cũ ngay khi thấy số 0 hoặc hai thẻ mâu thuẫn.
            if value~=true then seenInBag[i]=nil end
            if value==bagPrevious[i] or value~=true then
                bagCurrent[i]=value
                if value==true then seenInBag[i]=os.clock() end
            end
        end
    end
    bagPrevious=found
    session.bagLabels,session.bagHits,session.bagScope=labels,hits,strong and "panel" or "list"
    bagStatus=(strong and "Túi" or "Danh sách")..": "..labels.." nhãn · "..hits.." khớp"..(n>=6000 and "+" or "")
    if probe then
        local where=(strong and "Khung" or "Danh sách").." @ "..coords(root).." (%)"
        local stats=labels.." nhãn · "..hits.." khớp · "..typed.." thẻ"
        if hits==0 and skipped>0 then
            local top,count="",0
            for key,num in pairs(skippedTypes) do if num>count then top,count=key,num end end
            cardLines[1]="Lọc: "..top.." ×"..count
        end
        for _,line in ipairs(lines) do
            if #cardLines<8 then cardLines[#cardLines+1]=line end
        end
        probeText=where.."\n"..stats.."\n"..table.concat(cardLines,"\n")
    end
    if hits==0 then previousRoot=nil end
end
-- Những thư mục này có thể nằm trong Data hoặc lồng bên trong Inventory.
local folders={"Inventory","Items","Backpack","Materials","Weapons","Accessories",
    "Swords","Guns","Melee","FightingStyles","Fighting Styles","Quests",
    "QuestProgress","Progress","Unlocks","OwnedItems"}
local function dataRoots()
    local roots={LocalPlayer}
    local function add(obj)
        if obj and #roots<32 then roots[#roots+1]=obj end
    end
    add(LocalPlayer:FindFirstChild("Data"))
    add(LocalPlayer.Character)
    local i=1
    while i<=#roots and #roots<32 do
        local node=roots[i]
        if not node:IsA("ValueBase") and not node:IsA("Tool") then
            for _,key in ipairs(folders) do add(node:FindFirstChild(key)) end
        end
        i=i+1
    end
    return roots
end
local wornKeys={Melee=1,FightingStyle=1,EquippedMelee=1,Sword=2,
    EquippedSword=2,Accessory=3,EquippedAccessory=3,Gun=4,EquippedGun=4}
local function equipped()
    local worn={}
    local data=LocalPlayer:FindFirstChild("Data")
    if data then
        for key,index in pairs(wornKeys) do
            local obj=data:FindFirstChild(key)
            local v=obj and obj:IsA("ValueBase") and obj.Value or data:GetAttribute(key)
            if type(v)=="string" and bagNames[normalized(v)]==index then worn[index]=true end
        end
    end
    return worn
end
local function mapStatus()
    if not mapHidden then return "Map đang hiện" end
    local near=radius==0 and "tắt" or tostring(session.nearby or "?")
    local seconds=session.scanSeconds or (os.clock()-(session.scanStarted or os.clock()))
    local extra=string.format(session.scanning and "quét %.0fs" or "xong %.1fs",seconds)
    if (session.nearErrors or 0)>0 then extra=session.nearErrors.." lỗi" end
    return "Ẩn gần: "..near.." · "..extra
end
local lastSeen,stableGear={},{}
local function progressCount()
    requestInventory()
    bagCurrent={}
    if not pcall(inspectBag) then
        bagCurrent,bagPrevious={},{}
        bagStatus="Túi: lỗi khi đọc thẻ"
    end
    local roots=dataRoots()
    local worn=equipped()
    local parsed,localData=pcall(localItems)
    if not parsed then localData={} end
    local results,yes,unknown,stale={},0,0,0
    local now=os.clock()
    for i,keys in ipairs(targets) do
        local positive,negative,source=worn[i]==true,false," [Đeo]"
        for _,root in ipairs(roots) do
            for _,key in ipairs(keys) do
                local found=check(root,key,i==6)
                if found==true then
                    positive=true
                    source=root==LocalPlayer.Character and " [Đeo]" or root.Name=="Backpack" and " [Ba lô]" or " [Dữ liệu]"
                elseif found==false then negative=true
                elseif found=="?" then positive,negative=true,true end
            end
        end
        if localData[i]==true then positive,source=true," [Dữ liệu]"
        elseif localData[i]==false then negative=true
        elseif localData[i]=="?" then positive,negative=true,true end
        local liveGear=positive
        if now-invAt<40 then
            if inventory[i]==true then positive,source=true," [Kho]"
            elseif inventory[i]==false then negative=true
            elseif inventory[i]=="?" then negative,positive=true,true end
        end
        if bagCurrent[i]==true then
            if not positive then positive,source=true," [Túi]" end
        elseif bagCurrent[i]==false then negative=true
        elseif bagCurrent[i]=="?" then positive,negative=true,true end
        if negative then
            seenInBag[i],lastSeen[i],stableGear[i]=nil,nil,nil
        elseif i<=4 then
            -- Trang bị lâu dài đã thấy hai lần trong cùng phiên người chơi.
            -- Không dùng lịch sử để kết luận vật liệu hay trạng thái kéo cần.
            if liveGear or bagCurrent[i]==true then
                if stableGear[i] or bagCurrent[i] then lastSeen[i]=now end
                stableGear[i]=true
            else
                stableGear[i]=nil
                if not positive and lastSeen[i] then
                    positive,source=true," [Đã thấy]"
                    if now-lastSeen[i]>30 then stale=stale+1 end
                end
            end
        elseif i==5 and not positive and seenInBag[i] and now-seenInBag[i]<30 then
            positive,source=true," [Túi]"
        end
        local state="?"
        if positive and not negative then state="OK" yes=yes+1
        elseif negative and not positive then state="NO"
        else unknown=unknown+1 end
        local note=state=="OK" and source or (positive and negative and " [lệch]" or "")
        results[i]=state.."  "..keys[1]..note
    end
    session.inventoryStatus=invStatus
    results[7]=invStatus=="Kho: nil · mở Túi Đồ" and session.bagLabels and "Kho: nil · dùng thẻ đồ" or invStatus
    results[8]=bagStatus
    results[9]=mapStatus()
    session.bagStatus,session.stale=bagStatus,stale
    return yes,unknown,table.concat(results,"\n"),stale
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
local map=button(-160,90)
local list=button(-261,96)
list.Text="6 mục · "..session.version
local inspect=button(-336,70)
inspect.Text="Soi túi"
local detail=Instance.new("TextLabel")
detail.Size=UDim2.new(0,270,0,180)
detail.Position=UDim2.new(1,-276,0,40)
detail.Font=Enum.Font.Code
detail.TextSize=13
detail.TextColor3=rgb(223,242,255)
detail.BackgroundColor3=rgb(12,23,38)
detail.Text="Đang đọc…"
detail.ZIndex=1010
detail.Visible=false
detail.Parent=gui
round(detail,.08)
updateMapLabel=function()
    session.hiddenCount=hiddenCount
    map.Text=mapHidden and ("Hiện map "..hiddenCount) or "Ẩn map"
end
local function refresh()
    if dock then dock.Visible=infoVisible end
    info.Visible=dock~=nil
    info.Text=infoVisible and "Ẩn tin" or "Hiện tin"
    updateMapLabel()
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
    nextNear,session.nearby,session.nearErrors=0,nil,nil
    refresh()
    scanVersion=scanVersion+1
    session.scanning=false
    if mapHidden then
        startScan()
        checkNearby()
    else
        extras,slots,cursor={},{},1
        surfaces,positions,surfaceIndex={},{},1
        task.spawn(releaseMap,scanVersion)
    end
end
listen(info.Activated,function() session.setInfo(not infoVisible) end)
listen(map.Activated,function() session.setMapHidden(not mapHidden) end)
listen(list.Activated,function()
    detail.Visible=probe or not detail.Visible
    probe=false
    inspect.Text="Soi túi"
    detail.Text=session.details or "Đang đọc…"
end)
listen(inspect.Activated,function()
    probe=not probe
    inspect.Text=probe and "Trở lại" or "Soi túi"
    detail.Visible=true
    detail.Text=probe and "Đang kiểm tra nhãn…" or session.details or "Đang đọc…"
end)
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
local confirmedLevel,confirmedAt=nil,0
local function updateStats()
    local level = stat("Level")
    if nameLine then
        local text = "Name: " .. LocalPlayer.Name

        if alive then write(nameLine,text) end
    end
    local success,count,unknown,summary,stale=pcall(progressCount)
    if not alive then return end
    if not success then
        count,unknown,summary,stale=0,6,"Lỗi khi đọc dữ liệu\n"..invStatus.."\n"..bagStatus.."\n"..mapStatus(),0
    end
    local now=os.clock()
    local potential=count==6 and unknown==0 and stale==0 and (tonumber(level) or 0)>=2800
    session.eligible=potential and confirmedLevel==level and now-confirmedAt<=6
    confirmedLevel,confirmedAt=potential and level or nil,now
    local reason
    if session.eligible then reason="Đủ 6 mục · đã đối chiếu"
    elseif potential then reason="Đủ 6 mục · chờ lần 2"
    elseif stale>0 then reason="Cần xem lại "..stale.." mục đã cất"
    elseif unknown>0 then reason="Có "..count.." · chưa rõ "..unknown.." · thiếu "..(6-count-unknown)
    elseif count==6 then reason="Đã có 6 · kiểm tra LV"
    else reason="Có "..count.." · thiếu "..(6-count) end
    summary=summary.."\n"..reason
    local displayed=probe and probeText or summary
    if detail.Text~=displayed then detail.Text=displayed end
    session.details=summary
    session.probeText=probe and probeText or nil
    session.unknown=unknown
    session.progress=count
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
        local pending=count==6 and not qualified and (stale>0 or potential)
        write(readyLine,pending and "CHỜ" or unknown==0 and (count .. "/6") or (count .. "+?"))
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
        checkNearby()
        updateMapLabel()
        applyLimit()
        if pingLabel then updatePing() end
        updateStats()
        task.wait(2)
    end
    if alive then stop(false) end
end)

task.spawn(refreshExtras)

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
