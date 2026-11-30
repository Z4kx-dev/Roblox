-- Combat input client: server-authoritative attacks and frontal blocking.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local TOOL_NAME = "Combate"
local requestEvent = ReplicatedStorage:WaitForChild("CombatAttackRequest")
local defenseEvent = ReplicatedStorage:WaitForChild("CombatDefenseRequest")
local activeTool
local activatedConnection
local blocking = false

local function setBlocking(enabled)
	if blocking == enabled then
		return
	end
	blocking = enabled
	defenseEvent:FireServer(enabled)
end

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
	setBlocking(false)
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

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL2 then
		if activeTool and activeTool.Parent == player.Character then
			setBlocking(true)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL2 then
		setBlocking(false)
	end
end)

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	watchCharacter(player.Character)
end
