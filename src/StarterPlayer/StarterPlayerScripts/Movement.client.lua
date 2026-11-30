--[[
    Movement System
    Double-tap W/A/S/D: directional impulse dash [publish]
    Space / Up: jump
    Left Ctrl / Right Ctrl: toggle sprint

    Prisma3D-authored dash/combat animation layer for R15.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local PrismaAnimationData = require(script.Parent:WaitForChild("CombatAnimationData"))
local dashAnimationEvent = ReplicatedStorage:WaitForChild("DashAnimationRequest")

local function isAnimatableJoint(item)
    return item:IsA("Motor6D") or item:IsA("AnimationConstraint")
end

-- MOVEMENT
local WALK_SPEED = 16
local SPRINT_SPEED = 25
local DASH_SPEED = 145
local DASH_DURATION = 0.5
local DASH_DECELERATION_POWER = 1.45
local COMBAT_ENTRY_PLAYBACK_SPEED = 2
local DASH_COOLDOWN = 0.68
local DOUBLE_TAP_WINDOW = 0.28

-- STAMINA
local MAX_STAMINA = 100
local DASH_STAMINA_COST = 20
local SPRINT_STAMINA_DRAIN = 16
local STAMINA_RECOVERY = 22
local stamina = MAX_STAMINA
local lastPublishedStamina = nil
local lastStaminaPublishAt = 0

-- ANIMATION TUNING
local DASH_BLEND_IN = 0.025
local DASH_BLEND_OUT = 0.075
local LANDING_TIME = 0.16

local character
local humanoid
local rootPart
local motorMap = {}
local sprinting = false
local lastTap = {}
local lastDash = 0
local dashStarted = 0
local dashUntil = 0
local dashWorldDirection = Vector3.zero
local dashMirroredVariant = false
local nextDashMirroredVariant = false
local shiftLockEnabled = false
local wasAirborne = false
local landedAt = 0
local runClock = 0
local refreshSprintButton

local function publishStamina(force)
    local value = math.clamp(stamina, 0, MAX_STAMINA)
    local now = os.clock()
    if not force and lastPublishedStamina ~= nil then
        if math.abs(value - lastPublishedStamina) < 0.25 and now - lastStaminaPublishAt < 0.10 then
            return
        end
    end
    player:SetAttribute("Stamina", value)
    if lastPublishedStamina == nil then
        player:SetAttribute("MaxStamina", MAX_STAMINA)
    end
    lastPublishedStamina = value
    lastStaminaPublishAt = now
end

local function setSprinting(enabled)
    if enabled and (stamina <= 0 or not humanoid or humanoid.Health <= 0) then
        enabled = false
    end
    sprinting = enabled
    if humanoid then
        humanoid.WalkSpeed = sprinting and SPRINT_SPEED or WALK_SPEED
    end
    if refreshSprintButton then
        refreshSprintButton()
    end
end

local DASH_KEYS = {
    [Enum.KeyCode.W] = Vector3.new(0, 0, -1),
    [Enum.KeyCode.A] = Vector3.new(-1, 0, 0),
    [Enum.KeyCode.S] = Vector3.new(0, 0, 1),
    [Enum.KeyCode.D] = Vector3.new(1, 0, 0),
}

local function findMotor(...)
    for _, name in ipairs({...}) do
        local motor = motorMap[name]
        if motor then
            return motor
        end
    end
    return nil
end

local function setupCharacter(newCharacter)
    character = newCharacter
    humanoid = character:WaitForChild("Humanoid")
    rootPart = character:WaitForChild("HumanoidRootPart")
    humanoid:WaitForChild("Animator")

    motorMap = {}
    for _, item in ipairs(character:GetDescendants()) do
        if isAnimatableJoint(item) then
            motorMap[item.Name] = item
        end
    end

    sprinting = false
    stamina = MAX_STAMINA
    publishStamina(true)
    lastTap = {}
    lastDash = 0
    dashStarted = 0
    dashUntil = 0
    dashWorldDirection = Vector3.zero
    dashMirroredVariant = false
    nextDashMirroredVariant = false
    wasAirborne = false
    landedAt = 0
    runClock = 0
    humanoid.WalkSpeed = WALK_SPEED
    humanoid.UseJumpPower = true
    if shiftLockEnabled then
        humanoid.AutoRotate = false
        humanoid.CameraOffset = Vector3.new(1.6, 0, 0)
    else
        humanoid.AutoRotate = true
        humanoid.CameraOffset = Vector3.zero
    end
    if refreshSprintButton then
        refreshSprintButton()
    end
end

local function getDashWorldDirection(localDirection)
    if not rootPart then
        return Vector3.zero
    end

    local cf = rootPart.CFrame
    local direction = cf.LookVector * -localDirection.Z + cf.RightVector * localDirection.X
    direction = Vector3.new(direction.X, 0, direction.Z)

    return direction.Magnitude > 0 and direction.Unit or Vector3.zero
end

local function spawnDashStreaks(worldDirection)
    if not rootPart then return end

    local palette = {
        Color3.fromRGB(255, 255, 255),
        Color3.fromRGB(220, 232, 255),
        Color3.fromRGB(155, 180, 220),
        Color3.fromRGB(95, 115, 150),
    }
    local startPosition = rootPart.Position
    -- Approximate the distance covered by the same decelerating impulse used
    -- by the dash physics, then distribute all streaks across that full path.
    local pathLength = DASH_SPEED * DASH_DURATION / (1 + DASH_DECELERATION_POWER)
    local right = rootPart.CFrame.RightVector

    for i = 1, 64 do
        local progress = (i - 1) / 63
        local position = startPosition + worldDirection * (pathLength * progress)
            + right * ((math.random() - 0.5) * 1.8)
            + Vector3.new(0, (math.random() - 0.5) * 1.8, 0)

        local streak = Instance.new("Part")
        streak.Name = "DashStreak"
        streak.Anchored = true
        streak.CanCollide = false
        streak.CanTouch = false
        streak.CanQuery = false
        streak.CastShadow = false
        streak.Material = Enum.Material.Neon
        streak.Color = palette[math.random(1, #palette)]
        streak.Transparency = 0.04 + math.random() * 0.16

        local length = 0.55 + math.random() * 0.65
        local thickness = 0.025 + math.random() * 0.035
        streak.Size = Vector3.new(thickness, thickness, length)
        streak.CFrame = CFrame.lookAt(position, position - worldDirection)
            * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.16)
        streak.Parent = workspace

        local fadeTime = 0.34 + math.random() * 0.12
        TweenService:Create(streak, TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Transparency = 1,
            Size = Vector3.new(0.006, 0.006, length * 0.6),
        }):Play()
        Debris:AddItem(streak, fadeTime + 0.04)
    end
end
local function performDashDirection(localDirection)
    if not humanoid or not rootPart or humanoid.Health <= 0 then
        return
    end
    if os.clock() - lastDash < DASH_COOLDOWN or stamina < DASH_STAMINA_COST then
        return
    end
    if not localDirection or localDirection.Magnitude == 0 then
        return
    end

    localDirection = Vector3.new(localDirection.X, 0, localDirection.Z).Unit
    local worldDirection = getDashWorldDirection(localDirection)
    if worldDirection.Magnitude == 0 then
        return
    end

    stamina = math.max(0, stamina - DASH_STAMINA_COST)
    publishStamina()
    lastDash = os.clock()
    dashStarted = lastDash
    dashUntil = dashStarted + DASH_DURATION
    dashWorldDirection = worldDirection
    dashMirroredVariant = nextDashMirroredVariant
    nextDashMirroredVariant = not nextDashMirroredVariant
    character:SetAttribute("DashAnimationMirrored", dashMirroredVariant)
    spawnDashStreaks(worldDirection)
    local dashServerStart = workspace:GetServerTimeNow()
    character:SetAttribute("DashAnimationDirection", localDirection)
    character:SetAttribute("DashAnimationStartTime", dashServerStart)
    dashAnimationEvent:FireServer(localDirection)

    -- A dash is a short burst with a strong launch and natural falloff.
    -- It is not a temporary WalkSpeed increase and does not depend on sprinting.
    local verticalVelocity = rootPart.AssemblyLinearVelocity.Y
    rootPart.AssemblyLinearVelocity = worldDirection * DASH_SPEED + Vector3.new(0, verticalVelocity, 0)
end

local function onInputBegan(input, processed)
    if processed then
        return
    end

    if input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.RightControl then
        setSprinting(not sprinting)
        return
    end

    if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Up then
        if humanoid then
            humanoid.Jump = true
        end
        return
    end

    if DASH_KEYS[input.KeyCode] then
        local now = os.clock()
        local previous = lastTap[input.KeyCode] or 0
        if now - previous <= DOUBLE_TAP_WINDOW then
            lastTap[input.KeyCode] = 0
            performDashDirection(DASH_KEYS[input.KeyCode])
        else
            lastTap[input.KeyCode] = now
        end
    end
end

UserInputService.InputBegan:Connect(onInputBegan)

-- CUSTOM MOBILE CONTROLS -----------------------------------------------------
local function createMobileControls()
    if not UserInputService.TouchEnabled then
        return
    end
    task.spawn(function()
        for _ = 1, 12 do
            local ok = pcall(function()
                StarterGui:SetCore("JumpButtonEnabled", false)
            end)
            if ok then
                break
            end
            task.wait(0.25)
        end
    end)

    local playerGui = player:WaitForChild("PlayerGui")
    local oldGui = playerGui:FindFirstChild("CustomMovementControls")
    if oldGui then
        oldGui:Destroy()
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "CustomMovementControls"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 20
    gui.Parent = playerGui

    local root = Instance.new("Frame")
    root.Name = "ControlCluster"
    root.AnchorPoint = Vector2.new(1, 0)
    root.Position = UDim2.new(1, -16, 0, 72)
    root.Size = UDim2.fromOffset(236, 60)
    root.BackgroundTransparency = 1
    root.Parent = gui

    local function makeButton(name, symbol, position, size, accent)
        local button = Instance.new("TextButton")
        button.Name = name
        button.AnchorPoint = Vector2.new(0.5, 0.5)
        button.Position = position
        button.Size = UDim2.fromOffset(size, size)
        button.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
        button.BackgroundTransparency = 0.08
        button.AutoButtonColor = false
        button.Text = symbol
        button.TextColor3 = Color3.fromRGB(245, 248, 255)
        button.TextScaled = true
        button.Font = Enum.Font.GothamBold
        button.Parent = root

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = button

        local stroke = Instance.new("UIStroke")
        stroke.Color = accent
        stroke.Thickness = 2
        stroke.Transparency = 0.08
        stroke.Parent = button

        local gradient = Instance.new("UIGradient")
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(49, 59, 78)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(17, 21, 31)),
        })
        gradient.Rotation = 90
        gradient.Parent = button

        local scale = Instance.new("UIScale")
        scale.Scale = 1
        scale.Parent = button

        button.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch then
                scale.Scale = 0.92
            end
        end)
        button.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch then
                scale.Scale = 1
            end
        end)

        return button, stroke
    end

    local dashButton = makeButton(
        "DashButton", "⚡", UDim2.new(0, 28, 0.5, 0),
        49, Color3.fromRGB(255, 174, 74)
    )
    local sprintButton, sprintStroke = makeButton(
        "SprintButton", "🏃", UDim2.new(0, 89, 0.5, 0),
        44, Color3.fromRGB(74, 190, 255)
    )
    local shiftLockButton, shiftLockStroke = makeButton(
        "ShiftLockButton", "🔒", UDim2.new(0, 147, 0.5, 0),
        42, Color3.fromRGB(190, 170, 255)
    )

    local jumpButton = makeButton(
        "JumpButton", "", UDim2.new(0, 211, 0.5, 0),
        46, Color3.fromRGB(112, 220, 177)
    )

    local function iconPart(parent, position, size, rotation, color, radius)
        local part = Instance.new("Frame")
        part.Position = position
        part.Size = size
        part.Rotation = rotation or 0
        part.BackgroundColor3 = color or Color3.fromRGB(245, 248, 255)
        part.BorderSizePixel = 0
        part.Parent = parent
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius or 3)
        corner.Parent = part
        return part
    end

    -- Crisp hand-built control glyphs, using clear silhouettes and consistent stroke weight.
    dashButton.Text = ""
    dashButton:SetAttribute("ControlDescription", "Dash")
    local dashWhite = Color3.fromRGB(255, 248, 235)
    iconPart(dashButton, UDim2.new(0.17, 0, 0.29, 0), UDim2.fromOffset(12, 3), 0, Color3.fromRGB(255, 190, 115), 2)
    iconPart(dashButton, UDim2.new(0.12, 0, 0.47, 0), UDim2.fromOffset(16, 3), 0, Color3.fromRGB(255, 215, 170), 2)
    iconPart(dashButton, UDim2.new(0.17, 0, 0.65, 0), UDim2.fromOffset(12, 3), 0, Color3.fromRGB(255, 190, 115), 2)
    iconPart(dashButton, UDim2.new(0.49, 0, 0.28, 0), UDim2.fromOffset(6, 19), 45, dashWhite, 2)
    iconPart(dashButton, UDim2.new(0.49, 0, 0.56, 0), UDim2.fromOffset(6, 19), -45, dashWhite, 2)
    iconPart(dashButton, UDim2.new(0.65, 0, 0.43, 0), UDim2.fromOffset(6, 7), 0, dashWhite, 2)

    sprintButton.Text = ""
    sprintButton:SetAttribute("ControlDescription", "Toggle sprint")
    local sprintWhite = Color3.fromRGB(235, 247, 255)
    iconPart(sprintButton, UDim2.new(0.57, 0, 0.15, 0), UDim2.fromOffset(7, 7), 0, sprintWhite, 7)
    iconPart(sprintButton, UDim2.new(0.43, 0, 0.34, 0), UDim2.fromOffset(6, 16), -28, sprintWhite, 3)
    iconPart(sprintButton, UDim2.new(0.28, 0, 0.35, 0), UDim2.fromOffset(5, 13), -48, sprintWhite, 3)
    iconPart(sprintButton, UDim2.new(0.55, 0, 0.39, 0), UDim2.fromOffset(5, 13), 42, sprintWhite, 3)
    iconPart(sprintButton, UDim2.new(0.34, 0, 0.62, 0), UDim2.fromOffset(5, 15), 38, sprintWhite, 3)
    iconPart(sprintButton, UDim2.new(0.53, 0, 0.61, 0), UDim2.fromOffset(5, 15), -42, sprintWhite, 3)
    iconPart(sprintButton, UDim2.new(0.15, 0, 0.18, 0), UDim2.fromOffset(8, 2), 0, Color3.fromRGB(125, 215, 255), 2)
    iconPart(sprintButton, UDim2.new(0.12, 0, 0.29, 0), UDim2.fromOffset(6, 2), 0, Color3.fromRGB(125, 215, 255), 2)

    shiftLockButton.Text = ""
    shiftLockButton:SetAttribute("ControlDescription", "Toggle shift lock and center camera aim")
    local reticle = Instance.new("Frame")
    reticle.Name = "ReticleRing"
    reticle.AnchorPoint = Vector2.new(0.5, 0.5)
    reticle.Position = UDim2.fromScale(0.5, 0.5)
    reticle.Size = UDim2.fromOffset(20, 20)
    reticle.BackgroundTransparency = 1
    reticle.BorderSizePixel = 0
    reticle.Parent = shiftLockButton
    local reticleCorner = Instance.new("UICorner")
    reticleCorner.CornerRadius = UDim.new(1, 0)
    reticleCorner.Parent = reticle
    local reticleStroke = Instance.new("UIStroke")
    reticleStroke.Color = Color3.fromRGB(242, 238, 255)
    reticleStroke.Thickness = 2
    reticleStroke.Parent = reticle
    iconPart(shiftLockButton, UDim2.new(0.44, 0, 0.44, 0), UDim2.fromOffset(5, 5), 0, Color3.fromRGB(242, 238, 255), 5)
    iconPart(shiftLockButton, UDim2.new(0.46, 0, 0.13, 0), UDim2.fromOffset(3, 6), 0, Color3.fromRGB(242, 238, 255), 2)
    iconPart(shiftLockButton, UDim2.new(0.46, 0, 0.73, 0), UDim2.fromOffset(3, 6), 0, Color3.fromRGB(242, 238, 255), 2)
    iconPart(shiftLockButton, UDim2.new(0.13, 0, 0.46, 0), UDim2.fromOffset(6, 3), 0, Color3.fromRGB(242, 238, 255), 2)
    iconPart(shiftLockButton, UDim2.new(0.73, 0, 0.46, 0), UDim2.fromOffset(6, 3), 0, Color3.fromRGB(242, 238, 255), 2)

    jumpButton.Text = ""
    jumpButton:SetAttribute("ControlDescription", "Jump")
    local jumpWhite = Color3.fromRGB(235, 255, 246)
    iconPart(jumpButton, UDim2.new(0.44, 0, 0.38, 0), UDim2.fromOffset(6, 21), 0, jumpWhite, 3)
    iconPart(jumpButton, UDim2.new(0.29, 0, 0.23, 0), UDim2.fromOffset(6, 17), -45, jumpWhite, 3)
    iconPart(jumpButton, UDim2.new(0.57, 0, 0.23, 0), UDim2.fromOffset(6, 17), 45, jumpWhite, 3)
    iconPart(jumpButton, UDim2.new(0.31, 0, 0.70, 0), UDim2.fromOffset(22, 4), 0, Color3.fromRGB(135, 235, 190), 2)

    jumpButton.Activated:Connect(function()
        if humanoid and humanoid.Health > 0 then
            humanoid.Jump = true
        end
    end)

    local crosshair = Instance.new("Frame")
    crosshair.Name = "ShiftLockCrosshair"
    crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
    crosshair.Position = UDim2.fromScale(0.5, 0.5)
    crosshair.Size = UDim2.fromOffset(18, 18)
    crosshair.BackgroundTransparency = 1
    crosshair.Visible = false
    crosshair.Parent = gui

    for _, spec in ipairs({
        {UDim2.fromOffset(8, 0), UDim2.fromOffset(2, 6)},
        {UDim2.fromOffset(8, 12), UDim2.fromOffset(2, 6)},
        {UDim2.fromOffset(0, 8), UDim2.fromOffset(6, 2)},
        {UDim2.fromOffset(12, 8), UDim2.fromOffset(6, 2)},
    }) do
        local mark = Instance.new("Frame")
        mark.Position = spec[1]
        mark.Size = spec[2]
        mark.BorderSizePixel = 0
        mark.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        mark.Parent = crosshair
    end

    local function updateSprintVisual()
        sprintStroke.Color = sprinting and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(74, 190, 255)
        sprintButton.BackgroundColor3 = sprinting and Color3.fromRGB(24, 66, 54) or Color3.fromRGB(22, 27, 38)
    end

    local function updateShiftLockVisual()
        crosshair.Visible = shiftLockEnabled
        shiftLockStroke.Color = shiftLockEnabled and Color3.fromRGB(91, 235, 166) or Color3.fromRGB(190, 170, 255)
        shiftLockButton.BackgroundColor3 = shiftLockEnabled and Color3.fromRGB(35, 65, 58) or Color3.fromRGB(22, 27, 38)
    end

    local function setShiftLock(enabled)
        shiftLockEnabled = enabled
        if humanoid then
            humanoid.AutoRotate = not enabled
            humanoid.CameraOffset = enabled and Vector3.new(1.6, 0, 0) or Vector3.zero
        end
        updateShiftLockVisual()
    end

    refreshSprintButton = updateSprintVisual

    sprintButton.Activated:Connect(function()
        setSprinting(not sprinting)
    end)

    shiftLockButton.Activated:Connect(function()
        setShiftLock(not shiftLockEnabled)
    end)

    dashButton.Activated:Connect(function()
        if not humanoid or not rootPart then
            return
        end
        local move = humanoid.MoveDirection
        local localDirection
        if move.Magnitude > 0.12 then
            local relative = rootPart.CFrame:VectorToObjectSpace(move.Unit)
            -- Keep Roblox's local Z sign: -Z is forward and +Z is backward.
            -- performDashDirection/getDashWorldDirection already handles it.
            localDirection = Vector3.new(relative.X, 0, relative.Z)
        else
            localDirection = Vector3.new(0, 0, -1)
        end
        if localDirection.Magnitude > 0.05 then
            performDashDirection(localDirection)
        end
    end)

    updateSprintVisual()
    updateShiftLockVisual()
