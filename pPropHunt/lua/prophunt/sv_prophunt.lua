-- Server-side Prop Hunt functionality
PropHunt = PropHunt or {}
PropHunt.Props = PropHunt.Props or {}
PropHunt.TransformedPlayers = PropHunt.TransformedPlayers or {}
PropHunt.LockedPlayers = PropHunt.LockedPlayers or {}

-- Helper function to disable player rotation
local function DisablePlayerRotation(ply, disable)
    if IsValid(ply) then
        ply:SetNWBool("PropHunt_DisableRotation", disable)
    end
end

-- Default props (using only standard GMod models)
local defaultProps = {
    "models/props_c17/oildrum001.mdl",
    "models/props_junk/watermelon01.mdl",
    "models/props_c17/chair_office01a.mdl",
    "models/props_c17/FurnitureTable001a.mdl",
    "models/props_junk/TrafficCone001a.mdl",
    "models/props_c17/FurnitureBathtub001a.mdl",
    "models/props_c17/FurnitureCouch001a.mdl",
    "models/props_c17/woodbarrel001.mdl"
}

-- Initialize default props if none exist
if table.IsEmpty(PropHunt.Props) then
    PropHunt.Props = table.Copy(defaultProps)
end

-- Send prop list to client
net.Receive("PropHunt_RequestProps", function(len, ply)
    net.Start("PropHunt_SendProps")
    net.WriteTable(PropHunt.Props)
    net.Send(ply)
end)

-- Add new prop (admin only)
net.Receive("PropHunt_AddProp", function(len, ply)
    if not ply:IsAdmin() then return end
    
    local propModel = net.ReadString()
    if propModel and propModel ~= "" then
        -- Check if model exists
        if util.IsValidModel(propModel) then
            table.insert(PropHunt.Props, propModel)
        end
    end
end)

-- Cache for model bounds
PropHunt.ModelBounds = PropHunt.ModelBounds or {}

-- Function to get model bounds
local function GetModelBounds(model)
    -- Check cache first
    if PropHunt.ModelBounds[model] then
        return PropHunt.ModelBounds[model].mins, PropHunt.ModelBounds[model].maxs
    end
    
    -- Create temporary entity to get bounds
    local tempEnt = ents.Create("prop_physics")
    tempEnt:SetModel(model)
    tempEnt:Spawn()
    
    local mins, maxs = tempEnt:GetModelBounds()
    
    -- Cache the results
    if mins and maxs then
        PropHunt.ModelBounds[model] = {
            mins = mins,
            maxs = maxs
        }
    end
    
    tempEnt:Remove()
    return mins, maxs
end

-- Hide all weapons for a player
local function HidePlayerWeapons(ply)
    for _, wep in pairs(ply:GetWeapons()) do
        wep:SetNoDraw(true)
    end
end

-- Show all weapons for a player
local function ShowPlayerWeapons(ply)
    for _, wep in pairs(ply:GetWeapons()) do
        wep:SetNoDraw(false)
    end
end

-- Function to snap angle to nearest 90 degrees
local function SnapTo90Degrees(angle)
    -- Normalize angle to 0-360
    angle = angle % 360
    if angle < 0 then angle = angle + 360 end
    
    -- Find nearest 90-degree increment
    local snapped = math.floor((angle + 45) / 90) * 90
    if snapped >= 360 then snapped = snapped - 360 end
    
    return snapped
end

-- Transform player into prop
net.Receive("PropHunt_TransformPlayer", function(len, ply)
    local propIndex = net.ReadInt(16)
    local propModel = PropHunt.Props[propIndex]
    
    if not propModel then return end
    
    -- If player is already transformed, reset them first
    if PropHunt.TransformedPlayers[ply] then
        PropHunt.ResetPlayer(ply)
    end
    
    -- Store original player data
    local originalHullMin, originalHullMax = ply:GetHull()
    PropHunt.TransformedPlayers[ply] = {
        model = ply:GetModel(),
        color = ply:GetColor(),
        material = ply:GetMaterial(),
        walkSpeed = ply:GetWalkSpeed(),
        runSpeed = ply:GetRunSpeed(),
        drawViewModel = ply:DrawViewModel(),
        hullMin = originalHullMin,
        hullMax = originalHullMax
    }
    
    -- Hide the player's viewmodel and weapons
    ply:DrawViewModel(false)
    HidePlayerWeapons(ply)
    
    -- Get model bounds for positioning and collision
    local mins, maxs = GetModelBounds(propModel)
    if not mins or not maxs then
        -- Fallback if model bounds are invalid
        PropHunt.ResetPlayer(ply)
        return
    end
    
    -- Store model bounds for later use
    PropHunt.TransformedPlayers[ply].modelMins = mins
    PropHunt.TransformedPlayers[ply].modelMaxs = maxs
    
    -- Set the player's model and collision hull
    ply:SetModel(propModel)
    ply:SetHull(mins, maxs)
    ply:SetHullDuck(mins, maxs)
    
    -- Set player to ghost mode initially
    ply:SetColor(Color(255, 255, 255, 180))
    ply:SetRenderMode(RENDERMODE_TRANSALPHA)
    ply:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
    
    -- Lift player up to avoid getting stuck in ground
    local liftHeight = math.max(20, maxs.z - mins.z) -- At least 20 units or the height of the model
    ply:SetPos(ply:GetPos() + Vector(0, 0, liftHeight / 2))
    
    -- Adjust position to appear on ground
    local playerPos = ply:GetPos()
    local traceResult = util.TraceLine({
        start = playerPos + Vector(0, 0, 10), -- Start higher to avoid ground clipping
        endpos = playerPos - Vector(0, 0, 100),
        filter = ply,
        mask = MASK_SOLID_BRUSHONLY
    })
    
    if traceResult.Hit then
        local heightOffset = mins.z - 1 -- 1 unit buffer
        ply:SetPos(traceResult.HitPos - Vector(0, 0, heightOffset))
    end
    
    -- Snap rotation to nearest 90 degrees
    local snappedRotation = SnapTo90Degrees(ply:EyeAngles().y)
    PropHunt.TransformedPlayers[ply].propRotation = snappedRotation
    
    -- Set initial render angles
    ply:SetRenderAngles(Angle(0, snappedRotation, 0))
    
    -- Disable rotation with player view
    DisablePlayerRotation(ply, true)
    
    -- Send the prop model to the client for HUD display
    net.Start("PropHunt_SetPropEntity")
    net.WriteString(propModel)
    net.Send(ply)
    
    -- Notify client of initial lock state
    net.Start("PropHunt_UpdateLockState")
    net.WriteBool(false) -- Start unlocked
    net.Send(ply)
end)

