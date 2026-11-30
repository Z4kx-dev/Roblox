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
local PUNCH_DURATION = 1.00
local attacking = false
local nextPunch = 1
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
    nextPunch = 1
    character:SetAttribute("CombatAttackActive", false)
end

local function rad(x, y, z)
    return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

-- Attack offsets are layered over the exact guard transform only by this
-- combat controller. Locomotion and the separate guard layer are disabled
-- during a punch, preventing animation stacking.
local ATTACKS = {
    {
        {t = 0.00, pose = {}},
        {t = 0.30, pose = {Root = rad(0, 3, 0), Waist = rad(-5, 18, 0), RightShoulder = rad(-42, 5, 4), RightElbow = rad(-18, 0, 0), RightWrist = rad(0, 0, 0), LeftShoulder = rad(5, 0, -4)}},
        {t = 0.82, pose = {Root = rad(0, 0, 0), Waist = rad(0, 0, 0), RightShoulder = rad(0, 0, 0), RightElbow = rad(0, 0, 0), RightWrist = rad(0, 0, 0), LeftShoulder = rad(0, 0, 0)}},
        {t = 1.00, pose = {}},
    },
    {
        {t = 0.00, pose = {}},
        {t = 0.30, pose = {Root = rad(0, -3, 0), Waist = rad(-5, -18, 0), LeftShoulder = rad(-44, -5, -4), LeftElbow = rad(-16, 0, 0), LeftWrist = rad(0, 0, 0), RightShoulder = rad(5, 0, 4)}},
        {t = 0.82, pose = {Root = rad(0, 0, 0), Waist = rad(0, 0, 0), LeftShoulder = rad(0, 0, 0), LeftElbow = rad(0, 0, 0), LeftWrist = rad(0, 0, 0), RightShoulder = rad(0, 0, 0)}},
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

    -- Each click triggers exactly one punch. First click: right punch.
    -- Second click: left punch. Both animations last exactly one second.
    attackStartedAt = os.clock()
    attacking = true
    character:SetAttribute("CombatAttackActive", true)
    character:SetAttribute("CombatAttackIndex", nextPunch)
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
            if character then character:SetAttribute("CombatAttackActive", false) end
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

-- Guard transforms copied from the combat stance layer. During a punch
-- this script writes guard * attack-offset as one complete pose, rather than
-- stacking a second animation controller on top of it.
local GUARD = {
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

local PART_TO_JOINT = {
    righthand = "RightWrist", rightlowerarm = "RightElbow", rightupperarm = "RightShoulder",
    lefthand = "LeftWrist", leftlowerarm = "LeftElbow", leftupperarm = "LeftShoulder",
    uppertorso = "Waist", root = "Root", leftupperleg = "LeftHip",
    rightupperleg = "RightHip", leftlowerleg = "LeftKnee", rightlowerleg = "RightKnee",
    leftfoot = "LeftAnkle", rightfoot = "RightAnkle", head = "Neck",
}

local function getGuardTransform(jointName)
    return GUARD[jointName] or CFrame.identity
end

RunService.PreSimulation:Connect(function()
    if not attacking then return end
    if not character or not humanoid or humanoid.Health <= 0
        or not activeTool or activeTool.Parent ~= character then
        attacking = false
        if character then character:SetAttribute("CombatAttackActive", false) end
        return
    end

    local elapsed = os.clock() - attackStartedAt
    local phase = math.clamp(elapsed / PUNCH_DURATION, 0, 1)
    local attackIndex = character:GetAttribute("CombatAttackIndex") or nextPunch
    local pose = sampleAttack(ATTACKS[attackIndex], phase)

    -- Write a complete combat pose every frame: guard on every joint,
    -- with only the currently animated joints displaced by the punch.
    -- This fully replaces idle/walk/run animation transforms while equipped.
    for name, guardTransform in pairs(GUARD) do
        local joint = jointMap[name]
        if joint and joint.Parent then
            joint.Transform = guardTransform * (pose[name] or CFrame.identity)
        end
    end

    -- Restore guard immediately when the one-second punch animation finishes.
    if elapsed >= PUNCH_DURATION then
        attacking = false
        character:SetAttribute("CombatAttackActive", false)
        nextPunch = attackIndex == 1 and 2 or 1
    end
end)

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
    watchCharacter(player.Character)
end