end

createMobileControls()

local function smoothstep(value)
    local x = math.clamp(value, 0, 1)
    return x * x * (3 - 2 * x)
end

local function makePose()
    return {}
end

local function addJoint(pose, names, x, y, z, px, py, pz)
    local motor = findMotor(table.unpack(names))
    if motor then
        pose[motor] = CFrame.new(px or 0, py or 0, pz or 0) * CFrame.Angles(x or 0, y or 0, z or 0)
    end
end

local function applyPose(pose, weight, replaceAnimation)
    if weight <= 0 then
        return
    end

    for motor, offset in pairs(pose) do
        -- During a dash, replace the default locomotion pose entirely.
        -- For ordinary movement, retain the procedural overlay behavior.
        if replaceAnimation then
            motor.Transform = CFrame.identity:Lerp(offset, weight)
        else
            motor.Transform = motor.Transform * CFrame.identity:Lerp(offset, weight)
        end
    end
end

local function addCommonBody(pose, torsoX, torsoZ, headX, rootY)
    addJoint(pose, {"Root", "RootJoint"}, torsoX * 0.30, rootY or 0, torsoZ * 0.30)
    addJoint(pose, {"Waist"}, torsoX, 0, torsoZ, 0, 0, 0)
    addJoint(pose, {"Neck"}, headX or -torsoX * 0.35, 0, -torsoZ * 0.25)
