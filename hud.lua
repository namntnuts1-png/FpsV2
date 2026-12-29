-- InfoHUD 1.5.2 | UGPhone | thay thế hud.lua, không chạy song song bản cũ.
-- Lọc hình ảnh ở máy chạy HUD, gồm hiệu ứng của người khác trong Workspace.
-- Hoạt ảnh chỉ giảm trên nhân vật của mình. Không đổi hitbox hay điều khiển.
-- HIDE_EFFECTS=true ẩn hiệu ứng riêng, kể cả khi Hiện map. Đặt false để giữ hiệu ứng.
-- HIDE_ANIMATIONS=true giảm chuyển động nhân vật khi ẩn hiệu ứng.
-- Nếu chiêu cần tư thế gốc, đặt HIDE_ANIMATIONS=false rồi nạp lại HUD.
-- Ẩn tin chỉ ẩn thanh dưới. Số sát thương do game quản lý.
-- Giữ hoa nhiệm vụ, vật phẩm có dấu hiệu tương tác và hiệu ứng gắn với chúng.
-- Chỉ khôi phục giá trị do HUD đã đổi, không ép hiển thị hoa chưa xuất hiện.
-- Đọc RealKid (Account Progress) hoặc Lucious (Roadmap) mỗi 5 giây, kể cả khi ẩn.
-- ? = không đủ bằng chứng. CHỜ = đợi lần xác nhận thứ hai ở cùng menu, LV >= 2800.
-- Nếu cần chẩn đoán, xem _G.UGAF_InfoHUD.kaitun và _G.UGAF_InfoHUD.readStatus.
-- Giữ DISABLE_3D=false để thấy quái. HIDE_MAP=false để bắt đầu với map hiện. SHOW_INFO=false để bắt đầu với thanh dưới ẩn.
-- NEAR_RADIUS=140 (stud), đặt 0 để bỏ lượt kiểm tra bổ sung quanh nhân vật.
-- SHOW_ACCOUNT = false để ẩn tên. SHOW_STATS = false để ẩn cấp và tiền.
-- Mặc định đọc LocalPlayer.Data hoặc leaderstats. "--" là chưa có dữ liệu.
-- Có thể đặt _G.CONFIG.READ_STAT = function(player,key) ... return number end
-- key = "Level", "Beli", "Fragments". Không gửi dữ liệu tới dịch vụ bên ngoài.
-- Khi đổi từ bản cũ, mở lại game một lần để xóa tác vụ cũ.
-- Mặc định giới hạn 10 FPS, đổi _G.CONFIG.FPS_LIMIT trước khi chạy nếu cần.
-- Dừng HUD và các tác vụ của bản này bằng _G.UGAF_InfoHUD.stop().
-- Dừng không khôi phục vật liệu/ánh sáng. Mở lại game để khôi phục.
-- Để AutoFarm đọc màn hình, hãy bật Hiện tin.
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
local session, connections = {version="1.5.2"}, {}
local alive = true
local gui
local releaseMap,releaseEffects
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
    if releaseEffects then releaseEffects() end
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
local hideEffects=cfg("HIDE_EFFECTS",true)==true
local hideAnimations=hideEffects and cfg("HIDE_ANIMATIONS",true)==true
session.effectsHidden,session.animationsReduced=hideEffects,hideAnimations
local radius=math.min(250,math.max(0,tonumber(cfg("NEAR_RADIUS",140)) or 140))
local effects = {ParticleEmitter=true, Trail=true, Beam=true, Smoke=true,
    Fire=true, Sparkles=true, PointLight=true, SpotLight=true, SurfaceLight=true,
    ColorCorrectionEffect=true, BloomEffect=true, BlurEffect=true,
    DepthOfFieldEffect=true, SunRaysEffect=true, Highlight=true, Explosion=true, ForceField=true}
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
-- Áp dụng cho cả tên đối tượng và tên của các nhóm chứa nó.
-- Không dựa vào màu, vị trí hay độ trong suốt để suy ra hoa đang có trong game.
local questNames={
    flower=true,flowers=true,flower1=true,flower2=true,flower3=true,
    redflower=true,blueflower=true,yellowflower=true,
    flowerred=true,flowerblue=true,floweryellow=true,
    questitem=true,questitems=true,questobject=true,questobjects=true,
    pickups=true,collectibles=true
}
local function questName(key)
    if questNames[key] then return true end
    if key:find("flower",1,true) or key:find("quest",1,true) then
        return questNames[(key:gsub("[%s_%-%.]",""))]==true
    end
    return false
