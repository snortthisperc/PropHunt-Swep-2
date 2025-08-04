-- Client-side Prop Hunt functionality
PropHunt = PropHunt or {}
PropHunt.Props = PropHunt.Props or {}
PropHunt.IsLocked = false
PropHunt.MenuOpen = false
PropHunt.MenuInstance = nil

PropHunt.CurrentPropModel = nil

-- Create custom fonts
surface.CreateFont("PropHunt_Title", {
    font = "Montserrat",
    size = 32,
    weight = 800,
    antialias = true,
    shadow = true
})

surface.CreateFont("PropHunt_Button", {
    font = "Montserrat",
    size = 18,
    weight = 600,
    antialias = true
})

surface.CreateFont("PropHunt_Text", {
    font = "Montserrat",
    size = 16,
    weight = 500,
    antialias = true
})

-- Colors
local COLORS = {
    BACKGROUND = Color(0, 0, 0, 230),
    PANEL_BG = Color(15, 15, 15, 255),
    PANEL_HOVER = Color(25, 25, 25, 255),
    ACCENT = Color(0, 200, 255),
    ACCENT_DARK = Color(0, 150, 200),
    TEXT = Color(255, 255, 255),
    TEXT_DARK = Color(200, 200, 200),
    BORDER = Color(40, 40, 40)
}

-- Main panel
local PANEL = {}

