-- Combat attack sequence (R15)
-- Tool activation works with mouse clicks and mobile taps.
-- Guard stance is supplied by Movement.client.lua while the Tool is equipped.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local TOOL_NAME = "Combate"

local character
local humanoid
local activeTool
local activatedConnection
local sequenceIndex = 0
local attackStartedAt = 0
local attackDuration = 0.46
local attacking = false
local jointMap = {}

local function refreshCharacter(newCharacter)
    character = newCharacter
    humanoid = character:WaitForChild("Humanoid")
    jointMap = {}

    for _, name in ipairs({
        "Root", "Waist", "Neck",
        "RightShoulder", "RightElbow", "RightWrist",
        "LeftShoulder", "LeftElbow", "LeftWrist",
        "RightHip", "RightKnee", "LeftHip", "LeftKnee",
    }) do
        local joint = character:FindFirstChild(name, true)
        if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
            jointMap[name] = joint
        end
    end

    activeTool = nil
    attacking = false
    sequenceIndex = 0
end

local function rad(x, y, z)
    return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

-- Values are additive offsets over the existing guard pose.
-- Each frame has preparation, acceleration/impact and recovery.
local ATTACKS = {
    {
        {t = 0.00, pose = {Root = rad(0, -5, 0), Waist = rad(0, -9, 0), RightShoulder = rad(18, -8, 12), RightElbow = rad(-28, 0, 0), RightWrist = rad(5, 0, 0), LeftShoulder = rad(-5, 0, -3)}},
        {t = 0.20, pose = {Root = rad(0, 3, 0), Waist = rad(-5, 18, 0), RightShoulder = rad(-42, 5, 4), RightElbow = rad(-18, 0, 0), RightWrist = rad(0, 0, 0), LeftShoulder = rad(5, 0, -4)}},
        {t = 0.42, pose = {Root = rad(0, 0, 0), Waist = rad(0, 0, 0), RightShoulder = rad(0, 0, 0), RightElbow = rad(0, 0, 0), RightWrist = rad(0, 0, 0), LeftShoulder = rad(0, 0, 0)}},
        {t = 1.00, pose = {}},
    },
    {
        {t = 0.00, pose = {Root = rad(0, 5, 0), Waist = rad(0, 8, 0), LeftShoulder = rad(16, 8, -12), LeftElbow = rad(-26, 0, 0), LeftWrist = rad(4, 0, 0), RightShoulder = rad(-4, 0, 3)}},
        {t = 0.20, pose = {Root = rad(0, -3, 0), Waist = rad(-5, -18, 0), LeftShoulder = rad(-44, -5, -4), LeftElbow = rad(-16, 0, 0), LeftWrist = rad(0, 0, 0), RightShoulder = rad(5, 0, 4)}},
        {t = 0.42, pose = {Root = rad(0, 0, 0), Waist = rad(0, 0, 0), LeftShoulder = rad(0, 0, 0), LeftElbow = rad(0, 0, 0), LeftWrist = rad(0, 0, 0), RightShoulder = rad(0, 0, 0)}},
        {t = 1.00, pose = {}},
    },
}

local function blendPose(a, b, alpha)
    local result = {}
    for name, target in pairs(b) do
        local source = a[name] or CFrame.identity
        result[name] = source:Lerp(target, alpha)
    end
    for name, source in pairs(a) do
        if b[name] == nil then
            result[name] = source:Lerp(CFrame.identity, alpha)
        end
    end
    return result
end

local function sampleAttack(frames, phase)
    local first = frames[1]
    local last = frames[#frames]

    for i = 1, #frames - 1 do
        if phase <= frames[i + 1].t then
            first = frames[i]
            last = frames[i + 1]
            break
        end
    end

    local span = math.max(last.t - first.t, 0.0001)
    local alpha = math.clamp((phase - first.t) / span, 0, 1)
    alpha = alpha * alpha * (3 - 2 * alpha)
    return blendPose(first.pose, last.pose, alpha)
end

local function beginAttack()
    if not activeTool or not character or not humanoid or humanoid.Health <= 0 then
        return
    end
    if attacking then
        return
    end

    sequenceIndex = sequenceIndex % #ATTACKS + 1
    attackStartedAt = os.clock()
    attacking = true
end

local function bindTool(tool)
    if not tool:IsA("Tool") or tool.Name ~= TOOL_NAME or activeTool == tool then
        return
    end

    activeTool = tool
    if activatedConnection then
        activatedConnection:Disconnect()
        activatedConnection = nil
    end

    activatedConnection = tool.Activated:Connect(beginAttack)
    tool.Unequipped:Connect(function()
        if activeTool == tool then
            activeTool = nil
            attacking = false
            sequenceIndex = 0
        end
    end)
end

local function watchCharacter(newCharacter)
    refreshCharacter(newCharacter)

    newCharacter.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            bindTool(child)
        end
    end)

    for _, child in ipairs(newCharacter:GetChildren()) do
        bindTool(child)
    end
end

RunService.PreSimulation:Connect(function()
    if not attacking then
        return
    end

    if not character or not humanoid or humanoid.Health <= 0 or not activeTool or activeTool.Parent ~= character then
        attacking = false
        return
    end

    local phase = math.clamp((os.clock() - attackStartedAt) / attackDuration, 0, 1)
    local pose = sampleAttack(ATTACKS[sequenceIndex], phase)

    for name, offset in pairs(pose) do
        local joint = jointMap[name]
        if joint and joint.Parent then
            joint.Transform = joint.Transform * offset
        end
    end

    if phase >= 1 then
        attacking = false
    end
end)

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
    watchCharacter(player.Character)
end