-- Reset player transformation
function PropHunt.ResetPlayer(ply)
    if PropHunt.TransformedPlayers[ply] then
        local data = PropHunt.TransformedPlayers[ply]
        
        -- Restore player model and collision hull
        ply:SetModel(data.model)
        ply:SetHull(data.hullMin, data.hullMax)
        ply:SetHullDuck(data.hullMin, data.hullMax)
        
        -- Restore player properties
        ply:SetColor(data.color or Color(255, 255, 255, 255))
        ply:SetRenderMode(RENDERMODE_NORMAL)
        ply:SetMaterial(data.material or "")
        ply:SetWalkSpeed(data.walkSpeed)
        ply:SetRunSpeed(data.runSpeed)
        ply:SetMoveType(MOVETYPE_WALK)
        ply:SetCollisionGroup(COLLISION_GROUP_PLAYER)
        
        -- Re-enable normal rotation
        DisablePlayerRotation(ply, false)
        
        -- Restore weapon visibility
        ply:DrawViewModel(data.drawViewModel ~= false)
        ShowPlayerWeapons(ply)
        
        -- Notify client to remove prop info
        net.Start("PropHunt_ResetPropEntity")
        net.Send(ply)
        
        PropHunt.TransformedPlayers[ply] = nil
        PropHunt.LockedPlayers[ply] = nil
    end
end

-- Keep prop rotation fixed regardless of player's view
hook.Add("Think", "PropHunt_FixRotation", function()
    for ply, data in pairs(PropHunt.TransformedPlayers) do
        if IsValid(ply) then
            -- Force the render angles to stay at the fixed rotation
            ply:SetRenderAngles(Angle(0, data.propRotation, 0))
        end
    end
end)

-- Prevent damage from moving locked players
hook.Add("EntityTakeDamage", "PropHunt_PreventKnockback", function(target, dmginfo)
    if IsValid(target) and target:IsPlayer() and PropHunt.LockedPlayers[target] then
        -- Allow damage but prevent knockback
        dmginfo:SetDamageForce(Vector(0, 0, 0))
        return false
    end
end)

-- Reset on weapon drop/change
hook.Add("PlayerDroppedWeapon", "PropHunt_ResetOnDrop", function(ply, wep)
    if wep:GetClass() == "weapon_prophunt" then
        PropHunt.ResetPlayer(ply)
    end
end)

-- Reset on death
hook.Add("PlayerDeath", "PropHunt_ResetOnDeath", function(ply)
    PropHunt.ResetPlayer(ply)
end)

-- Reset on disconnect
hook.Add("PlayerDisconnected", "PropHunt_ResetOnDisconnect", function(ply)
    PropHunt.ResetPlayer(ply)
end)

-- Hide weapons when player switches to them
hook.Add("PlayerSwitchWeapon", "PropHunt_HideWeaponOnSwitch", function(ply, oldWeapon, newWeapon)
    if PropHunt.TransformedPlayers[ply] and IsValid(newWeapon) then
        newWeapon:SetNoDraw(true)
    end
end)

-- Console command for admins to reset all transformations
concommand.Add("prophunt_reset_all", function(ply, cmd, args)
    if IsValid(ply) and not ply:IsAdmin() then return end
    
    for p, _ in pairs(PropHunt.TransformedPlayers) do
        if IsValid(p) then
            PropHunt.ResetPlayer(p)
        end
    end
end)