end

-- DASH ANIMATION: imported from Dash.prisma -------------------------------
-- The complete authored clip is retimed to exactly match the movement burst.

local DASH_SOURCE_FOR_MOTOR = {
    Root = "Root",
    Waist = "UpperTorso",
    Neck = "Head",
    LeftShoulder = "LeftUpperArm",
    LeftElbow = "LeftLowerArm",
    LeftWrist = "LeftHand",
    RightShoulder = "RightUpperArm",
    RightElbow = "RightLowerArm",
    RightWrist = "RightHand",
    LeftHip = "LeftUpperLeg",
    LeftKnee = "LeftLowerLeg",
    LeftAnkle = "LeftFoot",
    RightHip = "RightUpperLeg",
    RightKnee = "RightLowerLeg",
    RightAnkle = "RightFoot",
}

local function samplePrismaCurve(keys, time)
    if not keys or #keys == 0 then
        return 0
    end
    if #keys == 1 or time <= keys[1][1] then
        return keys[1][2]
    end
    local last = keys[#keys]
    if time >= last[1] then
        return last[2]
    end
    for index = 1, #keys - 1 do
        local a, b = keys[index], keys[index + 1]
        if time >= a[1] and time <= b[1] then
            local duration = b[1] - a[1]
            if duration <= 0 then
                return b[2]
            end
            local t = (time - a[1]) / duration
            local t2, t3 = t * t, t * t * t
            return (2 * t3 - 3 * t2 + 1) * a[2]
                + (t3 - 2 * t2 + t) * duration * a[4]
                + (-2 * t3 + 3 * t2) * b[2]
                + (t3 - t2) * duration * b[3]
        end
    end
    return last[2]
end

local function samplePrismaVector(curves, time)
    if not curves then
        return Vector3.zero
    end
    return Vector3.new(
        samplePrismaCurve(curves[1], time),
        samplePrismaCurve(curves[2], time),
        samplePrismaCurve(curves[3], time)
    )
end

local function prismaRotation(degrees)
    return CFrame.fromEulerAnglesYXZ(
        math.rad(-degrees.X),
        math.rad(-degrees.Y),
        math.rad(degrees.Z)
    )
end

local function prismaPosition(position)
    return Vector3.new(position.X, position.Y, -position.Z)
end

local function prismaJointDelta(clip, sourceJointName, time)
    local jointData = clip.joints[sourceJointName]
    if not jointData then
        return CFrame.identity
    end
    local base = CFrame.new(prismaPosition(samplePrismaVector(jointData.p, 0)))
        * prismaRotation(samplePrismaVector(jointData.r, 0))
    local current = CFrame.new(prismaPosition(samplePrismaVector(jointData.p, time)))
        * prismaRotation(samplePrismaVector(jointData.r, time))
    return base:ToObjectSpace(current)
end

local targetMotorMaps = setmetatable({}, { __mode = "k" })
local targetMotorLists = setmetatable({}, { __mode = "k" })

local function cacheTargetMotors(targetCharacter)
    local map = targetMotorMaps[targetCharacter]
    if not map then
        map = {}
        local list = {}
        for _, descendant in ipairs(targetCharacter:GetDescendants()) do
            if descendant:IsA("Motor6D") then
                map[descendant.Name] = descendant
                table.insert(list, descendant)
            end
        end
        targetMotorMaps[targetCharacter] = map
        targetMotorLists[targetCharacter] = list
    end
    return map, targetMotorLists[targetCharacter]
end

local function findTargetMotor(targetCharacter, motorName)
    local map = cacheTargetMotors(targetCharacter)
    return map[motorName]
end

local function dashPose(direction, phase, targetCharacter, mirroredVariant)
    local lateral = math.abs(direction.X) > math.abs(direction.Z)
    local mirrorLeft = lateral and direction.X < 0
    -- Alternate between the authored Prisma pose and its intelligent
    -- left/right reflection. The lateral direction correction is combined
    -- with the alternating style so the two mirrors never stack accidentally.
    local shouldMirror = mirrorLeft ~= (mirroredVariant == true)
    local clip = lateral and PrismaAnimationData.dashlado
        or direction.Z > 0.35 and PrismaAnimationData.dashtras
        or PrismaAnimationData.dash
    local time = math.clamp(phase, 0, 1) * clip.duration
    local pose = makePose()

    for motorName, sourceName in pairs(DASH_SOURCE_FOR_MOTOR) do
        local delta
        if motorName == "Root" then
            delta = prismaJointDelta(clip, "Root", time)
                * prismaJointDelta(clip, "LowerTorso", time)
        else
            delta = prismaJointDelta(clip, sourceName, time)
        end
        local aliases = motorName == "Root" and {"Root", "RootJoint"} or {motorName}
        local motor
        for _, alias in ipairs(aliases) do
            motor = targetCharacter and findTargetMotor(targetCharacter, alias) or findMotor(alias)
            if motor then
                break
            end
        end
        if motor then
            pose[motor] = delta
        end
    end

    if shouldMirror then
        local mirrored = {}
        for motor, transform in pairs(pose) do
            local name = motor.Name
            local oppositeName = name:gsub("Left", "__SIDE__"):gsub("Right", "Left"):gsub("__SIDE__", "Right")
            local oppositeMotor = findTargetMotor(targetCharacter, oppositeName)
            if not oppositeMotor and targetCharacter == character then
                oppositeMotor = findMotor(oppositeName)
            end
            local p = transform.Position
            local right = transform.RightVector
            local up = transform.UpVector
            local back = transform.ZVector
            local reflected = CFrame.fromMatrix(
                Vector3.new(-p.X, p.Y, p.Z),
                Vector3.new(right.X, -right.Y, -right.Z),
                Vector3.new(-up.X, up.Y, up.Z),
                Vector3.new(-back.X, back.Y, back.Z)
            )
            mirrored[oppositeMotor or motor] = reflected
        end
        pose = mirrored
    end

    -- Reorient the imported body motion to match the exact local dash vector,
    -- including diagonal mobile-stick directions.
    local flatDirection = Vector3.new(direction.X, 0, direction.Z)
    -- Side/back clips are authored in the character's own local space.
    -- Do not rotate the torso toward those movement directions.
    local usesDirectionalClip = lateral or direction.Z > 0.35
    local yaw = not usesDirectionalClip and flatDirection.Magnitude > 0.001
        and math.atan2(flatDirection.X, -flatDirection.Z)
        or 0
    if yaw ~= 0 then
        local rootMotor
        if targetCharacter then
            rootMotor = targetCharacter:FindFirstChild("Root", true)
                or targetCharacter:FindFirstChild("RootJoint", true)
        else
            rootMotor = findMotor("Root", "RootJoint")
        end
        if rootMotor and pose[rootMotor] then
            pose[rootMotor] = CFrame.Angles(0, yaw, 0) * pose[rootMotor]
        end
    end

    return pose
end

-- Combat stance is controlled by GiveCombat.server.lua using replicated Motor6D.C0.

local function jumpPose(verticalSpeed, elapsed)
    local pose = makePose()
    local rising = verticalSpeed > 2
    local apexFactor = 1 - math.clamp(math.abs(verticalSpeed) / 45, 0, 1)
    local pitch = rising and -0.24 or 0.28
    local tuck = rising and 0.72 or 0.42

    -- First few frames tuck the legs; the falling pose opens slightly.
    local launch = 1 - smoothstep(elapsed / 0.13)
    addCommonBody(pose, pitch - launch * 0.22, 0, -pitch * 0.4, 0)
    addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -1.35 - apexFactor * 0.18, 0, -0.20)
    addJoint(pose, {"RightShoulder", "Right Shoulder"}, -1.35 - apexFactor * 0.18, 0, 0.20)
    addJoint(pose, {"LeftHip", "Left Hip"}, tuck, 0, 0)
    addJoint(pose, {"RightHip", "Right Hip"}, tuck, 0, 0)
    addJoint(pose, {"LeftKnee"}, -0.95, 0, 0)
    addJoint(pose, {"RightKnee"}, -0.95, 0, 0)
    addJoint(pose, {"LeftAnkle"}, 0.30, 0, 0)
    addJoint(pose, {"RightAnkle"}, 0.30, 0, 0)
    return pose