end
-- Không gắn sự kiện riêng lên hàng nghìn khối địa hình.
local interactive={}
local markers={ProximityPrompt=true,ClickDetector=true,TouchTransmitter=true}
local function keepItem(obj,key)
    return interactive[obj] or questName(key or obj.Name:lower())
end
local function itemBranch(obj)
    while obj and obj~=Workspace and obj~=Lighting do
        if keepItem(obj) then return true end
        obj=obj.Parent
    end
    return false
end
-- Tay cầm của Tool đang trang bị cũng có TouchInterest. Chỉ bỏ qua
-- dấu chạm trên cơ thể/trang bị đang mang, vẫn giữ prompt và vật nhặt.
local function wornPart(part)
    local node=part.Parent
    while node and node~=Workspace do
        if keepItem(node) then return false end
        if node==LocalPlayer.Character or (node.ClassName=="Model"
            and node:FindFirstChildOfClass("Humanoid")) then return true end
        if node.ClassName~="Accessory" and node.ClassName~="Tool" and node.ClassName~="Folder"
            and node.ClassName~="Model" then break end
        node=node.Parent
    end
    return false
end
local function actor(node,key)
    if node==LocalPlayer.Character or protected[key] then return true end
    local class=node.ClassName
    if class=="Tool" or class=="Accessory" or class=="Camera" or class=="WorldModel" then return true end
    if class=="Model" then
        return node:FindFirstChildOfClass("Humanoid") or node:FindFirstChild("HumanoidRootPart")
            or node:FindFirstChildOfClass("AnimationController")
    end
    return false
end
-- Tách hiệu ứng khỏi danh sách phục hồi map. Chỉ ẩn hình khối trong nhóm FX
-- đã nhận diện, bỏ qua thân người, vũ khí, đầu mối tương tác và vùng đánh.
local fxRoots={effects=true,effect=true,fx=true,vfx=true,particles=true,
    visualeffects=true,skilleffects=true,skillfx=true,combateffects=true,
    attackeffects=true,swordeffects=true,meleeeffects=true,meleeffects=true,fruiteffects=true,
    aurafx=true,aura=true,hakieffects=true,slashfx=true,impactfx=true,
    swordslash=true,windslash=true,slash=true,shockwave=true,impactwave=true,
    muzzleflash=true,lightningfx=true,explosionfx=true,afterimage=true,
    attackfx=true,combatfx=true,fruitfx=true,swordfx=true,meleefx=true,weaponfx=true,
    weaponeffects=true,skillvfx=true,attackvfx=true,combatvfx=true,hitfx=true,
    hiteffects=true,slasheffect=true,slasheffects=true,swordtrail=true,
    impacteffects=true,shockwavefx=true,lightningbolt=true,lightningeffects=true,
    dashfx=true,slashwave=true,energywave=true,energyblast=true,fireblast=true,
    firetrail=true,magiceffects=true,hakifx=true}
-- Chỉ nhận tên nhóm cụ thể, kể cả biến thể "Sword Slash_02", "Skill VFX".
-- Không khớp tùy ý từ "fire" hoặc "skill" trong tên người, vũ khí và NPC.
local function namedFX(key)
    if fxRoots[key] then return true end
    if #key>64 or not key:find("[%s%._%-%d]") then return false end
    local compact=key:gsub("[%s%._%-]",""):gsub("%d+$","")
    return fxRoots[compact]
