-- Server-side Combat tool and replicated equipped state.
-- The actual pose is applied by each client through Motor6D.Transform,
-- after the Animator updates, so every player sees the same stance.

local Players = game:GetService("Players")

local TOOL_NAME = "Combate"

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

    if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
        character:SetAttribute("CombatPoseStatus", "RIG_NOT_R15")
        warn("[Combate] O personagem nao esta configurado como R15.")
        return
    end

    character:SetAttribute("CombatPoseStatus", "READY")

    local function updateEquippedState()
        local tool = character:FindFirstChild(TOOL_NAME)
        local equipped = tool ~= nil and tool:IsA("Tool")
        character:SetAttribute("CombatPoseActive", equipped)
        character:SetAttribute("CombatPoseStatus", equipped and "EQUIPPED" or "READY")
    end

    character.ChildAdded:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            updateEquippedState()
            child.Equipped:Connect(updateEquippedState)
            child.Unequipped:Connect(updateEquippedState)
        end
    end)

    character.ChildRemoved:Connect(function(child)
        if child:IsA("Tool") and child.Name == TOOL_NAME then
            character:SetAttribute("CombatPoseActive", false)
            character:SetAttribute("CombatPoseStatus", "READY")
        end
    end)

    updateEquippedState()
end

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

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(setupPlayer, player)
end
