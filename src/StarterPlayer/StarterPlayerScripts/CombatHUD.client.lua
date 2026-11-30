-- Custom combat slot and player vitals HUD.
-- The default Roblox backpack is hidden so the combat item has a clean icon-only slot.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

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

-- Level and XP panel.
local progressionPanel = Instance.new("Frame")
progressionPanel.Name = "ProgressionPanel"
progressionPanel.Position = UDim2.fromOffset(18, 118)
progressionPanel.Size = UDim2.fromOffset(226, 52)
progressionPanel.BackgroundColor3 = Color3.fromRGB(13, 18, 28)
progressionPanel.BackgroundTransparency = 0.12
progressionPanel.BorderSizePixel = 0
progressionPanel.Parent = gui
rounded(progressionPanel, 9)

local levelLabel = Instance.new("TextLabel")
levelLabel.Name = "Level"
levelLabel.Position = UDim2.fromOffset(10, 5)
levelLabel.Size = UDim2.fromOffset(90, 15)
levelLabel.BackgroundTransparency = 1
levelLabel.Font = Enum.Font.GothamBold
levelLabel.Text = "NÍVEL 1"
levelLabel.TextColor3 = Color3.fromRGB(255, 222, 137)
levelLabel.TextSize = 11
levelLabel.TextXAlignment = Enum.TextXAlignment.Left
levelLabel.Parent = progressionPanel

local xpLabel = Instance.new("TextLabel")
xpLabel.Name = "Experience"
xpLabel.AnchorPoint = Vector2.new(1, 0)
xpLabel.Position = UDim2.new(1, -10, 0, 5)
xpLabel.Size = UDim2.fromOffset(112, 15)
xpLabel.BackgroundTransparency = 1
xpLabel.Font = Enum.Font.GothamBold
xpLabel.Text = "XP 0 / 35"
xpLabel.TextColor3 = Color3.fromRGB(220, 228, 241)
xpLabel.TextSize = 10
xpLabel.TextXAlignment = Enum.TextXAlignment.Right
xpLabel.Parent = progressionPanel

local xpTrack = Instance.new("Frame")
xpTrack.Position = UDim2.fromOffset(10, 29)
xpTrack.Size = UDim2.new(1, -20, 0, 10)
xpTrack.BackgroundColor3 = Color3.fromRGB(43, 49, 62)
xpTrack.BorderSizePixel = 0
xpTrack.Parent = progressionPanel
rounded(xpTrack, 5)

local xpFill = Instance.new("Frame")
xpFill.Name = "Fill"
xpFill.Size = UDim2.fromScale(0, 1)
xpFill.BackgroundColor3 = Color3.fromRGB(255, 194, 91)
xpFill.BorderSizePixel = 0
xpFill.Parent = xpTrack
rounded(xpFill, 5)

local damageBonusLabel = Instance.new("TextLabel")
damageBonusLabel.Name = "DamageBonus"
damageBonusLabel.Position = UDim2.fromOffset(10, 40)
damageBonusLabel.Size = UDim2.fromOffset(100, 10)
damageBonusLabel.BackgroundTransparency = 1
damageBonusLabel.Font = Enum.Font.GothamBold
damageBonusLabel.Text = "+0% DANO"
damageBonusLabel.TextColor3 = Color3.fromRGB(255, 194, 91)
damageBonusLabel.TextSize = 8
damageBonusLabel.TextXAlignment = Enum.TextXAlignment.Left
damageBonusLabel.Parent = progressionPanel

local levelUpBanner = Instance.new("TextLabel")
levelUpBanner.Name = "LevelUpBanner"
levelUpBanner.AnchorPoint = Vector2.new(0.5, 0)
levelUpBanner.Position = UDim2.new(0.5, 0, 0, 34)
levelUpBanner.Size = UDim2.fromOffset(280, 42)
levelUpBanner.BackgroundColor3 = Color3.fromRGB(30, 39, 54)
levelUpBanner.BackgroundTransparency = 1
levelUpBanner.Text = ""
levelUpBanner.TextTransparency = 1
levelUpBanner.Font = Enum.Font.GothamBlack
levelUpBanner.TextSize = 18
levelUpBanner.TextColor3 = Color3.fromRGB(255, 222, 137)
levelUpBanner.Visible = false
levelUpBanner.Parent = gui
rounded(levelUpBanner, 10)
local levelUpStroke = Instance.new("UIStroke")
levelUpStroke.Color = Color3.fromRGB(255, 194, 91)
levelUpStroke.Transparency = 1
levelUpStroke.Thickness = 1.5
levelUpStroke.Parent = levelUpBanner

local xpGainLabel = Instance.new("TextLabel")
xpGainLabel.Name = "ExperienceGain"
xpGainLabel.AnchorPoint = Vector2.new(0.5, 0)
xpGainLabel.Position = UDim2.new(0.5, 0, 0, 77)
xpGainLabel.Size = UDim2.fromOffset(180, 24)
xpGainLabel.BackgroundTransparency = 1
xpGainLabel.Text = ""
xpGainLabel.TextTransparency = 1
xpGainLabel.Font = Enum.Font.GothamBold
xpGainLabel.TextSize = 14
xpGainLabel.TextColor3 = Color3.fromRGB(117, 235, 180)
xpGainLabel.Parent = gui

local levelBannerToken = 0
local xpGainToken = 0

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

-- The combat slot only enters/leaves combat. Attacks are triggered by
-- clicking/tapping the game screen while the combat tool is equipped.
local function refreshSlot()
    local tool, equipped = findCombatTool()
    slot.Visible = tool ~= nil
    slotStroke.Color = equipped and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(105, 174, 255)
    slot.BackgroundColor3 = equipped and Color3.fromRGB(24, 57, 48) or Color3.fromRGB(20, 27, 40)
    slotHint.Text = equipped and "SAIR" or "ENTRAR"