end

local function locomotionPose(speed, now)
    local pose = makePose()
    local sprint = sprinting
    local frequency = sprint and 12.5 or 8.5
    local amplitude = sprint and 0.95 or 0.48
    runClock += 0 -- clock is driven by os.clock to stay stable across frame rates
    local phase = now * frequency
    local stride = math.sin(phase) * amplitude
    local opposite = -stride
    local bob = math.abs(math.cos(phase * 2)) * (sprint and 0.085 or 0.035)
    local lean = sprint and 0.20 or 0.08

    addCommonBody(pose, lean + bob, 0, -lean * 0.35, 0)
    addJoint(pose, {"LeftShoulder", "Left Shoulder"}, stride * 0.78, 0, -0.06)
    addJoint(pose, {"RightShoulder", "Right Shoulder"}, opposite * 0.78, 0, 0.06)
    addJoint(pose, {"LeftHip", "Left Hip"}, opposite, 0, 0)
    addJoint(pose, {"RightHip", "Right Hip"}, stride, 0, 0)
    addJoint(pose, {"LeftElbow"}, -0.18 - math.max(0, stride) * 0.35, 0, 0)
    addJoint(pose, {"RightElbow"}, -0.18 - math.max(0, opposite) * 0.35, 0, 0)
    addJoint(pose, {"LeftKnee"}, math.max(0, stride) * 0.72, 0, 0)
    addJoint(pose, {"RightKnee"}, math.max(0, opposite) * 0.72, 0, 0)
    addJoint(pose, {"LeftAnkle"}, -math.max(0, -stride) * 0.25, 0, 0)
    addJoint(pose, {"RightAnkle"}, -math.max(0, -opposite) * 0.25, 0, 0)
    return pose
