-- InfoHUD 1.4.4 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- Ẩn tin ẩn thanh dưới. Hiện map khôi phục cảnh và hiệu ứng. 6 mục mở chi tiết.
-- Giữ DISABLE_3D=false để thấy quái. HIDE_MAP=false để bắt đầu với map hiện. SHOW_INFO=false để bắt đầu với thanh dưới ẩn.
-- READ_INVENTORY=false nếu muốn tắt bước hỏi kho của người chơi hiện tại.
-- NEAR_RADIUS=140 (stud), đặt 0 để bỏ lượt kiểm tra bổ sung quanh nhân vật.
-- Chỉ xác nhận xanh sau hai lần đọc đủ sáu mục và cùng LV >= 2800.
-- Khi kho lỗi, mở Túi Đồ của game vài giây ở từng nhóm để đọc thẻ.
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
local session, connections = {version="1.4.4"}, {}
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
local function scan(root,version)
    if not root then return end
    local stack={root}
    local n,t=0,os.clock()
    while alive and #stack>0 and version==scanVersion do
        local obj=table.remove(stack)
        pcall(optimize,obj)
        local first
        for _,v in ipairs(obj:GetChildren()) do
            if obj==Workspace and v.Name=="Map" then first=v else stack[#stack+1]=v end
        end
        if first then stack[#stack+1]=first end
        n=n+1
        if n>=280 or (n%16==0 and os.clock()-t>.002) then
            task.wait()
            n,t=0,os.clock()
        end
    end
    if alive and version==scanVersion then
        session.scanning=false
        if updateMapLabel then updateMapLabel() end
    end
end
local function startScan()
    session.scanning=true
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
            for i,part in ipairs(parts) do
                if not alive or not mapHidden or version~=scanVersion or char~=LocalPlayer.Character then return end
                if part.ClassName~="Terrain" then
                    local safe,wasHidden=pcall(optimize,part,true)
                    if not safe then failed=failed+1
                    elseif wasHidden then count=count+1 end
                end
                if i%96==0 then task.wait() end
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
local groups={inventory=true,items=true,data=true,materials=true,weapons=true,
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
-- Chỉ xét giao diện kho của chính game trong PlayerGui.Main.
-- Không tìm chữ trên toàn màn hình, bảng nhiệm vụ hay menu ngoài.
local bagStatus="Túi: chờ mở Túi Đồ"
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
local function inside(root,main)
    local p=root
    while p and p~=main do
        if not visible(p) or ignoreUI[p.Name:lower()] then return false end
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
local lastSearch=-math.huge
local previousRoot
local function findOpenBag(main)
    if previousRoot and inside(previousRoot,main) then return previousRoot end
    for _,name in ipairs(bagRoots) do
        local root=main:FindFirstChild(name)
        if root and not root:IsA("GuiButton") and not root:IsA("TextLabel") and inside(root,main) then
            previousRoot=root
            return root
        end
    end
    -- Giới hạn số nút duyệt khi có nhiều bảng.
    if os.clock()-lastSearch<1 then return nil end
    lastSearch=os.clock()
    local stack={main}
    local n=0
    while #stack>0 and n<3000 do
        local obj=table.remove(stack)
        n=n+1
        if visible(obj) and not ignoreUI[obj.Name:lower()] then
            if obj~=main and not obj:IsA("GuiButton") then
                for _,name in ipairs(bagRoots) do
                    if obj.Name==name and not obj:IsA("TextLabel") then
                        previousRoot=obj
                        return obj
                    end
                end
            end
            local title=textOf(obj)
            if title=="túi đồ" or title=="inventory" then
                local panel=obj.Parent
                for _=1,3 do
                    if not panel or panel==main then break end
                    if panel:FindFirstChildWhichIsA("ScrollingFrame",true) or panel:FindFirstChildWhichIsA("UIGridLayout",true) then
                        previousRoot=panel
                        return panel
                    end
                    panel=panel.Parent
                end
            end
            for _,child in ipairs(obj:GetChildren()) do stack[#stack+1]=child end
        end
    end
end
local function quantity(text,allowPlain)
    local n=text:match("^x%s*(%d+)$") or text:match("^(%d+)%s*x$")
    if not n and allowPlain then n=text:match("^(%d+)$") end
    return tonumber(n)
end
local function matchCard(obj,root,inList)
    local text=textOf(obj)
    local value,amount=text:match("^(.-)%s+[xX]%s*(%d+)$")
    if not value then value,amount=text:match("^(.-)%s*%((%d+)%)$") end
    local index=bagNames[value or text]
    local card=obj.Parent
    if not index and inList and (obj:IsA("Frame") or obj:IsA("ImageButton")) then
        -- Chỉ xét tên thẻ bên trong danh sách vật phẩm.
        index=bagNames[normalized(obj.Name)]
        card=obj
    end
    if not index or not card or card==root or card:IsA("ScrollingFrame") then return end
    if not inList and card.Parent and card.Parent:FindFirstChildOfClass("UIGridLayout") then inList=true end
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
    if not inList and not card:IsA("GuiButton") and not card:IsA("ImageButton") then return end
    if index==5 and not count then return end
    return index,count==nil or count>0
end
local function inspectBag()
    local pg=LocalPlayer:FindFirstChild("PlayerGui")
    local main=pg and pg:FindFirstChild("Main")
    local root=main and visible(main) and findOpenBag(main)
    if not root then
        bagPrevious={}
        bagStatus=not main and "Túi: chờ giao diện game" or "Túi: chờ mở Túi Đồ"
        return
    end
    local n,found,hits=0,{},0
    local function visit(obj,inList,depth)
        if depth>30 or n>=4200 then return end
        n=n+1
        if not visible(obj) or ignoreUI[obj.Name:lower()] or obj:IsA("TextBox") then return end
        inList=inList or obj:IsA("ScrollingFrame")
        local idx,owned=matchCard(obj,root,inList)
        if idx then
            if found[idx]~=nil and found[idx]~=owned then found[idx]="?"
            else found[idx]=owned end
        end
        for _,child in ipairs(obj:GetChildren()) do visit(child,inList,depth+1) end
    end
    visit(root,false,0)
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
    bagStatus="Túi: mở · "..hits.." mục khớp"..(n>=4200 and " · còn nữa" or "")
end
-- Những thư mục này có thể nằm trong Data hoặc lồng bên trong Inventory.
local folders={"Inventory","Items","Backpack","Materials","Weapons","Accessories",
    "Swords","Guns","Melee","FightingStyles","Fighting Styles","Quests",
    "QuestProgress","Progress","Unlocks"}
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
    local extra=session.scanning and "đang quét" or ("R="..radius)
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
    results[7]=invStatus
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
        checkNearby()
        startScan()
    else
        extras,slots,cursor={},{},1
        surfaces,positions,surfaceIndex={},{},1
        task.spawn(releaseMap,scanVersion)
    end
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
local confirmedLevel,confirmedAt=nil,0
local function updateStats()
    local level = stat("Level")
    if nameLine then
        local text = "Name: " .. LocalPlayer.Name

        if alive then write(nameLine,text) end
    end
    local success,count,unknown,summary,stale=pcall(progressCount)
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
    if detail.Text~=summary then detail.Text=summary end
    session.details=summary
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
