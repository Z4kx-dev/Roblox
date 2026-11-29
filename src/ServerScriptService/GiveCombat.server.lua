-- Server-authoritative diagnostic Combat stance for the R15 rig.
-- This test deliberately spreads both arms so it is immediately obvious whether
-- the server detects the equipped Tool and can modify the character Motor6Ds.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TOOL_NAME = "Combate"
local JOINT_WAIT_TIMEOUT = 10

-- Diagnostic pose: arms extended sideways, elbows slightly bent.
-- Right and left shoulder rotations are mirrored around the torso.
local TEST_POSE = {
    RightShoulder = {0, 0, 90},
    LeftShoulder = {0, 0, -90},
    RightElbow = {0, 0, -12},
    LeftElbow = {0, 0, 12},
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
        warn("[Combate TESTE] Personagem nao e R15.")
        return
    end

    -- Wait only for the four joints used by this unmistakable test pose.
    local required = {"RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow"}
    local deadline = os.clock() + JOINT_WAIT_TIMEOUT
    local motors = collectMotors(character)

    local function jointsReady()
        for _, name in ipairs(required) do
            if not motors[name] then
                return false
            end
        end
        return true
    end

    while character.Parent and not jointsReady() and os.clock() < deadline do
        RunService.Heartbeat:Wait()
        motors = collectMotors(character)
    end

    if not character.Parent then
        return
    end

    local originals = {}
    local offsets = {}
    for _, name in ipairs(required) do
        local motor = motors[name]
        if motor then
            originals[motor] = motor.C0
            offsets[motor] = toCFrame(TEST_POSE[name])
        else
            warn("[Combate TESTE] Articulacao R15 nao encontrada: " .. name)
        end
    end

    if #required ~= 4 or next(offsets) == nil then
        warn("[Combate TESTE] Nenhuma articulacao valida para a pose.")
        return
    end

    local applied = false

    local function applyTestPose(enabled)
        if enabled == applied then
            return
        end
        applied = enabled

        for motor, originalC0 in pairs(originals) do
            if motor.Parent then
                motor.C0 = enabled and (originalC0 * offsets[motor]) or originalC0
            end
        end

        character:SetAttribute("CombatPoseTestApplied", enabled)
        print("[Combate TESTE] Pose de bracos abertos: " .. (enabled and "APLICADA" or "REMOVIDA"))
    end

    local function isCombatEquipped()
        local tool = character:FindFirstChild(TOOL_NAME)
        return tool ~= nil and tool:IsA("Tool")
    end

    -- Child events provide immediate equip/unequip detection. Heartbeat is a
    -- fallback in case the Tool was already parented before the listeners ran.
    character.ChildAdded:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            applyTestPose(true)
        end
    end)

    character.ChildRemoved:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            applyTestPose(false)
        end
    end)

    local connection
    connection = RunService.Heartbeat:Connect(function()
        if not character.Parent or humanoid.Health <= 0 then
            applyTestPose(false)
            connection:Disconnect()
            return
        end
        applyTestPose(isCombatEquipped())
    end)

    humanoid.Died:Connect(function()
        applyTestPose(false)
        if connection then
            connection:Disconnect()
        end
    end)

    print("[Combate TESTE] Rig pronto. Juntas encontradas: " .. tostring(#required))
    applyTestPose(isCombatEquipped())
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
