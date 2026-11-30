-- Custom combat slot and player vitals HUD.
-- The default Roblox backpack is hidden so the combat item has a clean icon-only slot.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local TOOL_NAME = "Combate"
local attackRequest = ReplicatedStorage:WaitForChild("CombatAttackRequest")
local defenseRequest = ReplicatedStorage:WaitForChild("CombatDefenseRequest")

task.spawn(function()
    for _ = 1, 12 do
        local ok = pcall(function()
            StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
        end)
        if ok then
            break
        end
        task.wait(0.25)
    end
end)

local playerGui = player:WaitForChild("PlayerGui")
local previous = playerGui:FindFirstChild("CombatHUD")
if previous then
    previous:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "CombatHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 15
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function rounded(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = instance
    return corner
end

local function makeBar(parent, name, y, title, accent)
    local holder = Instance.new("Frame")
    holder.Name = name
    holder.Position = UDim2.fromOffset(18, y)
    holder.Size = UDim2.fromOffset(226, 43)
    holder.BackgroundColor3 = Color3.fromRGB(13, 18, 28)
    holder.BackgroundTransparency = 0.12
    holder.BorderSizePixel = 0
    holder.Parent = parent
    rounded(holder, 9)

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Name = "Title"
    titleLabel.Position = UDim2.fromOffset(10, 4)
    titleLabel.Size = UDim2.fromOffset(140, 15)
    titleLabel.BackgroundTransparency = 1
    titleLabel.Font = Enum.Font.GothamBold
    titleLabel.Text = title
    titleLabel.TextColor3 = Color3.fromRGB(225, 232, 244)
    titleLabel.TextSize = 11
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = holder

    local valueLabel = Instance.new("TextLabel")
    valueLabel.Name = "Value"
    valueLabel.AnchorPoint = Vector2.new(1, 0)
    valueLabel.Position = UDim2.new(1, -10, 0, 4)
    valueLabel.Size = UDim2.fromOffset(64, 15)
    valueLabel.BackgroundTransparency = 1
    valueLabel.Font = Enum.Font.GothamBold
    valueLabel.Text = "100 / 100"
    valueLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
    valueLabel.TextSize = 10
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Parent = holder

    local track = Instance.new("Frame")
    track.Name = "Track"
    track.Position = UDim2.fromOffset(10, 24)
    track.Size = UDim2.new(1, -20, 0, 9)
    track.BackgroundColor3 = Color3.fromRGB(43, 49, 62)
    track.BorderSizePixel = 0
    track.Parent = holder
    rounded(track, 5)

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = accent
    fill.BorderSizePixel = 0
    fill.Parent = track
    rounded(fill, 5)

    return {holder = holder, fill = fill, value = valueLabel}
end

local healthBar = makeBar(gui, "HealthBar", 18, "VIDA", Color3.fromRGB(239, 82, 91))
local staminaBar = makeBar(gui, "StaminaBar", 68, "ENERGIA", Color3.fromRGB(83, 205, 157))

-- The item symbol is drawn from native GUI shapes, not an external image asset.
local slot = Instance.new("TextButton")
slot.Name = "CombatItemSlot"
slot.AnchorPoint = Vector2.new(0.5, 1)
slot.Position = UDim2.new(0.5, 0, 1, -22)
slot.Size = UDim2.fromOffset(68, 68)
slot.BackgroundColor3 = Color3.fromRGB(20, 27, 40)
slot.BackgroundTransparency = 0.04
slot.BorderSizePixel = 0
slot.AutoButtonColor = false
slot.Text = ""
slot.Parent = gui
rounded(slot, 15)

local slotStroke = Instance.new("UIStroke")
slotStroke.Color = Color3.fromRGB(105, 174, 255)
slotStroke.Thickness = 2
slotStroke.Transparency = 0.12
slotStroke.Parent = slot

local iconCanvas = Instance.new("Frame")
iconCanvas.Name = "FistIcon"
iconCanvas.AnchorPoint = Vector2.new(0.5, 0.5)
iconCanvas.Position = UDim2.fromScale(0.5, 0.47)
iconCanvas.Size = UDim2.fromOffset(42, 42)
iconCanvas.BackgroundTransparency = 1
iconCanvas.Parent = slot

local function iconPart(name, position, size, rotation, color, radius)
    local part = Instance.new("Frame")
    part.Name = name
    part.Position = position
    part.Size = size
    part.Rotation = rotation or 0
    part.BackgroundColor3 = color or Color3.fromRGB(235, 241, 250)
    part.BorderSizePixel = 0
    part.Parent = iconCanvas
    rounded(part, radius or 4)
    return part
end

local fistColor = Color3.fromRGB(236, 242, 252)
iconPart("Palm", UDim2.fromOffset(8, 15), UDim2.fromOffset(27, 19), -8, fistColor, 6)
iconPart("Knuckle1", UDim2.fromOffset(8, 9), UDim2.fromOffset(8, 12), -12, fistColor, 4)
iconPart("Knuckle2", UDim2.fromOffset(16, 6), UDim2.fromOffset(8, 13), -4, fistColor, 4)
iconPart("Knuckle3", UDim2.fromOffset(24, 7), UDim2.fromOffset(8, 12), 5, fistColor, 4)
iconPart("Thumb", UDim2.fromOffset(1, 19), UDim2.fromOffset(13, 8), 34, Color3.fromRGB(192, 211, 239), 4)
iconPart("Wrist", UDim2.fromOffset(15, 31), UDim2.fromOffset(16, 8), -8, Color3.fromRGB(192, 211, 239), 3)

local slotHint = Instance.new("TextLabel")
slotHint.Name = "SlotHint"
slotHint.AnchorPoint = Vector2.new(0.5, 1)
slotHint.Position = UDim2.new(0.5, 0, 1, -4)
slotHint.Size = UDim2.new(1, -4, 0, 13)
slotHint.BackgroundTransparency = 1
slotHint.Font = Enum.Font.GothamBold
slotHint.Text = "1"
slotHint.TextColor3 = Color3.fromRGB(199, 213, 235)
slotHint.TextSize = 10
slotHint.Parent = slot

local function findCombatTool()
    local character = player.Character
    if character then
        local equipped = character:FindFirstChild(TOOL_NAME)
        if equipped and equipped:IsA("Tool") then
            return equipped, true
        end
    end
    local backpack = player:FindFirstChildOfClass("Backpack")
    local stored = backpack and backpack:FindFirstChild(TOOL_NAME)
    if stored and stored:IsA("Tool") then
        return stored, false
    end
    return nil, false
end

local function refreshSlot()
    local tool, equipped = findCombatTool()
    slot.Visible = tool ~= nil
    slotStroke.Color = equipped and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(105, 174, 255)
    slot.BackgroundColor3 = equipped and Color3.fromRGB(24, 57, 48) or Color3.fromRGB(20, 27, 40)
end

slot.Activated:Connect(function()
    local tool, equipped = findCombatTool()
    if not tool then
        return
    end
    if equipped then
        attackRequest:FireServer()
    else
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid:EquipTool(tool)
        end
    end
    task.defer(refreshSlot)
end)

-- Mobile guard control: hold to defend, release to lower the guard.
if UserInputService.TouchEnabled then
    local guardButton = Instance.new("TextButton")
    guardButton.Name = "GuardButton"
    guardButton.AnchorPoint = Vector2.new(1, 1)
    guardButton.Position = UDim2.new(0.5, -48, 1, -26)
    guardButton.Size = UDim2.fromOffset(58, 58)
    guardButton.BackgroundColor3 = Color3.fromRGB(24, 31, 46)
    guardButton.BackgroundTransparency = 0.06
    guardButton.BorderSizePixel = 0
    guardButton.Text = ""
    guardButton.AutoButtonColor = false
    guardButton.Parent = gui
    rounded(guardButton, 16)

    local guardStroke = Instance.new("UIStroke")
    guardStroke.Color = Color3.fromRGB(112, 174, 255)
    guardStroke.Thickness = 2
    guardStroke.Parent = guardButton

    local shield = Instance.new("Frame")
    shield.AnchorPoint = Vector2.new(0.5, 0.5)
    shield.Position = UDim2.fromScale(0.5, 0.48)
    shield.Size = UDim2.fromOffset(25, 29)
    shield.BackgroundColor3 = Color3.fromRGB(225, 237, 255)
    shield.BorderSizePixel = 0
    shield.Parent = guardButton
    rounded(shield, 7)

    local shieldMark = Instance.new("Frame")
    shieldMark.AnchorPoint = Vector2.new(0.5, 0.5)
    shieldMark.Position = UDim2.fromScale(0.5, 0.5)
    shieldMark.Size = UDim2.fromOffset(5, 16)
    shieldMark.BackgroundColor3 = Color3.fromRGB(55, 84, 125)
    shieldMark.BorderSizePixel = 0
    shieldMark.Parent = shield
    rounded(shieldMark, 2)

    local guarding = false
    local function setGuard(enabled)
        if guarding == enabled then return end
        guarding = enabled
        defenseRequest:FireServer(enabled)
        guardStroke.Color = enabled and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(112, 174, 255)
        guardButton.BackgroundColor3 = enabled and Color3.fromRGB(27, 65, 53) or Color3.fromRGB(24, 31, 46)
    end
    guardButton.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            setGuard(true)
        end
    end)
    guardButton.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            setGuard(false)
        end
    end)
    guardButton.Activated:Connect(function()
        -- Activated is intentionally inert: defense is hold-to-block.
    end)
