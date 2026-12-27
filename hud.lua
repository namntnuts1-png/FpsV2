-- InfoHUD 1.4.2 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- Ẩn tin ẩn thanh dưới. Ẩn map ẩn cảnh tĩnh. 6 mục mở chi tiết.
-- Giữ DISABLE_3D=false để thấy quái. HIDE_MAP=true để ẩn ngay. SHOW_INFO=false để bắt đầu với thanh dưới ẩn.
-- READ_INVENTORY=false nếu muốn tắt bước hỏi kho của người chơi hiện tại.
-- NEAR_RADIUS=140 (stud), đặt 0 để bỏ lượt kiểm tra bổ sung quanh nhân vật.
-- Chỉ xác nhận đủ khi LV >= 2800 và đủ sáu bằng chứng. ? là chưa biết.
-- SHOW_ACCOUNT = false để ẩn tên. SHOW_STATS = false để ẩn cấp và tiền.
-- Mặc định đọc LocalPlayer.Data hoặc leaderstats. "--" là chưa có dữ liệu.
-- Có thể đặt _G.CONFIG.READ_STAT = function(player,key) ... return number end
-- key = "Level", "Beli", "Fragments". Không gửi dữ liệu tới dịch vụ bên ngoài.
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
local hiddenCount=0
local updateMapLabel
local function restore(obj, record)
    if obj[record.key]==1 then obj[record.key]=record.old end
end
local function release(obj)
    local record=hidden[obj]
    if not record then return end
    hidden[obj]=nil
    hiddenCount=math.max(0,hiddenCount-1)
    pcall(restore,obj,record)
end
releaseMap=function()
    for obj in pairs(hidden) do release(obj) end
    hiddenCount=0
    if updateMapLabel then updateMapLabel() end
end
local function mask(obj,key)
    local old=obj[key]
    if type(old)~="number" or old>=1 then return false end
    obj[key]=1
    if obj[key]~=1 then return false end
    hidden[obj]={key=key,old=old}
    hiddenCount=hiddenCount+1
    return true
end
local function hide(obj)
    local record=hidden[obj]
    if record then
        if obj[record.key]==1 then return end
        -- Camera/streaming may overwrite the local mask. Preserve the newer
        -- value on restore, and use local Transparency if the modifier changed.
        local old=record.key
        release(obj)
        if obj.Transparency>=1 then return end
        if old=="LocalTransparencyModifier" and mask(obj,"Transparency") then return end
    end
    if obj.Transparency>=1 then return end
    local ok,changed=pcall(mask,obj,"LocalTransparencyModifier")
    if not ok or not changed then pcall(mask,obj,"Transparency") end
end
local function scenery(obj)
    local node=obj.Parent
    while node and node~=Workspace do
        if skip[node.Name] or node==LocalPlayer.Character or node:IsA("Tool") or
            node:IsA("Accessory") or node:IsA("Camera") or node:IsA("WorldModel") or
            node:FindFirstChildOfClass("Humanoid") or node:FindFirstChildOfClass("AnimationController")
            or node.Name=="_WorldOrigin" or node.Name=="Effects" or node.Name=="VFX" then return false end
        node=node.Parent
    end
    return node==Workspace
end
local function fixed(obj)
    if obj.Anchored then return true end
    local root=obj.AssemblyRootPart
    return root~=nil and root.Anchored
end
local function optimize(obj)
    local class = obj.ClassName
    if effects[class] then
        if FIX_LAG and obj.Enabled then obj.Enabled = false end
    elseif mapHidden and (class=="Decal" or class=="Texture") then
        local p=obj.Parent
        if p and p:IsA("BasePart") and fixed(p) and scenery(p) then hide(obj) end
    elseif class ~= "Terrain" and obj:IsA("BasePart") and fixed(obj) and scenery(obj) then
        if mapHidden then hide(obj) end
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
        if alive then release(obj) end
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
    if alive and updateMapLabel then updateMapLabel() end
end
listen(Workspace.DescendantAdded,function(obj)
    if (mapHidden and (obj.ClassName=="Texture" or obj.ClassName=="Decal")) or (FIX_LAG and effects[obj.ClassName]) or ((FIX_LAG or mapHidden) and obj:IsA("BasePart")) then
        pcall(optimize,obj)
    end
end)
listen(Workspace.DescendantRemoving,function(obj)
    release(obj)
end)
if FIX_LAG or mapHidden then task.spawn(scan, Workspace) end

-- The world scan still has no range limit. Only this extra pass is local.
local radius=math.min(250,math.max(0,tonumber(cfg("NEAR_RADIUS",140)) or 140))
local nearBusy,nextNear=false,0
local function recheckPart(part)
    if part.ClassName=="Terrain" then return false end
    if not fixed(part) or not scenery(part) then
        release(part)
        return false
    end
    hide(part)
    local record=hidden[part]
    return record~=nil and part[record.key]==1