end

slot.Activated:Connect(function()
    local tool, equipped = findCombatTool()
    if not tool then
        return
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        return
    end

    if equipped then
        humanoid:UnequipTools()
    else
        humanoid:EquipTool(tool)
    end
    task.delay(0.08, refreshSlot)
end)

-- Mouse click or any free screen tap attacks while combat is equipped.
-- Taps on actual interface controls (combat slot, guard, dash, jump, etc.)
-- remain reserved for those controls and do not accidentally trigger attacks.
local function isOverGuiControl(position)
    for _, object in ipairs(playerGui:GetGuiObjectsAtPosition(position.X, position.Y)) do
        local current = object
        while current and current ~= playerGui do
            -- Roblox's mobile thumbstick, jump button and other touch controls
            -- live under TouchGui. They are movement input, never attack taps.
            if current.Name == "TouchGui"
                or current:IsA("GuiButton")
                or current:IsA("TextBox") then
                return true
            end
            current = current.Parent
        end
    end
    return false
end

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
    -- CoreGui consumes the virtual thumbstick and jump control. Ignore those
    -- inputs even if their touch position is outside our custom HUD.
    if gameProcessedEvent then
        return
    end

    local isScreenClick = input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    if not isScreenClick then
        return
    end

    local tool, equipped = findCombatTool()
    if not tool or not equipped then
        return
    end

    if isOverGuiControl(input.Position) then
        return
    end

    attackRequest:FireServer()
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
        if enabled then
            local character = player.Character
            local equipped = character and character:FindFirstChild(TOOL_NAME)
            if not equipped or not equipped:IsA("Tool") then
                return
            end
        end
        if guarding == enabled then return end
        guarding = enabled
        defenseRequest:FireServer(enabled)
        guardStroke.Color = enabled and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(112, 174, 255)
        guardButton.BackgroundColor3 = enabled and Color3.fromRGB(27, 65, 53) or Color3.fromRGB(24, 31, 46)
    end

    -- A touch can end abruptly during death/respawn. Always release the local
    -- guard state so the next character can block normally.
    player.CharacterRemoving:Connect(function()
        setGuard(false)
    end)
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

local function updateProgression()
    local level = player:GetAttribute("Level") or 1
    local current = player:GetAttribute("Experience") or 0
    local required = player:GetAttribute("ExperienceToNextLevel") or 35
    levelLabel.Text = "NÍVEL " .. tostring(level)
    xpLabel.Text = string.format("XP %d / %d", math.floor(current), math.floor(required))
    local multiplier = player:GetAttribute("CombatDamageMultiplier") or 1
    damageBonusLabel.Text = string.format("+%d%% DANO", math.floor((multiplier - 1) * 100 + 0.5))
    local ratio = required > 0 and math.clamp(current / required, 0, 1) or 1
    xpFill.Size = UDim2.fromScale(ratio, 1)
end

local function showLevelUp()
    local level = player:GetAttribute("LevelUpTo") or player:GetAttribute("Level") or 1
    levelBannerToken += 1
    local token = levelBannerToken
    levelUpBanner.Text = "NÍVEL " .. tostring(level) .. " ALCANÇADO!"
    levelUpBanner.Visible = true
    levelUpBanner.BackgroundTransparency = 1
    levelUpBanner.TextTransparency = 1
    levelUpStroke.Transparency = 1
    TweenService:Create(levelUpBanner, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        BackgroundTransparency = 0.08,
        TextTransparency = 0,
    }):Play()
    TweenService:Create(levelUpStroke, TweenInfo.new(0.18), {Transparency = 0.05}):Play()
    task.delay(1.65, function()
        if token ~= levelBannerToken then return end
        local fade = TweenService:Create(levelUpBanner, TweenInfo.new(0.28), {
            BackgroundTransparency = 1,
            TextTransparency = 1,
        })
        fade:Play()
        TweenService:Create(levelUpStroke, TweenInfo.new(0.28), {Transparency = 1}):Play()
        fade.Completed:Wait()
        if token == levelBannerToken then
            levelUpBanner.Visible = false
        end
    end)
end

local function showExperienceGain()
    local amount = player:GetAttribute("ExperienceGained") or 0
    if amount <= 0 then return end
    xpGainToken += 1
    local token = xpGainToken
    xpGainLabel.Text = "+" .. tostring(amount) .. " XP"
    xpGainLabel.TextTransparency = 0
    xpGainLabel.Position = UDim2.new(0.5, 0, 0, 77)
    local tween = TweenService:Create(xpGainLabel, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, 0, 0, 55),
        TextTransparency = 1,
    })
    tween:Play()
    task.delay(0.82, function()
        if token == xpGainToken then xpGainLabel.Text = "" end
    end)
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
player:GetAttributeChangedSignal("Level"):Connect(updateProgression)
player:GetAttributeChangedSignal("Experience"):Connect(updateProgression)
player:GetAttributeChangedSignal("ExperienceToNextLevel"):Connect(updateProgression)
player:GetAttributeChangedSignal("CombatDamageMultiplier"):Connect(updateProgression)
player:GetAttributeChangedSignal("ExperienceAt"):Connect(showExperienceGain)
player:GetAttributeChangedSignal("LevelUpAt"):Connect(showLevelUp)

local backpack = player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(refreshSlot)
backpack.ChildRemoved:Connect(refreshSlot)
if player.Character then
    watchCharacter(player.Character)
end
updateStamina()
updateHealth()
updateProgression()
refreshSlot()