function PANEL:Init()
    -- Panel setup - left side of screen
    local panelWidth = 400
    local panelHeight = ScrH() - 100
    
    self:SetSize(panelWidth, panelHeight)
    self:SetPos(-panelWidth, 50) -- Start off-screen for animation
    self:SetTitle("")
    self:SetDraggable(false)
    self:ShowCloseButton(false)
    self:SetDeleteOnClose(false)
    
    -- Main background with gradient
    self.Paint = function(_, w, h)
        -- Black background
        draw.RoundedBox(0, 0, 0, w, h, COLORS.BACKGROUND)
        
        -- Gradient overlay
        local gradientHeight = 200
        for i = 0, gradientHeight do
            local alpha = 50 * (1 - i/gradientHeight)
            surface.SetDrawColor(COLORS.ACCENT.r, COLORS.ACCENT.g, COLORS.ACCENT.b, alpha)
            surface.DrawLine(0, i, w, i)
            surface.DrawLine(0, h-i, w, h-i)
        end
        
        -- Border
        surface.SetDrawColor(COLORS.BORDER)
        surface.DrawOutlinedRect(0, 0, w, h, 1)
        
        -- Accent line
        surface.SetDrawColor(COLORS.ACCENT)
        surface.DrawRect(0, 0, 3, h)
    end
    
    -- Header
    self.Header = vgui.Create("DPanel", self)
    self.Header:Dock(TOP)
    self.Header:SetHeight(70)
    self.Header.Paint = function(_, w, h)
        -- Header background
        draw.RoundedBox(0, 0, 0, w, h, COLORS.PANEL_BG)
        
        -- Bottom border
        surface.SetDrawColor(COLORS.ACCENT)
        surface.DrawRect(0, h-1, w, 1)
        
        -- Title with glow effect
        local time = CurTime()
        local glowIntensity = math.abs(math.sin(time)) * 50
        
        draw.SimpleText("PROP DISGUISER", "PropHunt_Title", 20, h/2, Color(
            COLORS.ACCENT.r,
            COLORS.ACCENT.g,
            COLORS.ACCENT.b,
            255 + glowIntensity
        ), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        
        -- Subtle animated accent
        surface.SetDrawColor(COLORS.ACCENT.r, COLORS.ACCENT.g, COLORS.ACCENT.b, 20 + glowIntensity)
        surface.DrawRect(0, h-3, w * (0.5 + math.sin(time * 0.5) * 0.5), 3)
    end
    
    -- Close button
    self.CloseBtn = vgui.Create("DButton", self.Header)
    self.CloseBtn:SetSize(40, 40)
    self.CloseBtn:SetPos(self:GetWide() - 50, 15)
    self.CloseBtn:SetText("✕")
    self.CloseBtn:SetFont("PropHunt_Title")
    self.CloseBtn:SetTextColor(COLORS.TEXT)
    self.CloseBtn.Paint = function(btn, w, h)
        local btnColor = btn:IsHovered() and Color(200, 60, 60, 200) or Color(60, 60, 60, 100)
        draw.RoundedBox(4, 0, 0, w, h, btnColor)
        
        if btn:IsHovered() then
            surface.SetDrawColor(255, 100, 100, 50)
            surface.DrawOutlinedRect(0, 0, w, h, 2)
        end
    end
    self.CloseBtn.DoClick = function()
        self:CloseMenu()
    end
    
    -- Scroll panel for props
    self.ScrollPanel = vgui.Create("DScrollPanel", self)
    self.ScrollPanel:Dock(FILL)
    self.ScrollPanel:DockMargin(10, 10, 10, 10)
    
    -- Custom scrollbar
    local scrollbar = self.ScrollPanel:GetVBar()
    scrollbar:SetWide(6)
    scrollbar:SetHideButtons(true)
    scrollbar.Paint = function() end
    scrollbar.btnGrip.Paint = function(_, w, h)
        draw.RoundedBox(3, 0, 0, w, h, COLORS.ACCENT)
    end
    
    -- Admin panel (if admin)
    if LocalPlayer():IsAdmin() then
        self.AdminPanel = vgui.Create("DPanel", self)
        self.AdminPanel:Dock(BOTTOM)
        self.AdminPanel:SetHeight(70)
        self.AdminPanel:DockMargin(10, 0, 10, 10)
        self.AdminPanel.Paint = function(_, w, h)
            draw.RoundedBox(6, 0, 0, w, h, COLORS.PANEL_BG)
            
            -- Border
            surface.SetDrawColor(COLORS.BORDER)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            
            -- Title
            draw.SimpleText("ADMIN: ADD PROP", "PropHunt_Button", 10, 10, COLORS.ACCENT)
        end
        
        -- Model input
        self.ModelInput = vgui.Create("DTextEntry", self.AdminPanel)
        self.ModelInput:SetPos(10, 35)
        self.ModelInput:SetSize(self:GetWide() - 110, 25)
        self.ModelInput:SetFont("PropHunt_Text")
        self.ModelInput:SetPlaceholderText("models/props/...")
        self.ModelInput.Paint = function(pnl, w, h)
            draw.RoundedBox(4, 0, 0, w, h, COLORS.PANEL_HOVER)
            surface.SetDrawColor(COLORS.BORDER)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            pnl:DrawTextEntryText(COLORS.TEXT, COLORS.ACCENT, COLORS.TEXT)
            
            if pnl:GetValue() == "" and not pnl:HasFocus() then
                draw.SimpleText(pnl:GetPlaceholderText(), pnl:GetFont(), 5, h/2, COLORS.TEXT_DARK, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        end
        
        -- Add button
        self.AddBtn = vgui.Create("DButton", self.AdminPanel)
        self.AddBtn:SetPos(self:GetWide() - 90, 35)
        self.AddBtn:SetSize(70, 25)
        self.AddBtn:SetText("ADD")
        self.AddBtn:SetFont("PropHunt_Button")
        self.AddBtn:SetTextColor(COLORS.TEXT)
        self.AddBtn.Paint = function(btn, w, h)
            local btnColor = btn:IsHovered() and COLORS.ACCENT or COLORS.ACCENT_DARK
            draw.RoundedBox(4, 0, 0, w, h, btnColor)
            
            if btn:IsHovered() then
                surface.SetDrawColor(COLORS.TEXT)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
            end
        end
        self.AddBtn.DoClick = function()
            local model = self.ModelInput:GetValue()
            if model ~= "" then
                net.Start("PropHunt_AddProp")
                net.WriteString(model)
                net.SendToServer()
                self.ModelInput:SetValue("")
                
                timer.Simple(0.2, function()
                    if IsValid(self) then
                        self:RequestProps()
                    end
                end)
                
                surface.PlaySound("buttons/button14.wav")
            end
        end
    end
    
    -- Request props from server
    self:RequestProps()
    
    -- Register this as the active menu instance
    PropHunt.MenuInstance = self
end

function PANEL:RequestProps()
    net.Start("PropHunt_RequestProps")
    net.SendToServer()
end

function PANEL:PopulateProps()
    -- Clear existing items
    for k, v in pairs(self.ScrollPanel:GetChildren()) do
        if v.PropButton then
            v:Remove()
        end
    end
    
    -- Create buttons for each prop
    local yPos = 0
    local buttonHeight = 80
    local buttonWidth = self:GetWide() - 40
    
    for i, propModel in ipairs(PropHunt.Props) do
        -- Get prop name
        local propName = string.GetFileFromFilename(propModel) or "Unknown"
        propName = string.gsub(propName, ".mdl", "")
        
        -- Create button panel
        local panel = vgui.Create("DPanel", self.ScrollPanel)
        panel.PropButton = true
        panel:SetPos(10, yPos)
        panel:SetSize(buttonWidth, buttonHeight)
        panel.Paint = function(self, w, h)
            local bgColor = self:IsHovered() and COLORS.PANEL_HOVER or COLORS.PANEL_BG
            draw.RoundedBox(6, 0, 0, w, h, bgColor)
            
            -- Draw prop name
            draw.SimpleText(propName, "PropHunt_Text", 80, h/2, COLORS.TEXT, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            
            -- Border
            surface.SetDrawColor(COLORS.BORDER)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            
            -- Hover effect
            if self:IsHovered() then
                surface.SetDrawColor(COLORS.ACCENT)
                surface.DrawOutlinedRect(0, 0, w, h, 2)
                
                -- Glow effect
                local glowSize = 2
                surface.SetDrawColor(COLORS.ACCENT.r, COLORS.ACCENT.g, COLORS.ACCENT.b, 30)
                surface.DrawOutlinedRect(-glowSize, -glowSize, w + glowSize*2, h + glowSize*2, glowSize)
            end
        end
        
        -- Add model icon
        local iconSize = 60
        local icon = vgui.Create("SpawnIcon", panel)
        icon:SetPos(10, 10)
        icon:SetSize(iconSize, iconSize)
        icon:SetModel(propModel)
        icon:SetTooltip(false)
        
        -- Disable default SpawnIcon behavior
        icon.DoClick = function() end
        icon.OpenMenu = function() end
        
        -- Make the whole panel clickable
        panel:SetMouseInputEnabled(true)
        panel.OnMousePressed = function()
            net.Start("PropHunt_TransformPlayer")
            net.WriteInt(i, 16)
            net.SendToServer()
            self:CloseMenu()
            surface.PlaySound("ui/buttonclick.wav")
        end
        
        yPos = yPos + buttonHeight + 5
    end
end

function PANEL:OpenMenu()
    self:MakePopup()
    self:MoveTo(0, 50, 0.3, 0, 1)
    PropHunt.MenuOpen = true
    gui.EnableScreenClicker(true)
    surface.PlaySound("ui/buttonclick.wav")
end

function PANEL:CloseMenu()
    self:MoveTo(-self:GetWide(), 50, 0.3, 0, 1, function()
        -- Clean up cursor
        self:SetMouseInputEnabled(false)
        self:SetKeyboardInputEnabled(false)
        gui.EnableScreenClicker(false)
        PropHunt.MenuOpen = false
        
        -- Remove panel after animation
        if IsValid(self) then
            self:Remove()
        end
        
        -- Clear the menu instance reference
        if PropHunt.MenuInstance == self then
            PropHunt.MenuInstance = nil
        end
    end)
    
    -- Immediately disable input
    self:SetMouseInputEnabled(false)
    self:SetKeyboardInputEnabled(false)
    gui.EnableScreenClicker(false)
    PropHunt.MenuOpen = false
    surface.PlaySound("ui/buttonclickrelease.wav")
end

function PANEL:OnKeyCodePressed(key)
    if key == KEY_ESCAPE then
        self:CloseMenu()
        return true
    end
end

function PANEL:OnRemove()
    -- Ensure menu state is cleaned up if panel is removed
    PropHunt.MenuOpen = false
    gui.EnableScreenClicker(false)
    
    -- Clear the menu instance reference
    if PropHunt.MenuInstance == self then
        PropHunt.MenuInstance = nil
    end
end

vgui.Register("PropHuntMenu", PANEL, "DFrame")

-- Menu management with protection against multiple menus
function PropHunt.OpenMenu()
    PropHunt.CloseMenu()
    
    timer.Simple(0.1, function()
        -- Create new menu only if no menu exists
        if not IsValid(PropHunt.MenuInstance) and not PropHunt.MenuOpen then
            local newMenu = vgui.Create("PropHuntMenu")
            newMenu:OpenMenu()
        end
    end)
end

function PropHunt.CloseMenu()
    if IsValid(PropHunt.MenuInstance) then
        PropHunt.MenuInstance:CloseMenu()
    end
    
    PropHunt.MenuOpen = false
    gui.EnableScreenClicker(false)
    
    for _, panel in pairs(vgui.GetWorldPanel():GetChildren()) do
        if panel:GetClassName() == "PropHuntMenu" then
            panel:Remove()
        end
    end
end

net.Receive("PropHunt_SendProps", function()
    PropHunt.Props = net.ReadTable()
    
    if IsValid(PropHunt.MenuInstance) then
        PropHunt.MenuInstance:PopulateProps()
    end
end)

-- Receive prop model for HUD display
net.Receive("PropHunt_SetPropEntity", function()
    PropHunt.CurrentPropModel = net.ReadString()
end)

-- Reset prop info
net.Receive("PropHunt_ResetPropEntity", function()
    PropHunt.CurrentPropModel = nil
    PropHunt.IsLocked = false
end)

-- Receive lock state update
net.Receive("PropHunt_UpdateLockState", function()
    PropHunt.IsLocked = net.ReadBool()
end)

-- Draw HUD indicator when transformed
hook.Add("HUDPaint", "PropHunt_TransformIndicator", function()
    if PropHunt.CurrentPropModel then
        local text = string.GetFileFromFilename(PropHunt.CurrentPropModel or "")
        text = string.gsub(text, ".mdl", "")
        
        local statusText = PropHunt.IsLocked and "LOCKED" or "UNLOCKED (Ghost Mode)"
        local statusColor = PropHunt.IsLocked and Color(255, 100, 100) or Color(100, 255, 100)
        
        local x, y = ScrW() / 2, ScrH() - 50
        
        -- Background
        draw.RoundedBox(4, x - 200, y - 30, 400, 60, Color(0, 0, 0, 150))
        surface.SetDrawColor(0, 255, 255, 100)
        surface.DrawOutlinedRect(x - 200, y - 30, 400, 60, 1)
        
        -- Text
        draw.SimpleText("You are disguised as: " .. text, "PropHunt_Text", x, y - 10, Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(statusText, "PropHunt_Text", x, y + 10, statusColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end)

hook.Add("OnGamemodeLoaded", "PropHunt_GamemodeCleanup", function()
    PropHunt.CloseMenu()
end)

hook.Add("ShutDown", "PropHunt_Shutdown", function()
    PropHunt.CloseMenu()
end)

hook.Add("Think", "PropHunt_CursorSafety", function()
    if not PropHunt.MenuOpen and gui.IsGameUIVisible() then
        gui.EnableScreenClicker(false)
    end
    
    if PropHunt.MenuOpen and not IsValid(PropHunt.MenuInstance) then
        PropHunt.CloseMenu()
    end
end)

hook.Add("CalcView", "PropHunt_FirstPersonView", function(ply, pos, angles, fov)
    if PropHunt.CurrentPropModel and LocalPlayer():GetModel() == PropHunt.CurrentPropModel then
        -- Create a custom view that shows the prop in first person
        local view = {
            origin = pos,
            angles = angles,
            fov = fov,
            drawviewer = true -- This makes the player model visible in first person
        }
        
        return view
    end
end)

-- Override player rotation on client
hook.Add("CreateMove", "PropHunt_FixClientRotation", function(cmd)
    local ply = LocalPlayer()
    if ply:GetNWBool("PropHunt_DisableRotation", false) then
        -- Allow looking around but don't change the model's rotation
        cmd:SetViewAngles(cmd:GetViewAngles())
        return true
    end
end)

concommand.Add("prophunt_fixmenu", function()
    PropHunt.CloseMenu()
    chat.AddText(Color(0, 255, 255), "Prop Hunt menu has been force-closed.")
end)
