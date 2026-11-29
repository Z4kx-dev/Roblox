-- Gives every player the Combat tool and applies its stance on the server.
-- Motor6D.C0 replicates to every client, unlike Motor6D.Transform.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TOOL_NAME = "Combate"
local JOINT_WAIT_TIMEOUT = 10

local POSE = {
    RightWrist = {-2.863, 0, -8.83},
    RightElbow = {-69.44, 0, 0},
    RightShoulder = {-73.57, -37.148, 0},
    LeftWrist = {0, 0, 21.266},
    LeftElbow = {-65.681, 0, 0},
    LeftShoulder = {-57.18, -12.492, 44.553},
    Waist = {6.934, -7.438, 0.006},
    Root = {-1.086, 0, 0},
    LeftHip = {-25.217, 0, 0},
    RightHip = {-15.933, 54.545, 0},
    LeftKnee = {25.453, 0, 0},
    RightKnee = {16.545, 0, 0},
    LeftAnkle = {17.472, 0, 0},
    RightAnkle = {0, 0, 0},
    Neck = {-13.026, 0, 0},
}

local function toCFrame(rotation)
    return CFrame.Angles(
        math.rad(rotation[1]),
        math.rad(rotation[2]),
        math.rad(rotation[3])
    )
end

local function createCombatTool(parent)
    local tool = Instance.new("Tool")
    tool.Name = TOOL_NAME
    tool.ToolTip = TOOL_NAME
    tool.RequiresHandle = false
    tool.CanBeDropped = false
    tool.Parent = parent
    return tool
end

local function collectMotors(character)
    local motorByName = {}
    for _, descendant in ipairs(character:GetDescendants()) do
        if descendant:IsA("Motor6D") then
            motorByName[descendant.Name] = descendant
        end
    end
    return motorByName
end

local function setupCharacter(character)
    local humanoid = character:WaitForChild("Humanoid")
    character:WaitForChild("HumanoidRootPart")

    if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
        warn("[Combate] Este sistema de pose exige um personagem R15.")
        return
    end

    -- CharacterAdded can fire before every body joint is available.
    -- Wait for the complete R15 joint set instead of taking an early snapshot.
    local deadline = os.clock() + JOINT_WAIT_TIMEOUT
    local motorByName = collectMotors(character)
    local function allJointsReady()
        for jointName in pairs(POSE) do
            if jointName == "Root" then
                if not motorByName.Root and not motorByName.RootJoint then
                    return false
                end
            elseif not motorByName[jointName] then
                return false
            end
        end
        return true
    end

    while character.Parent and not allJointsReady() and os.clock() < deadline do
        RunService.Heartbeat:Wait()
        motorByName = collectMotors(character)
    end

    if not character.Parent then
        return
    end

    local originalC0 = {}
    local offsets = {}
    local missing = {}

    for jointName, rotation in pairs(POSE) do
        local motorName = jointName
        if jointName == "Root" and not motorByName.Root then
            motorName = "RootJoint"
        end

        local motor = motorByName[motorName]
        if motor then
            originalC0[motor] = motor.C0
            offsets[motor] = toCFrame(rotation)
        else
            table.insert(missing, jointName)
        end
    end

    if #missing > 0 then
        warn("[Combate] Articulacoes R15 ausentes: " .. table.concat(missing, ", "))
    end

    local poseApplied = false

    local function applyCombatPose(enabled)
        if enabled == poseApplied then
            return
        end

        poseApplied = enabled
        for motor, baseC0 in pairs(originalC0) do
            if motor.Parent then
                local offset = enabled and offsets[motor]
                motor.C0 = offset and (baseC0 * offset) or baseC0
            end
        end
    end

    local connection
    connection = RunService.Heartbeat:Connect(function()
        if not character.Parent or humanoid.Health <= 0 then
            applyCombatPose(false)
            connection:Disconnect()
            return
        end

        local equippedTool = character:FindFirstChild(TOOL_NAME)
        applyCombatPose(equippedTool ~= nil and equippedTool:IsA("Tool"))
    end)

    humanoid.Died:Connect(function()
        applyCombatPose(false)
        if connection then
            connection:Disconnect()
        end
    end)
end

local function setupPlayer(player)
    local starterGear = player:WaitForChild("StarterGear")
    local backpack = player:WaitForChild("Backpack")

    if not starterGear:FindFirstChild(TOOL_NAME) then
        createCombatTool(starterGear)
    end

    if not backpack:FindFirstChild(TOOL_NAME) then
        local existing = starterGear:FindFirstChild(TOOL_NAME)
        if existing then
            existing:Clone().Parent = backpack
        else
            createCombatTool(backpack)
        end
    end

    player.CharacterAdded:Connect(function(character)
        task.spawn(setupCharacter, character)
    end)

    if player.Character then
        task.spawn(setupCharacter, player.Character)
    end
end

Players.PlayerAdded:Connect(setupPlayer)

for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(setupPlayer, player)
end