end

local function landingPose(elapsed)
    local pose = makePose()
    local compression = 1 - smoothstep(elapsed / LANDING_TIME)
    addCommonBody(pose, 0.42 * compression, 0, -0.12 * compression, 0)
    addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -0.42 * compression, 0, -0.12)
    addJoint(pose, {"RightShoulder", "Right Shoulder"}, -0.42 * compression, 0, 0.12)
    addJoint(pose, {"LeftHip", "Left Hip"}, -0.55 * compression, 0, 0)
    addJoint(pose, {"RightHip", "Right Hip"}, -0.55 * compression, 0, 0)
    addJoint(pose, {"LeftKnee"}, 0.85 * compression, 0, 0)
    addJoint(pose, {"RightKnee"}, 0.85 * compression, 0, 0)
    return pose
end

-- PreSimulation runs after the standard Animator has written Motor6D.Transform.
-- Each frame receives a fresh overlay, so poses do not accumulate.
RunService.PreSimulation:Connect(function(deltaTime)
    if not character or not humanoid or not rootPart or humanoid.Health <= 0 then
        return
    end

    local now = os.clock()

    local moving = humanoid.MoveDirection.Magnitude > 0.08
    local airborne = humanoid.FloorMaterial == Enum.Material.Air
    local isDashing = now < dashUntil

    if isDashing then
        local elapsed = now - dashStarted
        local phase = math.clamp(elapsed / DASH_DURATION, 0, 1)
        local currentY = rootPart.AssemblyLinearVelocity.Y

        -- The impulse rapidly loses force as the dash progresses.
        -- This creates a distinct burst instead of holding a constant run speed.
        local falloff = (1 - phase) ^ DASH_DECELERATION_POWER
        local burstSpeed = DASH_SPEED * falloff
        rootPart.AssemblyLinearVelocity =
            dashWorldDirection * burstSpeed + Vector3.new(0, currentY, 0)
    end

    if shiftLockEnabled then
        local camera = workspace.CurrentCamera
        if camera then
            local look = camera.CFrame.LookVector
            local flatLook = Vector3.new(look.X, 0, look.Z)
            if flatLook.Magnitude > 0.001 then
                rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + flatLook.Unit)
            end
        end
    end

    if sprinting and moving then
        stamina = math.max(0, stamina - SPRINT_STAMINA_DRAIN * deltaTime)
        if stamina <= 0 then
            setSprinting(false)
        end
    else
        stamina = math.min(MAX_STAMINA, stamina + STAMINA_RECOVERY * deltaTime)
    end
    publishStamina()

    if airborne then
        wasAirborne = true
    elseif wasAirborne then
        wasAirborne = false
        landedAt = now
    end

    local combatEquipped = character:GetAttribute("CombatPoseActive") == true
        or character:FindFirstChild("Combate") ~= nil

    -- Combat owns the full body pose while equipped. Do not layer locomotion,
    -- jump, landing or dash poses over the guard/attack animation.
    if combatEquipped then
        return
    end

    if airborne then
        applyPose(jumpPose(rootPart.AssemblyLinearVelocity.Y, now - (landedAt or now)), 1)
    elseif now - landedAt < LANDING_TIME then
        applyPose(landingPose(now - landedAt), 1)
    end


