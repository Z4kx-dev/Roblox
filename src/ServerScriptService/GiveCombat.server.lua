-- Server-side combat tool, equipped state, and authoritative attack timeline.
-- Attack attributes replicate to every client; each client applies Motor6D.Transform
-- locally because Motor6D.Transform is not replicated by Roblox.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TOOL_NAME = "Combate"
local ATTACK_EVENT_NAME = "CombatAttackRequest"
local ATTACK_DURATIONS = { [1] = 0.9, [2] = 2.2 }

local attackEvent = ReplicatedStorage:FindFirstChild(ATTACK_EVENT_NAME)
if attackEvent and not attackEvent:IsA("RemoteEvent") then
    attackEvent:Destroy()
    attackEvent = nil
end
if not attackEvent then
    attackEvent = Instance.new("RemoteEvent")
    attackEvent.Name = ATTACK_EVENT_NAME
    attackEvent.Parent = ReplicatedStorage
end

local nextAttackByPlayer = {}
local nextAttackAtByPlayer = {}

local function createCombatTool(parent)
    local tool = Instance.new("Tool")
    tool.Name = TOOL_NAME
    tool.ToolTip = TOOL_NAME
    tool.RequiresHandle = false
    tool.CanBeDropped = false
    tool.Parent = parent
    return tool
end

local function setupCharacter(character)
    local humanoid = character:WaitForChild("Humanoid")
    character:SetAttribute("CombatPoseActive", false)
    character:SetAttribute("CombatAttackActive", false)
    character:SetAttribute("CombatAttackIndex", 1)
    character:SetAttribute("CombatAttackStartTime", 0)
    character:SetAttribute("CombatAttackDuration", ATTACK_DURATIONS[1])
    character:SetAttribute("CombatPoseStartTime", 0)

    if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
        character:SetAttribute("CombatPoseStatus", "RIG_NOT_R15")
        warn("[Combate] O personagem nao esta configurado como R15.")
        return
    end

    character:SetAttribute("CombatPoseStatus", "READY")

    local function updateEquippedState()
        local tool = character:FindFirstChild(TOOL_NAME)
        local equipped = tool ~= nil and tool:IsA("Tool")
        local wasEquipped = character:GetAttribute("CombatPoseActive") == true
        if equipped and not wasEquipped then
            character:SetAttribute("CombatPoseStartTime", workspace:GetServerTimeNow())
        end

        character:SetAttribute("CombatPoseActive", equipped)
        character:SetAttribute("CombatPoseStatus", equipped and "EQUIPPED" or "READY")

        if not equipped then
            character:SetAttribute("CombatAttackActive", false)
            character:SetAttribute("CombatAttackStartTime", 0)
            character:SetAttribute("CombatPoseStartTime", 0)
        end
    end

    character.ChildAdded:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            updateEquippedState()
        end
    end)

    character.ChildRemoved:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            updateEquippedState()
        end
    end)

    updateEquippedState()
end

attackEvent.OnServerEvent:Connect(function(player)
    local character = player.Character
    if not character or character:GetAttribute("CombatPoseActive") ~= true then
        return
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local tool = character:FindFirstChild(TOOL_NAME)
    if not humanoid or humanoid.Health <= 0 or not tool or not tool:IsA("Tool") then
        return
    end

    local now = workspace:GetServerTimeNow()
    local guardStartTime = character:GetAttribute("CombatPoseStartTime") or 0
    if guardStartTime <= 0 or now - guardStartTime < 1.5 then
        return
    end

    local attackIndex = nextAttackByPlayer[player] or 1
    local attackDuration = ATTACK_DURATIONS[attackIndex]
    local nextAllowedAt = nextAttackAtByPlayer[player] or 0
    if now < nextAllowedAt then
        return
    end

    nextAttackByPlayer[player] = attackIndex == 1 and 2 or 1
    nextAttackAtByPlayer[player] = now + attackDuration

    character:SetAttribute("CombatAttackIndex", attackIndex)
    character:SetAttribute("CombatAttackStartTime", now)
    character:SetAttribute("CombatAttackDuration", attackDuration)
    character:SetAttribute("CombatAttackActive", true)

    task.delay(attackDuration, function()
        if player.Character == character
            and character:GetAttribute("CombatAttackStartTime") == now then
            character:SetAttribute("CombatAttackActive", false)
        end
    end)
end)

local function setupPlayer(player)
    local starterGear = player:WaitForChild("StarterGear")
    local backpack = player:WaitForChild("Backpack")

    if not starterGear:FindFirstChild(TOOL_NAME) then
        createCombatTool(starterGear)
    end

    if not backpack:FindFirstChild(TOOL_NAME) then
        local source = starterGear:FindFirstChild(TOOL_NAME)
        if source then
            source:Clone().Parent = backpack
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

Players.PlayerRemoving:Connect(function(player)
    nextAttackByPlayer[player] = nil
    nextAttackAtByPlayer[player] = nil
end)

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(setupPlayer, player)
end
