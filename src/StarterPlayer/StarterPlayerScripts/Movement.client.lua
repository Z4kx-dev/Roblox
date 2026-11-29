--[[
    Movement System
    Controls:
      Double-tap W/A/S/D: directional dash
      Space / Up: jump
      Left Ctrl / Right Ctrl: toggle sprint
    Supports R6 and R15. Procedural additive animations require no uploaded assets.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

-- CONFIGURATION
local WALK_SPEED = 16
local SPRINT_SPEED = 25
local DASH_SPEED = 72
local DASH_DURATION = 0.24
local DASH_COOLDOWN = 0.65
local DOUBLE_TAP_WINDOW = 0.28

local character
local humanoid
local rootPart
local animator
local sprinting = false
local lastTap = {}
local lastDash = 0
local dashUntil = 0
local dashLocalDirection = Vector3.zero
local motorMap = {}

local DASH_KEYS = {
    [Enum.KeyCode.W] = Vector3.new(0, 0, -1),
    [Enum.KeyCode.A] = Vector3.new(-1, 0, 0),
    [Enum.KeyCode.S] = Vector3.new(0, 0, 1),
    [Enum.KeyCode.D] = Vector3.new(1, 0, 0),
}

local function getMotor(...)
    for _, name in ipairs({...}) do
        local motor = motorMap[name]
        if motor then
            return motor
        end
    end
    return nil
end

local function rotateMotor(motor, x, y, z)
    if motor then
        motor.Transform = motor.Transform * CFrame.Angles(x, y, z)
    end
end

local function setupCharacter(newCharacter)
    character = newCharacter
    humanoid = character:WaitForChild("Humanoid")
    rootPart = character:WaitForChild("HumanoidRootPart")
    animator = humanoid:WaitForChild("Animator")

    motorMap = {}
    for _, descendant in ipairs(character:GetDescendants()) do
        if descendant:IsA("Motor6D") then
            motorMap[descendant.Name] = descendant
        end
    end

    sprinting = false
    humanoid.WalkSpeed = WALK_SPEED
    humanoid.UseJumpPower = true
end

local function getDashWorldDirection(localDirection)
    if not rootPart then
        return Vector3.zero
    end

    local cf = rootPart.CFrame
    local direction =
        cf.LookVector * -localDirection.Z +
        cf.RightVector * localDirection.X

    direction = Vector3.new(direction.X, 0, direction.Z)
    if direction.Magnitude > 0 then
        return direction.Unit
    end
    return Vector3.zero
end

local function performDash(key)
    if not humanoid or not rootPart then return end
    if os.clock() - lastDash < DASH_COOLDOWN then return end

    local localDirection = DASH_KEYS[key]
    if not localDirection then return end

    local worldDirection = getDashWorldDirection(localDirection)
    if worldDirection.Magnitude == 0 then return end

    lastDash = os.clock()
    dashUntil = lastDash + DASH_DURATION
    dashLocalDirection = localDirection

    local currentY = rootPart.AssemblyLinearVelocity.Y
    rootPart.AssemblyLinearVelocity =
        worldDirection * DASH_SPEED + Vector3.new(0, currentY, 0)
end

local function onCharacterInput(input, processed)
    if processed then return end

    if input.KeyCode == Enum.KeyCode.LeftControl
        or input.KeyCode == Enum.KeyCode.RightControl then
        sprinting = not sprinting
        if humanoid then
            humanoid.WalkSpeed = sprinting and SPRINT_SPEED or WALK_SPEED
        end
        return
    end

    if input.KeyCode == Enum.KeyCode.Space
        or input.KeyCode == Enum.KeyCode.Up then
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
            performDash(input.KeyCode)
        else
            lastTap[input.KeyCode] = now
        end
    end
end

UserInputService.InputBegan:Connect(onCharacterInput)

-- Apply additive procedural poses after the default Animator evaluates.
RunService.PreSimulation:Connect(function()
    if not character or not humanoid or humanoid.Health <= 0 then
        return
    end

    local now = os.clock()
    local moving = humanoid.MoveDirection.Magnitude > 0.08
    local airborne = humanoid.FloorMaterial == Enum.Material.Air
    local isDashing = now < dashUntil

    local root = getMotor("Root", "RootJoint")
    local waist = getMotor("Waist")
    local neck = getMotor("Neck")
    local leftShoulder = getMotor("LeftShoulder", "Left Shoulder")
    local rightShoulder = getMotor("RightShoulder", "Right Shoulder")
    local leftHip = getMotor("LeftHip", "Left Hip")
    local rightHip = getMotor("RightHip", "Right Hip")

    if isDashing then
        local forward = dashLocalDirection.Z < 0
        local backward = dashLocalDirection.Z > 0
        local sideways = dashLocalDirection.X ~= 0

        local lean = forward and -0.55 or (backward and 0.45 or 0.12)
        local sideLean = sideways and -dashLocalDirection.X * 0.5 or 0

        rotateMotor(root, lean * 0.35, 0, sideLean * 0.35)
        rotateMotor(waist, lean, 0, sideLean)
        rotateMotor(neck, -lean * 0.35, 0, -sideLean * 0.3)
        rotateMotor(leftShoulder, -0.8, 0, -0.35)
        rotateMotor(rightShoulder, -0.8, 0, 0.35)
        rotateMotor(leftHip, 0.45, 0, 0)
        rotateMotor(rightHip, -0.35, 0, 0)

    elseif airborne then
        -- Jump / falling pose
        local verticalSpeed = rootPart.AssemblyLinearVelocity.Y
        local jumpLean = verticalSpeed > 0 and -0.18 or 0.22

        rotateMotor(root, jumpLean * 0.35, 0, 0)
        rotateMotor(waist, jumpLean, 0, 0)
        rotateMotor(neck, -jumpLean * 0.5, 0, 0)
        rotateMotor(leftShoulder, -1.0, 0, -0.18)
        rotateMotor(rightShoulder, -1.0, 0, 0.18)
        rotateMotor(leftHip, 0.55, 0, 0)
        rotateMotor(rightHip, 0.55, 0, 0)

    elseif moving and sprinting then
        -- Running cycle
        local speed = math.max(humanoid.WalkSpeed, 1)
        local phase = now * (speed * 0.62)
        local swing = math.sin(phase) * 0.8
        local bob = math.abs(math.cos(phase)) * 0.08

        rotateMotor(root, 0.12 + bob, 0, 0)
        rotateMotor(waist, 0.08, 0, 0)
        rotateMotor(leftShoulder, swing, 0, -0.08)
        rotateMotor(rightShoulder, -swing, 0, 0.08)
        rotateMotor(leftHip, -swing, 0, 0)
        rotateMotor(rightHip, swing, 0, 0)
    end
end)

player.CharacterAdded:Connect(setupCharacter)
if player.Character then
    setupCharacter(player.Character)
end
