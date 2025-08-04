SWEP.PrintName = "Prop Hunt Disguiser"
SWEP.Author = "snortthisperc"
SWEP.Instructions = "Right click: Open menu | E: Lock/Unlock | Left click: Rotate | R: Reset form"
SWEP.Category = "Fun"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/weapons/c_crowbar.mdl"
SWEP.WorldModel = "models/weapons/w_crowbar.mdl"
SWEP.UseHands = true

function SWEP:Initialize()
    self:SetHoldType("normal")
end

function SWEP:PrimaryAttack()
    -- Rotate prop
    if SERVER then
        local owner = self:GetOwner()
        if IsValid(owner) and PropHunt.TransformedPlayers[owner] then
            -- Rotate by 90 degrees
            local newRotation = (PropHunt.TransformedPlayers[owner].propRotation + 90) % 360
            PropHunt.TransformedPlayers[owner].propRotation = newRotation
            
            -- Update render angles immediately
            owner:SetRenderAngles(Angle(0, newRotation, 0))
        end
    end
    
    self:SetNextPrimaryFire(CurTime() + 0.5)
end

function SWEP:SecondaryAttack()
    if CLIENT then
        PropHunt.OpenMenu()
    end
    self:SetNextSecondaryFire(CurTime() + 0.5)
end

function SWEP:Reload()
    -- Reset transformation on R key
    if SERVER then
        PropHunt.ResetPlayer(self:GetOwner())
    end
    self:SetNextPrimaryFire(CurTime() + 1)
end

function SWEP:Think()
    -- Handle R key for reset
    local owner = self:GetOwner()
    if IsValid(owner) and owner:KeyPressed(IN_RELOAD) then
        self:Reload()
    end
    
    -- Handle E key for lock/unlock
    if SERVER and IsValid(owner) and owner:KeyPressed(IN_USE) then
        if PropHunt.TransformedPlayers[owner] then
            if PropHunt.LockedPlayers[owner] then
                -- Unlock player
                owner:SetMoveType(MOVETYPE_WALK)
                PropHunt.LockedPlayers[owner] = nil
                
                -- Set to ghost mode
                owner:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
                owner:SetColor(Color(255, 255, 255, 180))
                owner:SetRenderMode(RENDERMODE_TRANSALPHA)
                
                -- Notify client
                net.Start("PropHunt_UpdateLockState")
                net.WriteBool(false)
                net.Send(owner)
            else
                -- Lock player
                owner:SetMoveType(MOVETYPE_NONE)
                PropHunt.LockedPlayers[owner] = true
                
                -- Set to solid mode
                owner:SetCollisionGroup(COLLISION_GROUP_INTERACTIVE)
                owner:SetColor(Color(255, 255, 255, 255))
                owner:SetRenderMode(RENDERMODE_NORMAL)
                
                -- Notify client
                net.Start("PropHunt_UpdateLockState")
                net.WriteBool(true)
                net.Send(owner)
            end
        end
    end
end

function SWEP:CanPrimaryAttack()
    return true
end

function SWEP:CanSecondaryAttack()
    return true
end

function SWEP:OnRemove()
    if SERVER and IsValid(self:GetOwner()) then
        PropHunt.ResetPlayer(self:GetOwner())
    end
    
    -- Force cleanup cursor on weapon removal
    if CLIENT then
        PropHunt.CloseMenu()
    end
end

function SWEP:Holster()
    if SERVER and IsValid(self:GetOwner()) then
        PropHunt.ResetPlayer(self:GetOwner())
    end
    
    -- Force cleanup cursor on holster
    if CLIENT then
        PropHunt.CloseMenu()
    end
    
    return true
end

function SWEP:DrawHUD()
    if CLIENT then
        local x, y = ScrW() / 2, ScrH() - 80
        
        -- Clean HUD
        draw.RoundedBox(4, x - 200, y - 10, 400, 30, Color(0, 0, 0, 150))
        surface.SetDrawColor(0, 255, 255, 100)
        surface.DrawOutlinedRect(x - 200, y - 10, 400, 30, 1)
        
        draw.SimpleText("Right Click: Menu | E: Lock/Unlock | Left Click: Rotate | R: Reset", 
            "PropHunt_Text", x, y + 5, Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

-- Hide weapon when player is transformed
function SWEP:DrawWorldModel()
    local owner = self:GetOwner()
    if IsValid(owner) and PropHunt and PropHunt.TransformedPlayers and PropHunt.TransformedPlayers[owner] then
        return false
    end
    
    self:DrawModel()
end
