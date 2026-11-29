--[[
    Movement System
    Double-tap W/A/S/D: directional impulse dash [publish]
    Space / Up: jump
    Left Ctrl / Right Ctrl: toggle sprint

    Procedural animation layer for R6 and R15.
    The poses are blended over the Roblox character Animator and require no uploaded assets.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- MOVEMENT
local WALK_SPEED = 16
local SPRINT_SPEED = 25
local DASH_SPEED = 145
local DASH_DURATION = 0.28
local DASH_COOLDOWN = 0.68
local DOUBLE_TAP_WINDOW = 0.28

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
        if item:IsA("Motor6D") then
            motorMap[item.Name] = item
        end
    end

    sprinting = false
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
    if os.clock() - lastDash < DASH_COOLDOWN then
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
        sprinting = not sprinting
        if humanoid then
            humanoid.WalkSpeed = sprinting and SPRINT_SPEED or WALK_SPEED
        end
        if refreshSprintButton then
            refreshSprintButton()
        end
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
    root.Size = UDim2.fromOffset(174, 60)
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
        53, Color3.fromRGB(255, 174, 74)
    )
    local sprintButton, sprintStroke = makeButton(
        "SprintButton", "🏃", UDim2.new(0, 91, 0.5, 0),
        46, Color3.fromRGB(74, 190, 255)
    )
    local shiftLockButton, shiftLockStroke = makeButton(
        "ShiftLockButton", "🔒", UDim2.new(0, 151, 0.5, 0),
        46, Color3.fromRGB(190, 170, 255)
    )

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
        sprinting = not sprinting
        if humanoid then
            humanoid.WalkSpeed = sprinting and SPRINT_SPEED or WALK_SPEED
        end
        updateSprintVisual()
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
            localDirection = Vector3.new(relative.X, 0, -relative.Z)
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

local function applyPose(pose, weight)
    if weight <= 0 then
        return
    end

    for motor, offset in pairs(pose) do
        -- Animator evaluates before PreSimulation. This adds a clean overlay
        -- to its current pose without accumulating offsets between frames.
        motor.Transform = motor.Transform * CFrame.identity:Lerp(offset, weight)
    end
end

local function addCommonBody(pose, torsoX, torsoZ, headX, rootY)
    addJoint(pose, {"Root", "RootJoint"}, torsoX * 0.30, rootY or 0, torsoZ * 0.30)
    addJoint(pose, {"Waist"}, torsoX, 0, torsoZ, 0, 0, 0)
    addJoint(pose, {"Neck"}, headX or -torsoX * 0.35, 0, -torsoZ * 0.25)
end

local function dashPose(direction, phase)
    local pose = makePose()
    local forward = direction.Z < -0.35
    local backward = direction.Z > 0.35
    local left = direction.X < -0.35
    local right = direction.X > 0.35

    -- Three readable animation beats: compact anticipation, explosive extension,
    -- then a controlled recovery. All joints are posed independently for R6/R15.
    local anticipation = 1 - smoothstep(phase / 0.18)
    local extension = math.sin(math.pi * math.clamp(phase, 0, 1)) ^ 0.62
    local recovery = smoothstep((phase - 0.68) / 0.32)
    local pitch = forward and 1.12 or (backward and -0.78 or 0.20)
    local roll = left and 0.92 or (right and -0.92 or 0)

    addCommonBody(
        pose,
        pitch * (0.78 + extension * 0.22) - anticipation * 0.30 + recovery * 0.18,
        roll * (0.75 + extension * 0.25),
        -pitch * 0.42,
        0
    )

    if forward then
        -- Arms sweep back, one knee drives forward, the other leg trails.
        addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -1.72 + recovery * 0.72, 0.08, -0.24)
        addJoint(pose, {"RightShoulder", "Right Shoulder"}, -1.28 + recovery * 0.62, -0.08, 0.30)
        addJoint(pose, {"LeftHip", "Left Hip"}, 1.18 - recovery * 0.78, 0, 0)
        addJoint(pose, {"RightHip", "Right Hip"}, -0.82 + recovery * 0.60, 0, 0)
    elseif backward then
        addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -0.92, 0, -0.82)
        addJoint(pose, {"RightShoulder", "Right Shoulder"}, -0.92, 0, 0.82)
        addJoint(pose, {"LeftHip", "Left Hip"}, -0.88, 0, 0)
        addJoint(pose, {"RightHip", "Right Hip"}, -0.42, 0, 0)
    elseif left then
        addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -0.55, 0, -1.28)
        addJoint(pose, {"RightShoulder", "Right Shoulder"}, -1.22, 0, 0.48)
        addJoint(pose, {"LeftHip", "Left Hip"}, 0.82, 0, -0.30)
        addJoint(pose, {"RightHip", "Right Hip"}, -0.66, 0, 0.24)
    else
        addJoint(pose, {"LeftShoulder", "Left Shoulder"}, -1.22, 0, -0.48)
        addJoint(pose, {"RightShoulder", "Right Shoulder"}, -0.55, 0, 1.28)
        addJoint(pose, {"LeftHip", "Left Hip"}, -0.66, 0, -0.24)
        addJoint(pose, {"RightHip", "Right Hip"}, 0.82, 0, 0.30)
    end

    -- Stronger limb articulation makes the burst legible even at high speed.
    addJoint(pose, {"LeftElbow"}, -0.92 + recovery * 0.42, 0, 0)
    addJoint(pose, {"RightElbow"}, -0.92 + recovery * 0.42, 0, 0)
    addJoint(pose, {"LeftWrist"}, -0.18 * extension, 0, 0)
    addJoint(pose, {"RightWrist"}, -0.18 * extension, 0, 0)
    addJoint(pose, {"LeftKnee"}, -0.92 * extension + recovery * 0.35, 0, 0)
    addJoint(pose, {"RightKnee"}, -0.78 * extension + recovery * 0.30, 0, 0)
    addJoint(pose, {"LeftAnkle"}, 0.32 * extension, 0, 0)
    addJoint(pose, {"RightAnkle"}, 0.28 * extension, 0, 0)

    return pose
end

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

    if airborne then
        wasAirborne = true
    elseif wasAirborne then
        wasAirborne = false
        landedAt = now
    end

    if isDashing then
        local elapsed = now - dashStarted
        local phase = math.clamp(elapsed / DASH_DURATION, 0, 1)
        local fadeIn = smoothstep(elapsed / DASH_BLEND_IN)
        local fadeOut = smoothstep((DASH_DURATION - elapsed) / DASH_BLEND_OUT)
        applyPose(dashPose(dashLocalDirection, phase), math.min(fadeIn, fadeOut))
    elseif airborne then
        applyPose(jumpPose(rootPart.AssemblyLinearVelocity.Y, now - (landedAt or now)), 1)
    elseif now - landedAt < LANDING_TIME then
        applyPose(landingPose(now - landedAt), 1)
    elseif moving then
        applyPose(locomotionPose(humanoid.WalkSpeed, now), 1)
    end
end)

player.CharacterAdded:Connect(setupCharacter)
if player.Character then
    setupCharacter(player.Character)
end
