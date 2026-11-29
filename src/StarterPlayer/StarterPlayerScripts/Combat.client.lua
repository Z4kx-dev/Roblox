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
local attackStartedAt = 0
local PUNCH_DURATION = 0.30
local RECOVERY_DURATION = 0.40
local COMBO_DURATION = PUNCH_DURATION * 2 + RECOVERY_DURATION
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
        {t = 1.00, pose = {LeftShoulder = rad(-16, -2, -3), LeftElbow = rad(-12, 0, 0), LeftWrist = rad(2, 0, 0), Waist = rad(-2, -3, 0)}},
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

    -- One activation runs the complete 1-second combo:
    -- punch 1 (0.30s), punch 2 (0.30s), recovery to guard (0.40s).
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

    local elapsed = math.clamp(os.clock() - attackStartedAt, 0, COMBO_DURATION)
    local pose

    if elapsed < PUNCH_DURATION then
        -- Punch 1: 0.00s to 0.30s.
        pose = sampleAttack(ATTACKS[1], elapsed / PUNCH_DURATION)
    elseif elapsed < PUNCH_DURATION * 2 then
        -- Punch 2: 0.30s to 0.60s.
        pose = sampleAttack(ATTACKS[2], (elapsed - PUNCH_DURATION) / PUNCH_DURATION)
    else
        -- Final 0.40s: smoothly release the second punch back to the guard pose.
        local finalPunchPose = sampleAttack(ATTACKS[2], 1)
        local recoveryAlpha = math.clamp(
            (elapsed - PUNCH_DURATION * 2) / RECOVERY_DURATION,
            0,
            1
        )
        recoveryAlpha = recoveryAlpha * recoveryAlpha * (3 - 2 * recoveryAlpha)
        pose = {}
        for name, offset in pairs(finalPunchPose) do
            pose[name] = offset:Lerp(CFrame.identity, recoveryAlpha)
        end
    end

    for name, offset in pairs(pose) do
        local joint = jointMap[name]
        if joint and joint.Parent then
            joint.Transform = joint.Transform * offset
        end
    end

    if elapsed >= COMBO_DURATION then
        attacking = false
    end
end)

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
    watchCharacter(player.Character)
end
