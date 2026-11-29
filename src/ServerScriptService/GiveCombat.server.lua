-- Gives every player the Combat tool. StarterGear keeps it available after respawning.
local Players = game:GetService("Players")

local TOOL_NAME = "Combate"

local function createCombatTool(parent)
    local tool = Instance.new("Tool")
    tool.Name = TOOL_NAME
    tool.ToolTip = "Combate"
    tool.RequiresHandle = false
    tool.CanBeDropped = false
    tool.Parent = parent
    return tool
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
end

Players.PlayerAdded:Connect(setupPlayer)

for _, player in ipairs(Players:GetPlayers()) do
    task.spawn(setupPlayer, player)
end
