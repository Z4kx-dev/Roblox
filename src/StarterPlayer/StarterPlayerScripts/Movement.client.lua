--[[
    Movement System
    Double-tap W/A/S/D: directional impulse dash [publish]
    Space / Up: jump
    Left Ctrl / Right Ctrl: toggle sprint

    Procedural animation layer for R6 and R15.
    The poses are blended over the Roblox character Animator and require no uploaded assets.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer

local function isAnimatableJoint(item)
    return item:IsA("Motor6D") or item:IsA("AnimationConstraint")
end

-- MOVEMENT
local WALK_SPEED = 16
local SPRINT_SPEED = 25
local DASH_SPEED = 145
local DASH_DURATION = 0.28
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
local dashLocalDirection = Vector3.zero
local dashWorldDirection = Vector3.zero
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
    dashUntil = 0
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
    dashLocalDirection = localDirection
    dashWorldDirection = worldDirection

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

    -- Hand-built vector-like glyphs keep the controls crisp without image assets.
    dashButton.Text = ""
    iconPart(dashButton, UDim2.new(0.43, 0, 0.17, 0), UDim2.new(0, 8, 0, 17), 24)
    iconPart(dashButton, UDim2.new(0.30, 0, 0.42, 0), UDim2.new(0, 15, 0, 8), -24)
    iconPart(dashButton, UDim2.new(0.43, 0, 0.57, 0), UDim2.new(0, 8, 0, 15), 24)

    sprintButton.Text = ""
    iconPart(sprintButton, UDim2.new(0.59, 0, 0.18, 0), UDim2.fromOffset(7, 7), 0, Color3.fromRGB(245, 248, 255), 7)
    iconPart(sprintButton, UDim2.new(0.43, 0, 0.39, 0), UDim2.fromOffset(7, 16), 28)
    iconPart(sprintButton, UDim2.new(0.27, 0, 0.49, 0), UDim2.fromOffset(14, 5), -25)
    iconPart(sprintButton, UDim2.new(0.47, 0, 0.67, 0), UDim2.fromOffset(15, 5), 42)
    iconPart(sprintButton, UDim2.new(0.26, 0, 0.68, 0), UDim2.fromOffset(13, 5), -48)

    shiftLockButton.Text = ""
    iconPart(shiftLockButton, UDim2.new(0.27, 0, 0.44, 0), UDim2.fromOffset(20, 15), 0, Color3.fromRGB(245, 248, 255), 4)
    iconPart(shiftLockButton, UDim2.new(0.35, 0, 0.20, 0), UDim2.fromOffset(14, 15), 0, Color3.fromRGB(245, 248, 255), 7)
    iconPart(shiftLockButton, UDim2.new(0.42, 0, 0.53, 0), UDim2.fromOffset(4, 6), 0, Color3.fromRGB(43, 49, 62), 2)

    jumpButton.Text = ""
    iconPart(jumpButton, UDim2.new(0.44, 0, 0.25, 0), UDim2.fromOffset(6, 23), 0)
    iconPart(jumpButton, UDim2.new(0.27, 0, 0.22, 0), UDim2.fromOffset(6, 16), -45)
    iconPart(jumpButton, UDim2.new(0.58, 0, 0.22, 0), UDim2.fromOffset(6, 16), 45)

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

-- DASH ANIMATION: authored R15 keyframes -----------------------------------
-- Every keyframe specifies the major R15 joints. Values are Euler angles in radians.
-- The animation is sampled over the dash's normalized lifetime and smoothly
-- interpolated between authored poses. No uploaded animation asset is required.

local function angle(x, y, z)
    return {x or 0, y or 0, z or 0}
end

local DASH_JOINT_ORDER = {
    "Root", "Waist", "Neck",
    "LeftShoulder", "LeftElbow", "LeftWrist",
    "RightShoulder", "RightElbow", "RightWrist",
    "LeftHip", "LeftKnee", "LeftAnkle",
    "RightHip", "RightKnee", "RightAnkle",
}

local DASH_JOINT_ALIASES = {
    Root = {"Root", "RootJoint"},
    Waist = {"Waist"},
    Neck = {"Neck"},
    LeftShoulder = {"LeftShoulder", "Left Shoulder"},
    LeftElbow = {"LeftElbow"},
    LeftWrist = {"LeftWrist"},
    RightShoulder = {"RightShoulder", "Right Shoulder"},
    RightElbow = {"RightElbow"},
    RightWrist = {"RightWrist"},
    LeftHip = {"LeftHip", "Left Hip"},
    LeftKnee = {"LeftKnee"},
    LeftAnkle = {"LeftAnkle"},
    RightHip = {"RightHip", "Right Hip"},
    RightKnee = {"RightKnee"},
    RightAnkle = {"RightAnkle"},
}

local ZERO_ANGLE = {0, 0, 0}

local function dashFrame(time, joints)
    local complete = {}
    for _, jointName in ipairs(DASH_JOINT_ORDER) do
        complete[jointName] = joints[jointName] or ZERO_ANGLE
    end
    return {time = time, joints = complete}
end

local FORWARD_DASH_FRAMES = {
    -- 0.00: compact anticipation, weight gathers beneath the torso.
    dashFrame(0.00, {
        Root = angle(-0.08, 0, 0),
        Waist = angle(0.18, 0, 0),
        Neck = angle(-0.08, 0, 0),
        LeftShoulder = angle(0.18, 0, -0.28),
        LeftElbow = angle(-0.48, 0, 0),
        RightShoulder = angle(0.18, 0, 0.28),
        RightElbow = angle(-0.48, 0, 0),
        LeftHip = angle(-0.30, 0, 0),
        LeftKnee = angle(0.42, 0, 0),
        LeftAnkle = angle(-0.12, 0, 0),
        RightHip = angle(-0.30, 0, 0),
        RightKnee = angle(0.42, 0, 0),
        RightAnkle = angle(-0.12, 0, 0),
    }),
    -- 0.14: the body loads, arms draw back and the driving leg compresses.
    dashFrame(0.14, {
        Root = angle(0.16, 0, 0),
        Waist = angle(0.48, 0, 0),
        Neck = angle(-0.25, 0, 0),
        LeftShoulder = angle(-0.92, 0, -0.22),
        LeftElbow = angle(-1.02, 0, 0),
        LeftWrist = angle(-0.12, 0, 0),
        RightShoulder = angle(-0.78, 0, 0.26),
        RightElbow = angle(-0.92, 0, 0),
        RightWrist = angle(-0.12, 0, 0),
        LeftHip = angle(0.78, 0, 0),
        LeftKnee = angle(-0.52, 0, 0),
        LeftAnkle = angle(0.22, 0, 0),
        RightHip = angle(-0.48, 0, 0),
        RightKnee = angle(0.72, 0, 0),
        RightAnkle = angle(-0.18, 0, 0),
    }),
    -- 0.38: explosive extension, one knee drives while the opposite leg trails.
    dashFrame(0.38, {
        Root = angle(0.20, 0, 0),
        Waist = angle(0.92, 0, 0),
        Neck = angle(-0.42, 0, 0),
        LeftShoulder = angle(-1.58, 0.08, -0.18),
        LeftElbow = angle(-0.88, 0, 0),
        LeftWrist = angle(-0.22, 0, 0),
        RightShoulder = angle(-1.28, -0.06, 0.30),
        RightElbow = angle(-0.78, 0, 0),
        RightWrist = angle(-0.18, 0, 0),
        LeftHip = angle(1.12, 0, 0),
        LeftKnee = angle(-0.86, 0, 0),
        LeftAnkle = angle(0.34, 0, 0),
        RightHip = angle(-0.76, 0, 0),
        RightKnee = angle(-0.32, 0, 0),
        RightAnkle = angle(0.24, 0, 0),
    }),
    -- 0.72: streamlined travel pose, limbs begin returning to neutral.
    dashFrame(0.72, {
        Root = angle(0.10, 0, 0),
        Waist = angle(0.58, 0, 0),
        Neck = angle(-0.26, 0, 0),
        LeftShoulder = angle(-1.12, 0, -0.12),
        LeftElbow = angle(-0.72, 0, 0),
        RightShoulder = angle(-1.02, 0, 0.18),
        RightElbow = angle(-0.68, 0, 0),
        LeftHip = angle(0.62, 0, 0),
        LeftKnee = angle(-0.42, 0, 0),
        LeftAnkle = angle(0.18, 0, 0),
        RightHip = angle(-0.38, 0, 0),
        RightKnee = angle(-0.18, 0, 0),
        RightAnkle = angle(0.12, 0, 0),
    }),
    -- 1.00: balanced recovery.
    dashFrame(1.00, {}),
}

local BACKWARD_DASH_FRAMES = {
    dashFrame(0.00, {
        Root = angle(0.06, 0, 0),
        Waist = angle(-0.12, 0, 0),
        Neck = angle(0.10, 0, 0),
        LeftShoulder = angle(-0.12, 0, -0.24),
        LeftElbow = angle(-0.34, 0, 0),
        RightShoulder = angle(-0.12, 0, 0.24),
        RightElbow = angle(-0.34, 0, 0),
        LeftHip = angle(0.18, 0, 0),
        LeftKnee = angle(0.28, 0, 0),
        RightHip = angle(0.18, 0, 0),
        RightKnee = angle(0.28, 0, 0),
    }),
    dashFrame(0.14, {
        Root = angle(-0.12, 0, 0),
        Waist = angle(-0.54, 0, 0),
        Neck = angle(0.32, 0, 0),
        LeftShoulder = angle(0.72, 0, -0.42),
        LeftElbow = angle(-0.92, 0, 0),
        RightShoulder = angle(0.72, 0, 0.42),
        RightElbow = angle(-0.92, 0, 0),
        LeftHip = angle(-0.58, 0, 0),
        LeftKnee = angle(0.68, 0, 0),
        LeftAnkle = angle(-0.22, 0, 0),
        RightHip = angle(-0.34, 0, 0),
        RightKnee = angle(0.42, 0, 0),
        RightAnkle = angle(-0.16, 0, 0),
    }),
    dashFrame(0.38, {
        Root = angle(-0.18, 0, 0),
        Waist = angle(-0.78, 0, 0),
        Neck = angle(0.42, 0, 0),
        LeftShoulder = angle(1.02, 0, -0.68),
        LeftElbow = angle(-1.02, 0, 0),
        LeftWrist = angle(0.12, 0, 0),
        RightShoulder = angle(1.02, 0, 0.68),
        RightElbow = angle(-1.02, 0, 0),
        RightWrist = angle(0.12, 0, 0),
        LeftHip = angle(-0.82, 0, 0),
        LeftKnee = angle(0.88, 0, 0),
        LeftAnkle = angle(-0.28, 0, 0),
        RightHip = angle(-0.48, 0, 0),
        RightKnee = angle(0.62, 0, 0),
        RightAnkle = angle(-0.20, 0, 0),
    }),
    dashFrame(0.72, {
        Root = angle(-0.10, 0, 0),
        Waist = angle(-0.48, 0, 0),
        Neck = angle(0.24, 0, 0),
        LeftShoulder = angle(0.62, 0, -0.30),
        LeftElbow = angle(-0.68, 0, 0),
        RightShoulder = angle(0.62, 0, 0.30),
        RightElbow = angle(-0.68, 0, 0),
        LeftHip = angle(-0.42, 0, 0),
        LeftKnee = angle(0.48, 0, 0),
        RightHip = angle(-0.28, 0, 0),
        RightKnee = angle(0.34, 0, 0),
    }),
    dashFrame(1.00, {}),
}

local LEFT_DASH_FRAMES = {
    dashFrame(0.00, {
        Root = angle(0, 0, 0.06),
        Waist = angle(0, 0, 0.14),
        Neck = angle(0, 0, -0.04),
        LeftShoulder = angle(0.10, 0, -0.20),
        LeftElbow = angle(-0.34, 0, 0),
        RightShoulder = angle(0.10, 0, 0.20),
        RightElbow = angle(-0.34, 0, 0),
        LeftHip = angle(-0.12, 0, -0.08),
        LeftKnee = angle(0.28, 0, 0),
        RightHip = angle(-0.12, 0, 0.08),
        RightKnee = angle(0.28, 0, 0),
    }),
    dashFrame(0.14, {
        Root = angle(0, 0, 0.24),
        Waist = angle(0, 0, 0.58),
        Neck = angle(0, 0, -0.18),
        LeftShoulder = angle(-0.62, 0, -0.88),
        LeftElbow = angle(-0.82, 0, 0),
        LeftWrist = angle(-0.12, 0, 0),
        RightShoulder = angle(-0.92, 0, 0.48),
        RightElbow = angle(-0.72, 0, 0),
        RightWrist = angle(-0.10, 0, 0),
        LeftHip = angle(0.42, 0, -0.34),
        LeftKnee = angle(-0.42, 0, 0),
        LeftAnkle = angle(0.18, 0, 0),
        RightHip = angle(-0.54, 0, 0.22),
        RightKnee = angle(0.62, 0, 0),
        RightAnkle = angle(-0.16, 0, 0),
    }),
    dashFrame(0.38, {
        Root = angle(0, 0, 0.30),
        Waist = angle(0, 0, 0.76),
        Neck = angle(0, 0, -0.24),
        LeftShoulder = angle(-0.42, 0, -1.38),
        LeftElbow = angle(-0.94, 0, 0),
        LeftWrist = angle(-0.20, 0, 0),
        RightShoulder = angle(-1.34, 0, 0.58),
        RightElbow = angle(-0.82, 0, 0),
        RightWrist = angle(-0.14, 0, 0),
        LeftHip = angle(0.78, 0, -0.42),
        LeftKnee = angle(-0.72, 0, 0),
        LeftAnkle = angle(0.26, 0, 0),
        RightHip = angle(-0.72, 0, 0.30),
        RightKnee = angle(0.48, 0, 0),
        RightAnkle = angle(-0.18, 0, 0),
    }),
    dashFrame(0.72, {
        Root = angle(0, 0, 0.18),
        Waist = angle(0, 0, 0.48),
        Neck = angle(0, 0, -0.14),
        LeftShoulder = angle(-0.34, 0, -0.92),
        LeftElbow = angle(-0.66, 0, 0),
        RightShoulder = angle(-0.88, 0, 0.36),
        RightElbow = angle(-0.62, 0, 0),
        LeftHip = angle(0.42, 0, -0.26),
        LeftKnee = angle(-0.34, 0, 0),
        RightHip = angle(-0.42, 0, 0.18),
        RightKnee = angle(0.32, 0, 0),
    }),
    dashFrame(1.00, {}),
}

local function mirrorDashFrames(frames)
    local mirrored = {}
    local swap = {
        LeftShoulder = "RightShoulder", RightShoulder = "LeftShoulder",
        LeftElbow = "RightElbow", RightElbow = "LeftElbow",
        LeftWrist = "RightWrist", RightWrist = "LeftWrist",
        LeftHip = "RightHip", RightHip = "LeftHip",
        LeftKnee = "RightKnee", RightKnee = "LeftKnee",
        LeftAnkle = "RightAnkle", RightAnkle = "LeftAnkle",
    }

    for _, frame in ipairs(frames) do
        local joints = {}
        for _, jointName in ipairs(DASH_JOINT_ORDER) do
            local targetName = swap[jointName] or jointName
            local value = frame.joints[jointName]
            joints[targetName] = angle(value[1], -value[2], -value[3])
        end
        table.insert(mirrored, dashFrame(frame.time, joints))
    end
    return mirrored
end

local RIGHT_DASH_FRAMES = mirrorDashFrames(LEFT_DASH_FRAMES)

local function dashPose(direction, phase)
    local frames
    if direction.Z < -0.35 then
        frames = FORWARD_DASH_FRAMES
    elseif direction.Z > 0.35 then
        frames = BACKWARD_DASH_FRAMES
    elseif direction.X < 0 then
        frames = LEFT_DASH_FRAMES
    else
        frames = RIGHT_DASH_FRAMES
    end

    local fromFrame = frames[1]
    local toFrame = frames[#frames]

    for index = 1, #frames - 1 do
        if phase <= frames[index + 1].time then
            fromFrame = frames[index]
            toFrame = frames[index + 1]
            break
        end
    end

    local span = math.max(toFrame.time - fromFrame.time, 0.0001)
    local alpha = smoothstep((phase - fromFrame.time) / span)
    local pose = makePose()

    for _, jointName in ipairs(DASH_JOINT_ORDER) do
        local a = fromFrame.joints[jointName]
        local b = toFrame.joints[jointName]
        local x = a[1] + (b[1] - a[1]) * alpha
        local y = a[2] + (b[2] - a[2]) * alpha
        local z = a[3] + (b[3] - a[3]) * alpha
        local motor = findMotor(table.unpack(DASH_JOINT_ALIASES[jointName]))
        if motor then
            pose[motor] = CFrame.Angles(x, y, z)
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
        local falloff = (1 - phase) ^ 1.45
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

    if isDashing then
        local elapsed = now - dashStarted
        local phase = math.clamp(elapsed / DASH_DURATION, 0, 1)
        local fadeIn = smoothstep(elapsed / DASH_BLEND_IN)
        local fadeOut = smoothstep((DASH_DURATION - elapsed) / DASH_BLEND_OUT)
        applyPose(dashPose(dashLocalDirection, phase), math.min(fadeIn, fadeOut), true)
    elseif airborne then
        applyPose(jumpPose(rootPart.AssemblyLinearVelocity.Y, now - (landedAt or now)), 1)
    elseif now - landedAt < LANDING_TIME then
        applyPose(landingPose(now - landedAt), 1)
    elseif moving then
        applyPose(locomotionPose(humanoid.WalkSpeed, now), 1)
    end


end)


-- COMBAT POSE + FBX SNAPSHOT ATTACKS -----------------------------------------
-- The supplied FBX files contain static R15 mesh snapshots, not animation
-- curves. Their per-part rigid transforms were extracted and converted into
-- these two attack poses. The client interpolates between the guard and each
-- snapshot, using server-synchronized timestamps so every player sees it.

local combatJointCache = setmetatable({}, { __mode = "k" })

local COMBAT_GUARD_POSE = {
    Root = CFrame.new(0, 0, 0, 0, -0.077989609, 0, 0.996954172),
    Waist = CFrame.new(0, 0, 0, -0.060340521, 0.064745169, 0.003977955, 0.9960679),
    Neck = CFrame.identity,

    RightShoulder = CFrame.new(0, 0, 0, 0.56762576, 0.255107542, -0.19074136, 0.759169857),
    RightElbow = CFrame.new(0, 0, 0, 0.569564409, 0.000000417, 0.000000339, 0.821946704),
    RightWrist = CFrame.new(0, 0, 0, 0.024909224, 0.001922655, -0.076956641, 0.99672138),

    LeftShoulder = CFrame.new(0, 0, 0, 0.476406286, -0.091923727, 0.282699452, 0.827446735),
    LeftElbow = CFrame.new(0, 0, 0, 0.542301116, -0.000000183, -0.000000492, 0.840184206),
    LeftWrist = CFrame.new(0, 0, 0, -0.000000268, 0.000000151, 0.184517767, 0.982829178),

    RightHip = CFrame.new(0, 0, 0, 0.123184002, -0.453800461, 0.063504908, 0.880260172),
    LeftHip = CFrame.new(0, 0, 0, 0.218291682, -0.000000015, 0.000000004, 0.97588357),
    RightKnee = CFrame.new(0, 0, 0, -0.143883289, 0.00000003, -0.000000313, 0.989594664),
    LeftKnee = CFrame.new(0, 0, 0, -0.220297614, -0.000000044, 0.000000004, 0.975432705),
    RightAnkle = CFrame.identity,
    LeftAnkle = CFrame.new(0, 0, 0, -0.151884463, -0.000000009, -0.000000012, 0.988398255),
}


-- ORIGINAL PRISMA3D ANIMATION CURVES ----------------------------------------
-- Prisma stores localEulerAnglesHint in degrees; CFrame.Angles requires radians.
-- The source rig's forward axis is +Z, while Roblox forward is -Z. [publish]

local CombatAnimationData = require(script.Parent:WaitForChild("CombatAnimationData"))

local COMBAT_JOINT_NAMES = {}
for jointName in pairs(COMBAT_GUARD_POSE) do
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

local function renderCombatCharacter(targetCharacter, serverNow)
    local equipped = targetCharacter:GetAttribute("CombatPoseActive") == true
        or targetCharacter:FindFirstChild("Combate") ~= nil
    if not equipped then
        return
    end

    local joints = getCombatJoints(targetCharacter)
    local clip
    local elapsed = 0
    if targetCharacter:GetAttribute("CombatAttackActive") == true then
        local attackIndex = targetCharacter:GetAttribute("CombatAttackIndex") or 1
        local startTime = targetCharacter:GetAttribute("CombatAttackStartTime") or 0
        clip = CombatAnimationData[attackIndex == 1 and "punch1" or "punch2"]
        if startTime > 0 then
            elapsed = math.max(0, serverNow - startTime)
        else
            clip = nil
        end
        if clip and elapsed > clip.duration then
            clip = nil
        end
    end

    local guardStartTime = targetCharacter:GetAttribute("CombatPoseStartTime")
    if not guardStartTime or guardStartTime <= 0 then
        guardStartTime = serverNow
    end
    local guardAlpha = smoothstep((serverNow - guardStartTime) / 1.5)

    for jointName, guardTransform in pairs(COMBAT_GUARD_POSE) do
        local joint = joints[jointName]
        if joint and joint.Parent then
            if clip then
                joint.Transform = guardTransform * getAttackDelta(clip, jointName, elapsed)
            else
                joint.Transform = CFrame.identity:Lerp(guardTransform, guardAlpha)
            end
        end
    end
end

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
