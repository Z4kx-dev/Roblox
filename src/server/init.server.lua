-- Mapa de teste inicial: chão, ponto de nascimento e avatar padrão.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

Players.CharacterAutoLoads = true

local oldMap = Workspace:FindFirstChild("TestMap")
if oldMap then
    oldMap:Destroy()
end

local map = Instance.new("Folder")
map.Name = "TestMap"
map.Parent = Workspace

local floor = Instance.new("Part")
floor.Name = "Ground"
floor.Anchored = true
floor.Size = Vector3.new(512, 1, 512)
floor.Position = Vector3.new(0, -0.5, 0)
floor.Material = Enum.Material.Grass
floor.Color = Color3.fromRGB(91, 142, 76)
floor.TopSurface = Enum.SurfaceType.Smooth
floor.BottomSurface = Enum.SurfaceType.Smooth
floor.Parent = map

local spawn = Instance.new("SpawnLocation")
spawn.Name = "PlayerSpawn"
spawn.Anchored = true
spawn.Neutral = true
spawn.AllowTeamChangeOnTouch = false
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Material = Enum.Material.SmoothPlastic
spawn.Color = Color3.fromRGB(65, 170, 255)
spawn.Transparency = 0.15
spawn.Parent = map

Lighting.ClockTime = 14
Lighting.Brightness = 2
Lighting.EnvironmentDiffuseScale = 0.5
Lighting.EnvironmentSpecularScale = 0.35

print("Mapa de teste carregado: chão 512x512 e SpawnLocation.")