end)


-- PRISMA3D COMBAT ANIMATIONS -------------------------------------------------
-- The original .prisma curves drive the combat entry, jab, direct and kick.
-- Defender.prisma supplies the held block pose; timestamps are server-synced.

local combatJointCache = setmetatable({}, { __mode = "k" })

local function defenderRotation(sourceName)
    local euler = PrismaAnimationData.defender[sourceName] or {0, 0, 0}
    return CFrame.fromEulerAnglesYXZ(
        math.rad(-euler[1]),
        math.rad(-euler[2]),
        math.rad(euler[3])
    )
end

-- Defender.prisma is a saved static R15 pose. Root and LowerTorso both map
-- onto Roblox's single Root Motor6D.
local COMBAT_DEFENDER_POSE = {
    Root = defenderRotation("Root") * defenderRotation("LowerTorso"),
    Waist = defenderRotation("UpperTorso"),
    Neck = defenderRotation("Head"),
    RightShoulder = defenderRotation("RightUpperArm"),
    RightElbow = defenderRotation("RightLowerArm"),
    RightWrist = defenderRotation("RightHand"),
    LeftShoulder = defenderRotation("LeftUpperArm"),
    LeftElbow = defenderRotation("LeftLowerArm"),
    LeftWrist = defenderRotation("LeftHand"),
    RightHip = defenderRotation("RightUpperLeg"),
    RightKnee = defenderRotation("RightLowerLeg"),
    RightAnkle = defenderRotation("RightFoot"),
    LeftHip = defenderRotation("LeftUpperLeg"),
    LeftKnee = defenderRotation("LeftLowerLeg"),
    LeftAnkle = defenderRotation("LeftFoot"),
}

local COMBAT_JOINT_NAMES = {}
for jointName in pairs(COMBAT_DEFENDER_POSE) do
    COMBAT_JOINT_NAMES[jointName] = true
end