end
local function checkNearby()
    if not mapHidden or radius==0 or nearBusy or os.clock()<nextNear then return end
    local char=LocalPlayer.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if not root then session.nearby=nil return end
    local version=scanVersion
    nearBusy=true
    nextNear=os.clock()+4
    task.spawn(function()
        local ok,value=pcall(function()
            local parts=Workspace:GetPartBoundsInRadius(root.Position,radius)
            local count=0
            for i,part in ipairs(parts) do
                if not alive or not mapHidden or version~=scanVersion or char~=LocalPlayer.Character then return end
                local safe,wasHidden=pcall(recheckPart,part)
                if safe and wasHidden then count=count+1 end
                if i%80==0 then task.wait() end
            end
            return count
        end)
        nearBusy=false
        if alive and mapHidden and version==scanVersion then
            session.nearby=ok and value or nil
            updateMapLabel()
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
-- Only visible Roblox inventory entries. Do not read unrelated overlays or shops.
local seenInBag={}
local function normalized(text)
    return (text:gsub("<[^>]+>",""):gsub("%s+"," "):match("^%s*(.-)%s*$")):lower()
end
local bagNames={}
for i=1,5 do
    for _,name in ipairs(targets[i]) do bagNames[normalized(name)]=i end
end
for i,aliases in ipairs({
    {"Thần Diệt Quyền","Thần diệt quyền"},
    {"Song Kiếm Nhật Bị Nguyền","Song Kiếm Nhật bị nguyền","Song Kiếm Bị Nguyền","Song Kiếm Nhật Bị Nguyền Rủa"},
    {"Mũ Valkyrie","Mũ Chiến Binh Valkyrie"},
    {"Đàn Guitar Linh Hồn","Guitar Linh Hồn","Đàn Guitar Đầu Lâu"},
    {"Mảnh Gương","Mảnh Vỡ Gương"}
}) do
    for _,name in ipairs(aliases) do bagNames[normalized(name)]=i end
end
-- Read only the inventory for the current player. One request in flight,
-- no retries on a hanging call, no external endpoint or account identifier.
local inventoryEnabled=cfg("READ_INVENTORY",true) and game.GameId==994732206
local inventory,invBusy,invStart,nextRead,invAt={},false,0,0,0
local invStatus=inventoryEnabled and "Chờ kho" or "Kho cục bộ"
local function fetchOwnInventory()
    local storage=game:GetService("ReplicatedStorage")
    local remotes=storage:FindFirstChild("Remotes")
    local reader=remotes and remotes:FindFirstChild("CommF_")
    if not reader or not reader:IsA("RemoteFunction") then return nil,"Kho chưa sẵn sàng" end
    local entries=reader:InvokeServer("getInventory")
    if type(entries)~="table" then return nil,"Kho không phản hồi" end
    local matches,total={},0
    for _,item in pairs(entries) do
        if type(item)=="table" and type(item.Name)=="string" then
            total=total+1
            local index=bagNames[normalized(item.Name)]
            if index and item.Owned~=false and item.Unlocked~=false then
                local amount=item.Count
                if amount==nil then amount=item.Amount end
                if (amount==nil and index~=5) or (tonumber(amount) or 0)>0 then
                    matches[index]=true
                end
            end
        end
    end
    if total==0 then return nil,"Kho trống hoặc chưa đọc được" end
    return matches,"Kho: "..total.." dòng"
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
        nextRead=os.clock()+((ok and found) and 30 or 45)
    end)
end
local function inspectBag()
    local pg=LocalPlayer:FindFirstChild("PlayerGui")
    local main=pg and pg:FindFirstChild("Main")
    if not main or (main:IsA("ScreenGui") and not main.Enabled) then return end
    local root=main:FindFirstChild("Inventory") or main:FindFirstChild("InventoryFrame") or main:FindFirstChild("Inventory",true)
    if not root then return end
    local ancestor=root
    while ancestor and ancestor~=main do
        if ancestor:IsA("GuiObject") and not ancestor.Visible then return end
        ancestor=ancestor.Parent
    end
    local stack={root}
    local n=0
    while #stack>0 and n<3000 do
        n=n+1
        local obj=table.remove(stack)
        if not obj:IsA("GuiObject") or obj.Visible then
            local item
            if obj:IsA("TextLabel") or obj:IsA("TextButton") then
                item=bagNames[normalized(obj.ContentText or "")] or bagNames[normalized(obj.Text or "")]
            elseif obj:IsA("ImageButton") or obj:IsA("Frame") then
                item=bagNames[normalized(obj.Name)]
            end
            if item then seenInBag[item]=os.clock() end
            for _,child in ipairs(obj:GetChildren()) do stack[#stack+1]=child end
        end
    end
end
local function progressCount()
    requestInventory()
    pcall(inspectBag)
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
        local positive,negative,source=false,false,""
        for _,root in ipairs(roots) do
            for _,key in ipairs(keys) do
                local found=check(root,key,i==6)
                if found==true then
                    positive=true
                    source=root==LocalPlayer.Character and " [Đeo]" or root.Name=="Backpack" and " [Ba lô]" or " [Dữ liệu]"
                elseif found==false then negative=true end
            end
        end
        if inventory[i] and os.clock()-invAt<40 then
            positive,source=true," [Kho]"
        elseif not positive and not negative and seenInBag[i] and os.clock()-seenInBag[i]<30 then
            positive,source=true," [Túi]"
        end
        local state="?"
        if positive and not negative then state="OK" yes=yes+1
        elseif negative and not positive then state="NO"
        else unknown=unknown+1 end
        results[i]=state.."  "..keys[1]..(state=="OK" and source or "")
    end
    session.inventoryStatus=invStatus
    results[7]=invStatus
    results[8]=mapHidden and ("Ẩn gần: "..tostring(session.nearby or "?").." | R="..radius) or "Map đang hiện"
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
local map=button(-160,90)
local list=button(-220,55)
list.Text="6 mục"
local detail=Instance.new("TextLabel")
detail.Size=UDim2.new(0,238,0,152)
detail.Position=UDim2.new(1,-244,0,40)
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
    nextNear,session.nearby=0,nil
    refresh()
    scanVersion=scanVersion+1
    if mapHidden then task.spawn(scan,Workspace,scanVersion) else releaseMap() end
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
        checkNearby()
        updateMapLabel()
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