end
-- Phân loại một lần trên mỗi đường dẫn, dùng chung cho map và FX.
local function classifyPart(part)
    local key=part.Name:lower()
    if key=="handle" or key=="humanoidrootpart" or protected[key]
        or key:find("hitbox",1,true) or key:find("hurtbox",1,true)
        or keepItem(part,key) then return false,false end
    local node,named,fx=part.Parent,false,namedFX(key)
    while node and node~=Workspace do
        local name=node.Name:lower()
        if keepItem(node,name) then return false,false end
        if not fx then
            if actor(node,name) then return false,false end
            fx=namedFX(name)
            if not named and sceneryRoots[name] then named=true end
        end
        node=node.Parent
    end
    if node~=Workspace then return false,false end
    if fx then return false,true end
    if named or part.Anchored then return true,false end
    local root=part.AssemblyRootPart
    return root~=nil and root.Anchored,false
end
local function fxPart(part)
    local _,isFX=classifyPart(part)
    return isFX
end
local fxList,fxRecords,fxIndex={},{},1
-- Giới hạn số kết nối. Ưu tiên hiệu ứng mới và hiệu ứng tái sử dụng.
local watched,watchIndex={},0
local toggles={ParticleEmitter=true,Trail=true,Beam=true,Fire=true,Smoke=true,
    Sparkles=true,Highlight=true,PointLight=true,SpotLight=true,SurfaceLight=true}
local function unwatch(rec)
    if rec.link then
        rec.link:Disconnect()
        watched[rec.slot]=nil
        rec.slot,rec.link=nil,nil
    end