end

local function updateHealth()
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local current = humanoid and humanoid.Health or 0
    local maximum = humanoid and humanoid.MaxHealth or 100
    local ratio = maximum > 0 and math.clamp(current / maximum, 0, 1) or 0
    healthBar.fill.Size = UDim2.fromScale(ratio, 1)
    healthBar.value.Text = string.format("%d / %d", math.floor(current + 0.5), math.floor(maximum + 0.5))
end

local function updateStamina()
    local current = player:GetAttribute("Stamina")
    local maximum = player:GetAttribute("MaxStamina")
    if typeof(current) ~= "number" then current = 100 end
    if typeof(maximum) ~= "number" or maximum <= 0 then maximum = 100 end
    local ratio = math.clamp(current / maximum, 0, 1)
    staminaBar.fill.Size = UDim2.fromScale(ratio, 1)
    staminaBar.value.Text = string.format("%d / %d", math.floor(current + 0.5), math.floor(maximum + 0.5))
end

local healthConnection
local function watchCharacter(character)
    if healthConnection then
        healthConnection:Disconnect()
        healthConnection = nil
    end
    local humanoid = character:WaitForChild("Humanoid", 10)
    if humanoid then
        healthConnection = humanoid.HealthChanged:Connect(updateHealth)
    end
    updateHealth()
    refreshSlot()
end

player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
    updateHealth()
    refreshSlot()
end)
player:GetAttributeChangedSignal("Stamina"):Connect(updateStamina)
player:GetAttributeChangedSignal("MaxStamina"):Connect(updateStamina)

local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(refreshSlot)
backpack.ChildRemoved:Connect(refreshSlot)
RunService.RenderStepped:Connect(function()
    updateStamina()
    refreshSlot()
end)

if player.Character then
    watchCharacter(player.Character)
end
updateStamina()
updateHealth()
refreshSlot()