local function getCombatJoints(targetCharacter)
    local cached = combatJointCache[targetCharacter]
    if not cached then
        cached = {}
        combatJointCache[targetCharacter] = cached
    end

    for jointName in pairs(COMBAT_JOINT_NAMES) do
        local joint = cached[jointName]
        if not joint or not joint.Parent then
            local candidate = targetCharacter:FindFirstChild(jointName, true)
            if candidate and isAnimatableJoint(candidate) then
                cached[jointName] = candidate
            else
                cached[jointName] = nil
            end
        end
    end
    return cached
end

local function sampleCurve(keys, time)
    if not keys or #keys == 0 then
        return 0
    end
    if #keys == 1 or time <= keys[1][1] then
        return keys[1][2]
    end

    local last = keys[#keys]
    if time >= last[1] then
        return last[2]
    end

    for index = 1, #keys - 1 do
        local a = keys[index]
        local b = keys[index + 1]
        if time >= a[1] and time <= b[1] then
            local duration = b[1] - a[1]
            if duration <= 0 then
                return b[2]
            end
            local t = (time - a[1]) / duration
            local t2 = t * t
            local t3 = t2 * t
            local h00 = 2 * t3 - 3 * t2 + 1
            local h10 = t3 - 2 * t2 + t
            local h01 = -2 * t3 + 3 * t2
            local h11 = t3 - t2
            return h00 * a[2]
                + h10 * duration * a[4]
                + h01 * b[2]
                + h11 * duration * b[3]
        end
    end
    return last[2]
end

local function sampleVector(curves, time)
    if not curves then
        return Vector3.zero
    end
    return Vector3.new(
        sampleCurve(curves[1], time),
        sampleCurve(curves[2], time),
        sampleCurve(curves[3], time)
    )
end

local function sourceRotation(degrees)
    return CFrame.fromEulerAnglesYXZ(
        math.rad(-degrees.X),
        math.rad(-degrees.Y),
        math.rad(degrees.Z)
    )
end

local function sourcePosition(position)
    return Vector3.new(position.X, position.Y, -position.Z)
end

local function getSourceDelta(clip, sourceJointName, time)
    local jointData = clip.joints[sourceJointName]
    if not jointData then
        return CFrame.identity
    end

    local baseRotation = sourceRotation(sampleVector(jointData.r, 0))
    local currentRotation = sourceRotation(sampleVector(jointData.r, time))
    local basePosition = sourcePosition(sampleVector(jointData.p, 0))
    local currentPosition = sourcePosition(sampleVector(jointData.p, time))

    local baseTransform = CFrame.new(basePosition) * baseRotation
    local currentTransform = CFrame.new(currentPosition) * currentRotation
    return baseTransform:ToObjectSpace(currentTransform)
end

local SOURCE_JOINT_FOR_MOTOR = {
    Waist = "UpperTorso",
    Neck = "Head",
    RightShoulder = "RightUpperArm",
    RightElbow = "RightLowerArm",
    RightWrist = "RightHand",
    LeftShoulder = "LeftUpperArm",
    LeftElbow = "LeftLowerArm",
    LeftWrist = "LeftHand",
    RightHip = "RightUpperLeg",
    RightKnee = "RightLowerLeg",
    RightAnkle = "RightFoot",
    LeftHip = "LeftUpperLeg",
    LeftKnee = "LeftLowerLeg",
    LeftAnkle = "LeftFoot",
}

local function getAttackDelta(clip, motorName, time)
    if motorName == "Root" then
        -- Only the skeletal Root/LowerTorso bones map to Motor6D.
        -- The Prisma scene object's transform is not a Roblox body joint.
        return getSourceDelta(clip, "Root", time)
            * getSourceDelta(clip, "LowerTorso", time)
    end

    local sourceName = SOURCE_JOINT_FOR_MOTOR[motorName]
    if not sourceName then
        return CFrame.identity
    end
    return getSourceDelta(clip, sourceName, time)
end

local function buildImportedPose(clip, time, targetCharacter)
    local pose = {}
    for motorName in pairs(SOURCE_JOINT_FOR_MOTOR) do
        local motor = findTargetMotor(targetCharacter, motorName)
        if motor then
            pose[motor] = getAttackDelta(clip, motorName, time)
        end
    end
    local rootMotor = findTargetMotor(targetCharacter, "Root")
        or findTargetMotor(targetCharacter, "RootJoint")
    if rootMotor then
        pose[rootMotor] = getAttackDelta(clip, "Root", time)
    end
    return pose
end

local function renderCombatCharacter(targetCharacter, serverNow)
    local dashDuration = DASH_DURATION
    local dashStart = targetCharacter:GetAttribute("DashAnimationStartTime") or 0
    local dashElapsed = serverNow - dashStart
    local direction = targetCharacter:GetAttribute("DashAnimationDirection")

    -- The owning client renders its own dash from the local monotonic clock.
    -- This avoids a one-frame/attribute replication race where the server's
    -- timestamp can arrive after the short dash impulse has already finished.
    if targetCharacter == character and dashStarted > 0 then
        dashElapsed = os.clock() - dashStarted
        direction = rootPart and rootPart.CFrame:VectorToObjectSpace(dashWorldDirection) or direction
    end

    if typeof(direction) ~= "Vector3" or direction.Magnitude < 0.001 then
        direction = Vector3.new(0, 0, -1)
    end

    if dashElapsed >= 0 and dashElapsed <= dashDuration
        and ((targetCharacter == character and dashStarted > 0) or dashStart > 0) then
        local dashProgress = math.clamp(dashElapsed / dashDuration, 0, 1)
        -- The complete authored clip is spread across the full 0.5s dash.
        -- Smoothstep keeps the slower motion controlled at both ends.
        local easedDashProgress = dashProgress * dashProgress * (3 - 2 * dashProgress)
        local mirroredVariant
        if targetCharacter == character then
            mirroredVariant = dashMirroredVariant
        else
            mirroredVariant = targetCharacter:GetAttribute("DashAnimationMirrored") == true
        end
        local pose = dashPose(direction, easedDashProgress, targetCharacter, mirroredVariant)
        -- Reduce the authored pose travel so the dash reads as one fluid
        -- body movement instead of snapping between distant poses.
        for motor, transform in pairs(pose) do
            pose[motor] = CFrame.identity:Lerp(transform, 0.72)
        end

        -- HARD OVERRIDE: while the dash clip is active, erase every animated
        -- Motor6D transform first. This removes the default Animate run cycle,
        -- jump pose and any other locomotion contribution from the entire rig.
        -- Then write the authored Prisma3D dash transforms at full weight.
        local _, allMotors = cacheTargetMotors(targetCharacter)
        for _, motor in ipairs(allMotors) do
            if motor.Parent then
                motor.Transform = CFrame.identity
            end
        end
        for motor, transform in pairs(pose) do
            if motor and motor.Parent then
                motor.Transform = transform
            end
        end
        return
    end

    local equipped = targetCharacter:GetAttribute("CombatPoseActive") == true
        or targetCharacter:FindFirstChild("Combate") ~= nil
    if not equipped then
        return
    end

    local joints = getCombatJoints(targetCharacter)
    local entryClip = PrismaAnimationData.combate
    local entryStartTime = targetCharacter:GetAttribute("CombatPoseStartTime") or serverNow
    if entryStartTime <= 0 then
        entryStartTime = serverNow
    end
    local entryElapsed = math.clamp((serverNow - entryStartTime) * COMBAT_ENTRY_PLAYBACK_SPEED, 0, entryClip.duration)

    local attackClip
    local attackElapsed = 0
    if targetCharacter:GetAttribute("CombatAttackActive") == true then
        local attackIndex = targetCharacter:GetAttribute("CombatAttackIndex") or 1
        attackClip = attackIndex == 1 and PrismaAnimationData.jab
            or attackIndex == 2 and PrismaAnimationData.direto
            or PrismaAnimationData.chute
        local startTime = targetCharacter:GetAttribute("CombatAttackStartTime") or 0
        if startTime > 0 then
            local elapsed = math.max(0, serverNow - startTime)
            local attackDuration = targetCharacter:GetAttribute("CombatAttackDuration") or 0.3
            -- Each combo action occupies exactly 0.3 seconds, while the
            -- original Prisma3D keyframe timeline is played in full at a
            -- proportionally faster playback rate.
            local progress = math.clamp(elapsed / math.max(attackDuration, 0.001), 0, 1)
            -- Softer acceleration/deceleration, with each strike retaining
            -- its exact 0.30s playback window.
            local easedProgress = progress * progress * (3 - 2 * progress)
            attackElapsed = easedProgress * attackClip.duration
            if elapsed >= attackDuration then
                attackClip = nil
            end
        else
            attackClip = nil
        end
    end

    local movementClip
    local targetHumanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
    local targetRoot = targetCharacter:FindFirstChild("HumanoidRootPart")
    local horizontalSpeed = targetRoot
        and Vector3.new(targetRoot.AssemblyLinearVelocity.X, 0, targetRoot.AssemblyLinearVelocity.Z).Magnitude
        or 0
    local targetMoving = targetHumanoid
        and (targetHumanoid.MoveDirection.Magnitude > 0.08 or horizontalSpeed > 1.2)
    if targetMoving and targetCharacter:GetAttribute("CombatBlocking") ~= true and not attackClip then
        local isCombatRunning = targetHumanoid.WalkSpeed >= 20 or horizontalSpeed >= 18
        movementClip = isCombatRunning and PrismaAnimationData.corrercombate
            or PrismaAnimationData.andarcombate
    end
    local movementElapsed = movementClip and (serverNow % movementClip.duration) or 0

    local blockAlpha = 0
    if targetCharacter:GetAttribute("CombatBlocking") == true then
        local blockStart = targetCharacter:GetAttribute("CombatBlockStartTime") or serverNow
        blockAlpha = smoothstep((serverNow - blockStart) / 0.12)
    else
        local blockEnd = targetCharacter:GetAttribute("CombatBlockEndTime") or 0
        if blockEnd > 0 then
            blockAlpha = 1 - smoothstep((serverNow - blockEnd) / 0.14)
        end
    end

    -- While walking/running with combat equipped, keep Roblox's native
    -- Animate track on the legs. The imported combat locomotion remains upper
    -- body only. Jab/direct/kick deliberately bypass this mask and own all joints.
    local useNativeLegLocomotion = targetMoving
        and attackClip == nil
        and targetCharacter:GetAttribute("CombatBlocking") ~= true
    local lowerBodyJoints = {
        RightHip = true, RightKnee = true, RightAnkle = true,
        LeftHip = true, LeftKnee = true, LeftAnkle = true,
    }

    for jointName, defenderTransform in pairs(COMBAT_DEFENDER_POSE) do
        local joint = joints[jointName]
        local keepRobloxLegAnimation = useNativeLegLocomotion and lowerBodyJoints[jointName]
        if joint and joint.Parent and not keepRobloxLegAnimation then
            local baseTransform = getAttackDelta(entryClip, jointName, entryElapsed)
            local combatPose = baseTransform:Lerp(defenderTransform, blockAlpha)
            if attackClip then
                local attackTransform = getAttackDelta(attackClip, jointName, attackElapsed)
                -- Keep the original 0.30s strike duration, but temper the
                -- pose travel to make the punches and kick less abrupt.
                joint.Transform = combatPose * CFrame.identity:Lerp(attackTransform, 0.82)
            elseif movementClip then
                joint.Transform = combatPose * getAttackDelta(movementClip, jointName, movementElapsed)
            else
                joint.Transform = combatPose
            end
        end
    end
end

-- Animator evaluates its tracks before PreSimulation. Apply imported
-- Prisma3D transforms here so Motor6D.Transform is consumed by the current
-- frame's joint update. RenderStepped/BindToRenderStep is too late for this:
-- writing Transform there can make every custom animation appear frozen.
-- The dash hard override remains isolated inside renderCombatCharacter().
RunService.PreSimulation:Connect(function()
    local serverNow = workspace:GetServerTimeNow()
    for _, targetPlayer in ipairs(Players:GetPlayers()) do
        local targetCharacter = targetPlayer.Character
        if targetCharacter then
            renderCombatCharacter(targetCharacter, serverNow)
        end
    end
    for _, npc in ipairs(CollectionService:GetTagged("TrainingOpponent")) do
        if npc:IsA("Model") and npc.Parent then
            renderCombatCharacter(npc, serverNow)
        end
    end
end)


player.CharacterAdded:Connect(setupCharacter)
if player.Character then
    setupCharacter(player.Character)
end
