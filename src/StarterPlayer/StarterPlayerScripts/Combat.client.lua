-- Combat input client.
-- The server validates the equipped tool and replicates the attack timeline.
-- All clients render the original Prisma3D keyframe curves in Movement.client.lua.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local TOOL_NAME = "Combate"
local REQUEST_NAME = "CombatAttackRequest"

local requestEvent = ReplicatedStorage:WaitForChild(REQUEST_NAME)
local activeTool
local activatedConnection

local function bindTool(tool)
    if not tool:IsA("Tool") or tool.Name ~= TOOL_NAME or activeTool == tool then
        return
    end

    if activatedConnection then
        activatedConnection:Disconnect()
        activatedConnection = nil
    end

    activeTool = tool
    activatedConnection = tool.Activated:Connect(function()
        if tool.Parent == player.Character then
            requestEvent:FireServer()
        end
    end)
end

local function watchCharacter(character)
    activeTool = nil
    if activatedConnection then
        activatedConnection:Disconnect()
        activatedConnection = nil
    end

    character.ChildAdded:Connect(function(child)
        if child:IsA("Tool") then
            bindTool(child)
        end
    end)

    character.ChildRemoved:Connect(function(child)
        if child == activeTool then
            activeTool = nil
            if activatedConnection then
                activatedConnection:Disconnect()
                activatedConnection = nil
            end
        end
    end)

    for _, child in ipairs(character:GetChildren()) do
        bindTool(child)
    end
end

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
    watchCharacter(player.Character)
end