end
local blank=hideEffects and NumberSequence.new(1)
local function unmaskFX(obj)
    local rec=fxRecords[obj]
    if not rec then return end
    unwatch(rec)
    local last=fxList[#fxList]
    fxList[rec.pos]=last
    fxRecords[last].pos=rec.pos
    fxList[#fxList]=nil
    fxRecords[obj]=nil
    if rec.old~=nil then pcall(restore,obj,rec) end
    if rec.particles then pcall(restore,obj,rec.particles) end
end
local function applyFX(obj,rec)
    local current=obj[rec.key]
    if current~=rec.target and type(current)==type(rec.target) then
        rec.old=current
        obj[rec.key]=rec.target
        return true
    end
    return false
end
local function maskFX(obj,key,target,part)
    if not hideEffects or itemBranch(obj)
        or (obj.ClassName=="Highlight" and obj.Adornee and itemBranch(obj.Adornee)) then
        unmaskFX(obj)
        return
    end
    local rec=fxRecords[obj]
    local first=not rec
    if first then
        rec={key=key,target=target,pos=#fxList+1,part=part}
        fxRecords[obj]=rec
        fxList[rec.pos]=obj
    end
    local changed=applyFX(obj,rec)
    local class=obj.ClassName
    if (first or changed) and (class=="ParticleEmitter" or class=="Trail") then
        pcall(function() obj:Clear() end)
    end
    -- Một số chiêu dùng Emit() trực tiếp dù Enabled đã tắt.
    if class=="ParticleEmitter" or class=="Beam" or class=="Trail" then
        if obj.Transparency~=blank then
            rec.particles={key="Transparency",old=obj.Transparency,target=blank}
            obj.Transparency=blank
        end
    end
end
local function watchFX(obj,rec)
    if rec.link or not toggles[obj.ClassName] or not obj.GetPropertyChangedSignal then return end
    local signal=obj:GetPropertyChangedSignal("Enabled")
    local function suppress()
        rec.queued=nil
        if not alive or fxRecords[obj]~=rec or not rec.link or not obj.Enabled then return end
        rec.lastFlip=os.clock()
        pcall(maskFX,obj,"Enabled",false)
    end
    local link=signal:Connect(function()
        if not alive or rec.queued or fxRecords[obj]~=rec or not rec.link or not obj.Enabled then return end
        -- Gộp các lần bật liên tiếp thay vì ghi lại theo từng khung hình.
        local waitFor=rec.lastFlip and .08-(os.clock()-rec.lastFlip) or 0
        if waitFor>0 then
            rec.queued=true
            task.delay(waitFor,suppress)
        else
            suppress()
        end
    end)
    watchIndex=watchIndex%64+1
    if watched[watchIndex] then unwatch(watched[watchIndex]) end
    rec.slot,rec.link=watchIndex,link
    watched[watchIndex]=rec
end
local function verifyFX(obj)
    local rec=fxRecords[obj]
    if not rec then return end
    if not obj.Parent or (rec.part and (not fxPart(rec.part)
        or (rec.part~=obj and obj.Parent~=rec.part))) then
        unmaskFX(obj)
        return
    end
    local reactivated=rec.key=="Enabled" and obj.Enabled
    maskFX(obj,rec.key,rec.target,rec.part)
    if reactivated and fxRecords[obj]==rec then watchFX(obj,rec) end
end
local function refreshFX()
    for _=1,math.min(64,#fxList) do
        if fxIndex>#fxList then fxIndex=1 end
        local obj=fxList[fxIndex]
        if not obj then break end
        fxIndex=fxIndex+1
        pcall(verifyFX,obj)
    end
end

-- Chỉ giảm trọng số pha tư thế của chính người chơi. Không dừng track,
-- đổi tốc độ, sửa khớp hoặc ngắt các mốc thời gian mà kỹ năng có thể dùng.
local animator,playedLink
local weights={}
local quietWeight=0.0001
local function quietTrack(track)
    local w=track.WeightTarget
    if not track.IsPlaying or w<=0 then weights[track]=nil return end
    if w>quietWeight+0.000001 then
        weights[track]=w
        track:AdjustWeight(quietWeight,0)
    end
end
local function restoreWeight(track,w)
    if track.IsPlaying and math.abs(track.WeightTarget-quietWeight)<0.000001 then
        track:AdjustWeight(w,0.1)
    end
end
local function detachAnimator()
    if playedLink then playedLink:Disconnect() playedLink=nil end
    animator=nil
    for track,w in pairs(weights) do pcall(restoreWeight,track,w) end
    weights={}
end
local function refreshAnimations()
    if not hideAnimations then return end
    local char=LocalPlayer.Character
    local human=char and char:FindFirstChildOfClass("Humanoid")
    local current=human and human:FindFirstChildOfClass("Animator")
    if current~=animator then
        detachAnimator()
        animator=current
        if current then
            playedLink=current.AnimationPlayed:Connect(function(track)
                if alive and animator==current then pcall(quietTrack,track) end
            end)
        end
    end
    if not current then return end
    for track in pairs(weights) do
        if not track.IsPlaying then weights[track]=nil end
    end
    for _,track in ipairs(current:GetPlayingAnimationTracks()) do
        pcall(quietTrack,track)
    end
end
releaseEffects=function()
    detachAnimator()
    while #fxList>0 do unmaskFX(fxList[#fxList]) end
end

-- Vật thể CanQuery=false không có trong truy vấn bán kính. Duyệt luân phiên
-- cả nhóm này và các bề mặt đã tải, không mở kết nối cho từng vật thể.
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
-- Nếu dấu hiệu tương tác được tải sau hình ảnh, nhả phần đã ẩn.
local function registerInteraction(marker)
    local node=marker.Parent
    while node and node:IsA("Attachment") do node=node.Parent end
    if node and node:IsA("Model") then node=node.PrimaryPart end
    if not node or interactive[node] or not node:IsA("BasePart") or node.ClassName=="Terrain" then return end
    if marker.ClassName=="TouchTransmitter" and wornPart(node) then return end
    interactive[node]=true
    forget(node)
    unmaskFX(node)
    if not mapHidden and not hideEffects then return end
    for _,child in ipairs(node:GetDescendants()) do
        unmaskFX(child)
        if hidden[child] or slots[child] or positions[child] then forget(child) end
    end
end
local function optimize(obj,refreshOnly,added)
    local class=obj.ClassName
    if markers[class] then
        registerInteraction(obj)
    elseif class=="Terrain" then
        if mapHidden then track(obj) hide(obj,"WaterTransparency",1) end
    elseif class=="Clouds" then
        if mapHidden then track(obj) hide(obj,"Enabled",false) end
    elseif effects[class] then
        if hideEffects then
            local visible=class=="Explosion" or class=="ForceField"
            maskFX(obj,visible and "Visible" or "Enabled",false)
            local rec=fxRecords[obj]
            if rec and not rec.link and toggles[class] and (added
                or (obj.FindFirstAncestorOfClass and obj:FindFirstAncestorOfClass("Tool"))) then
                watchFX(obj,rec)
            end
        end
    elseif class=="Decal" or class=="Texture" or class=="SurfaceGui" then
        if keepItem(obj) then forget(obj) unmaskFX(obj) return end
        local part=obj.Parent
        local scene,isFX=false,false
        if part and part:IsA("BasePart") and part.ClassName~="Terrain" then
            scene,isFX=classifyPart(part)
        end
        if isFX then
            forget(obj)
            if hideEffects and class~="SurfaceGui" then
                maskFX(obj,"LocalTransparencyModifier",1,part)
            end
            return
        end
        unmaskFX(obj)
        if not mapHidden then return end
        if scene then
            track(obj)
            if class=="SurfaceGui" then hide(obj,"Enabled",false) else hide(obj) end
        else
            forget(obj)
        end
    elseif obj:IsA("BasePart") then
        local scene,isFX=classifyPart(obj)
        if isFX then
            forget(obj)
            if hideEffects then maskFX(obj,"LocalTransparencyModifier",1,obj) end
            return false
        end
        unmaskFX(obj)
        if not mapHidden and not FIX_LAG then return false end
        if not scene then forget(obj) return false end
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
    if hideEffects and effects[obj.ClassName] then pcall(optimize,obj) end
end)
if Lighting.ChildRemoved then listen(Lighting.ChildRemoved,unmaskFX) end
listen(Workspace.DescendantAdded,function(obj)
    local class=obj.ClassName
    if (hideEffects and effects[class]) or (mapHidden and (class=="SurfaceGui" or class=="Terrain" or class=="Clouds"))
        or ((mapHidden or hideEffects) and (class=="Texture" or class=="Decal"))
        or ((FIX_LAG or mapHidden or hideEffects) and (markers[class] or obj:IsA("BasePart"))) then
        pcall(optimize,obj,false,true)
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
listen(Workspace.DescendantRemoving,function(obj)
    interactive[obj]=nil
    unmaskFX(obj)
    forget(obj)
end)
if FIX_LAG or mapHidden or hideEffects then startScan() end

-- Lượt gần độc lập với lượt quét toàn cảnh. Ưu tiên vùng người chơi vừa đến.
local nearBusy,nextNear=false,0
local lastNearPos,lastNearTime
local moveThreshold=math.min(24,radius*.3)
local function checkNearby()
    if not mapHidden or radius==0 or nearBusy or os.clock()<nextNear then return end
    local char=LocalPlayer.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    if not root then session.nearby,session.nearErrors=nil,nil return end
    local now,pos=os.clock(),root.Position
    -- Tại chỗ vẫn nhận DescendantAdded ngay. Duyệt lại vùng sau 16 giây,
    -- hoặc trở lại nhịp 4 giây khi di chuyển khỏi vị trí đã kiểm tra.
    if lastNearPos and session.nearby and now-lastNearTime<16
        and (lastNearPos==pos or (pos-lastNearPos).Magnitude<moveThreshold) then
        nextNear=now+2
        return
    end
    lastNearPos,lastNearTime=pos,now
    local version=scanVersion
    nearBusy=true
    nextNear=now+4
    task.spawn(function()
        local ok,value,errors=pcall(function()
            local parts=Workspace:GetPartBoundsInRadius(pos,radius)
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
    if record and obj[record.key]==record.target then
        -- Kiểm tra cả vật được đổi tên hoặc chuyển vào nhóm nhiệm vụ sau khi tải.
        if itemBranch(obj) then forget(obj) end
        return
    end
    if not record and obj:IsA("BasePart") and obj.ClassName~="Terrain" and obj.Transparency>=1 then return end
    optimize(obj,true)
end
local function refreshExtras()
    while alive do
        if hideEffects then refreshFX() end
        if hideAnimations then pcall(refreshAnimations) end
        if mapHidden then
            if not session.nearby and not nearBusy then checkNearby() end
            -- Chừa thời gian cho game. Không duyệt cả map mỗi khung hình.
            local since=os.clock()
            for i=1,math.min(128,#surfaces) do
                if surfaceIndex>#surfaces then surfaceIndex=1 end
                local obj=surfaces[surfaceIndex]
                if not obj then break end
                surfaceIndex=surfaceIndex+1
                pcall(verifySurface,obj)
                if i%16==0 and os.clock()-since>.001 then break end
            end
            for i=1,math.min(48,#extras) do
                if cursor>#extras then cursor=1 end
                local obj=extras[cursor]
                if not obj then break end
                cursor=cursor+1
                if not obj.Parent then
                    forget(obj)
                elseif hidden[obj] and obj.ClassName~="SurfaceGui" and obj.ClassName~="Decal"
                    and obj.ClassName~="Texture" then
                    pcall(verifySurface,obj)
                else
                    pcall(optimize,obj,true)
                end
                if i%8==0 and os.clock()-since>.0015 then break end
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

-- Chỉ đọc nhãn của bảng tiến độ. Không bấm, mở hay thay đổi menu Kaitun.
local pollKaitun
do
    local itemId={
        godhuman=1, curseddualkatana=2, cdk=2, valkyriehelm=3,
        skullguitar=4, soulguitar=4, mirrorfractal=5, pulllever=6, pulllerver=6
    }
    local sections={accountprogress="RealKid",roadmap="Lucious"}
    local boundaries={
        milestones=true, topweapons=true, accountstats=true, accountoverview=true,
        inventoryitems=true, tasks=true, settings=true, config=true, configuration=true,
        targets=true, goals=true
    }
    local brands={
        realkidhub="RealKid", realkidhubkaitun="RealKid",
        luciouskaitun1max="Lucious"
    }

    -- Lập bảng tra một lần cho cả hai hướng "READY GodHuman" và "GodHuman READY".
    local words={"ready","done","locked"}
    local paired={}
    for alias,id in pairs(itemId) do
        for _,word in ipairs(words) do
            local pair={id=id,state=word}
            paired[word..alias]=pair
            paired[alias..word]=pair
        end
    end
    local function classify(node)
        local raw=node.Text
        if not raw or #raw==0 or #raw>512 then return end
        if raw:find("<",1,true) then raw=raw:gsub("<[^>]->","") end
        local n=raw:match("^%s*([0-6])%s*/%s*6%s*$")
        if n then return {total=tonumber(n)} end
        local s=raw:lower():gsub("[^a-z0-9]","")
        if brands[s] then return {brand=brands[s]} end
        if sections[s] then return {section=sections[s]} end
        if boundaries[s] then return {boundary=true} end
        if itemId[s] then return {id=itemId[s]} end
        if s=="ready" or s=="done" or s=="locked" then return {state=s} end
        local pair=paired[s]
        if pair then return {id=pair.id,state=pair.state} end
    end

    local function contains(parent,node)
        return parent==node or node:IsDescendantOf(parent)
    end
    local function shown(node)
        while node do
            if node:IsA("ScreenGui") and not node.Enabled then return false end
            if node:IsA("GuiObject") and not node.Visible then return false end
            node=node.Parent
        end
        return true
    end

    -- Tìm vùng nhỏ nhất chứa tiêu đề và đủ 6 tên. Không lấy nhãn ở bảng khác.
    local function region(menu)
        local parent=menu.heading
        while parent do
            local rows,states,totals={},{},{}
            local count=0
            for _,entry in ipairs(menu.entries) do
                if contains(parent,entry.node) then
                    if entry.boundary or (entry.section and entry.node~=menu.heading) then
                        return nil,"mixed-sections"
                    end
                    if entry.id then
                        if rows[entry.id] then return nil,"duplicate-item" end
                        rows[entry.id]=entry
                        count=count+1
                    elseif entry.state then
                        states[#states+1]=entry
                    elseif entry.total then
                        totals[#totals+1]=entry.total
                    end
                end
            end
            if count==6 then return {root=parent,rows=rows,states=states,totals=totals} end
            if parent==menu.screen then break end
            parent=parent.Parent
        end
        return nil,"missing-item"
    end

    -- Tên và trạng thái có thể là hai TextLabel cùng thẻ. Không ghép theo thứ tự
    -- GetDescendants hoặc tọa độ, kể cả khi menu bị ẩn và kích thước bằng 0.
    local function cardState(area,row)
        local parent,value=row.node,row.state
        while parent do
            for _,other in ipairs(area.rows) do
                if other~=row and contains(parent,other.node) then return value end
            end
            for _,entry in ipairs(area.states) do
                if contains(parent,entry.node) then
                    if value and value~=entry.state then return nil end
                    value=entry.state
                end
            end
            if parent==area.root then break end
            parent=parent.Parent
        end
        return value
    end
    local function readCards(menu,positive)
        local area,reason=region(menu)
        if not area then return nil,reason end
        local count=0
        for i=1,6 do
            local state=cardState(area,area.rows[i])
            if state==positive then count=count+1
            elseif state~="locked" then return nil,"unknown-state-"..i end
        end
        for _,total in ipairs(area.totals) do
            if total~=count then return nil,"total-mismatch" end
        end
        return count,"ok"
    end
    local function readRealKid(menu)
        -- ACCOUNT PROGRESS: READY GodHuman / LOCKED GodHuman.
        return readCards(menu,"ready")
    end
    local function readLucious(menu)
        -- Roadmap: DONE / LOCKED. Không tính Sea 2, Sea 3 hay màu của Milestones.
        return readCards(menu,"done")
    end

    -- Mỗi lượt đọc tạo danh sách mới để nhận menu tải chậm, bị hủy hoặc đổi hub.
    -- Không quét Workspace hay giữ tham chiếu tới hàng nghìn đối tượng giữa 2 lượt.
    local superseded=setmetatable({},{__mode="k"})
    local function discover()
        local roots,visited,screens,menus={},{},{},{}
        local function add(root)
            if root and not roots[root] then roots[root]=true end
        end
        add(gui.Parent)
        add(LocalPlayer:FindFirstChildOfClass("PlayerGui"))
        pcall(function() add(game:GetService("CoreGui")) end)
        pcall(function() if type(gethui)=="function" then add(gethui()) end end)

        local function indexNode(node,branch)
            local cls=node.ClassName
            if cls~="TextLabel" and cls~="TextButton" then return end
            if visited[node] then return end
            local entry=classify(node)
            if not entry then return end
            visited[node]=true
            local screen=node:FindFirstAncestorOfClass("ScreenGui") or branch
            if screen==gui then return end
            local entries=screens[screen]
            if not entries then entries={} screens[screen]=entries end
            entry.node=node
            entries[#entries+1]=entry
        end
        local function collect(branch)
            if branch==gui or roots[branch] or branch.Name=="RobloxGui" then return end
            indexNode(branch,branch)
            for _,node in ipairs(branch:GetDescendants()) do indexNode(node,branch) end
        end
        for root in pairs(roots) do
            local ok,children=pcall(function() return root:GetChildren() end)
            if ok then
                for _,branch in ipairs(children) do pcall(collect,branch) end
            end
        end
        for screen,entries in pairs(screens) do
            local found={}
            for _,entry in ipairs(entries) do
                if entry.brand then found[entry.brand]=true end
            end
            for _,entry in ipairs(entries) do
                if entry.section and found[entry.section] then
                    menus[#menus+1]={kind=entry.section,heading=entry.node,screen=screen,
                        entries=entries,visible=shown(entry.node)}
                end
            end
        end
        -- Khi đổi hub mà bảng cũ vẫn còn ẩn, không dùng lại bảng đó nếu
        -- bảng mới biến mất. Chỉ nhận lại bảng cũ sau khi thấy nó hiện lên.
        local active
        for _,menu in ipairs(menus) do
            if menu.visible then
                if active then return nil,"ambiguous" end
                active=menu
            end
        end
        if active then
            for _,menu in ipairs(menus) do
                superseded[menu.heading]=menu~=active or nil
            end
            return active
        end
        for _,menu in ipairs(menus) do
            if not superseded[menu.heading] then
                if active then return nil,"ambiguous" end
                active=menu
            end
        end
        return active,#menus==0 and "no-menu" or "ambiguous"
    end
    pollKaitun=function()
        local menu,reason=discover()
        if not menu then return nil,nil,nil,reason end
        local reader=menu.kind=="RealKid" and readRealKid or readLucious
        local count,status=reader(menu)
        return count,menu.kind,menu.heading,status
    end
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
local versionLabel=Instance.new("TextLabel")
versionLabel.Name="Version"
versionLabel.Size=UDim2.new(0,48,0,28)
versionLabel.Position=UDim2.new(1,-213,0,7)
versionLabel.BackgroundColor3=rgb(17,32,51)
versionLabel.BackgroundTransparency=.2
versionLabel.BorderSizePixel=0
versionLabel.Font=Enum.Font.GothamBold
versionLabel.TextColor3=rgb(185,211,234)
versionLabel.TextSize=12
versionLabel.Text=session.version
versionLabel.Active=false
versionLabel.ZIndex=1010
versionLabel.Parent=gui
round(versionLabel,.25)
updateMapLabel=function()
    session.hiddenCount=hiddenCount
    local caption=mapHidden and ("Hiện map "..hiddenCount) or "Ẩn map"
    if map.Text~=caption then map.Text=caption end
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
    -- Nếu tắt map giữa lượt quét, tiếp tục duyệt hiệu ứng bằng lượt đang có.
    if mapHidden or not hideEffects then
        scanVersion=scanVersion+1
        session.scanning=false
    end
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
-- Vòng cập nhật tiền/cấp chạy riêng, không được tính là lượt xác nhận Kaitun.
local previousSample
local function resetSample(reason)
    previousSample=nil
    session.eligible=false
    session.progress=nil
    session.unknown=6
    session.kaitun=nil
    session.readStatus=reason
end
resetSample("waiting")
local function updateStats(poll)
    local level=stat("Level")
    local playerName=LocalPlayer.Name
    if not alive then return end
    if nameLine then write(nameLine,"Name: "..playerName) end
    if valueLine then write(levelLine,"LV "..level) end
    local now=os.clock()
    if previousSample and (previousSample.level~=level or previousSample.player~=LocalPlayer
        or previousSample.name~=playerName or not previousSample.heading.Parent
        or now-previousSample.time>8) then
        resetSample("changed")
    end
    if poll then
        local ok,count,kind,heading,status=pcall(pollKaitun)
        if not alive then return end
        if not ok then
            resetSample("read-error")
        else
            local last=previousSample
            resetSample(status)
            session.kaitun=kind
            if count~=nil then
                session.progress=count
                session.unknown=0
                if count==6 and (tonumber(level) or 0)>=2800 and playerName~=""
                    and Players.LocalPlayer==LocalPlayer then
                    session.eligible=last~=nil and last.kind==kind and last.heading==heading
                        and now-last.time>=4.9 and now-last.time<=8
                    previousSample={time=now,kind=kind,heading=heading,player=LocalPlayer,
                        name=playerName,level=level}
                end
            end
        end
    end
    if valueLine then
        local count,qualified=session.progress,session.eligible
        local accent=qualified and rgb(93,248,183)
            or (count~=nil and tonumber(level)) and rgb(255,202,112) or rgb(177,197,225)
        rail.BackgroundColor3=accent
        readyLine.TextColor3=accent
        readyLine.BackgroundColor3=qualified and rgb(9,71,59)
            or (count~=nil and tonumber(level)) and rgb(75,48,23) or rgb(34,49,72)
        local pending=previousSample and not qualified
        write(readyLine,pending and "CHỜ" or count~=nil and (count.."/6") or "?")
        if not poll then
            local beli,frag=stat("Beli"),stat("Fragments")
            if not alive then return end
            write(valueLine,"BELI  "..beli)
            write(fragLine,"F  "..frag)
        end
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
        updateStats(false)
        task.wait(2)
    end
    if alive then stop(false) end
end)

-- Không dùng trạng thái từ lần chạy trước hoặc đọc bù lúc menu chưa sẵn sàng.
task.spawn(function()
    while alive and gui.Parent do
        updateStats(true)
        task.wait(5)
    end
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
                local text="FPS: " .. fps .. (capProblem and "!" or "")
                if fpsLabel.Text==text then
                    frames,last=0,t
                    return
                end
                fpsLabel.Text=text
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
