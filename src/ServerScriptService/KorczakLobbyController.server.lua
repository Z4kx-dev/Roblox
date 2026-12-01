-- Controle independente do lobby: não depende do carregamento do perfil.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local StarterPlayer=game:GetService("StarterPlayer")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
if Config.RuntimeMode~="Lobby" then return end

Players.CharacterAutoLoads=false
Players.RespawnTime=5
pcall(function() StarterPlayer.DevComputerMovementMode=Enum.DevComputerMovementMode.Scriptable end)
pcall(function() StarterPlayer.DevTouchMovementMode=Enum.DevTouchMovementMode.Scriptable end)
pcall(function() StarterPlayer.CharacterRigType=Enum.HumanoidRigType.R15 end)

local rotate=ReplicatedStorage:FindFirstChild("LobbyRotateAvatar")
if not rotate then
 rotate=Instance.new("RemoteEvent")
 rotate.Name="LobbyRotateAvatar"
 rotate.Parent=ReplicatedStorage
end

local lastRotation=setmetatable({}, {__mode="k"})
local function freeze(player,character)
 character:SetAttribute("KorczakLobbyAvatar",true)
 player:SetAttribute("LobbyMode",true)
 local humanoid=character:WaitForChild("Humanoid",15)
 local root=character:WaitForChild("HumanoidRootPart",15)
 if not humanoid or not root then return end
 humanoid.WalkSpeed=0
 humanoid.JumpPower=0
 humanoid.JumpHeight=0
 humanoid.AutoRotate=false
 humanoid.Sit=false
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false) end)
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing,false) end)
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming,false) end)
 root.Anchored=true
end

local function setup(player)
 player:SetAttribute("LobbyMode",true)
 player.CharacterAdded:Connect(function(character)
  task.spawn(freeze,player,character)
 end)
 if player.Character then task.spawn(freeze,player,player.Character) end

 -- Fallback: se o serviço de perfil demorar ou falhar antes de criar o avatar,
 -- ainda carregamos um personagem imóvel para o lobby não ficar sem modelo.
 task.delay(12,function()
  if player.Parent and not player.Character then
   pcall(function() player:LoadCharacterAsync() end)
  end
 end)
end

rotate.OnServerEvent:Connect(function(player,delta)
 if typeof(delta)~="number" or delta~=delta or math.abs(delta)>0.25 then return end
 local character=player.Character
 if not character or character:GetAttribute("KorczakLobbyAvatar")~=true then return end
 local root=character:FindFirstChild("HumanoidRootPart")
 if not root or not root.Anchored then return end
 local now=os.clock()
 if now-(lastRotation[player] or 0)<1/60 then return end
 lastRotation[player]=now
 local pivot=character:GetPivot()
 -- Aplica o delta ao pivot inteiro em espaço global, preservando posição e inclinação.
 local nextPivot=pivot * CFrame.Angles(0,delta,0)
 character:PivotTo(nextPivot)
end)

Players.PlayerAdded:Connect(setup)
Players.PlayerRemoving:Connect(function(player) lastRotation[player]=nil end)
for _,player in ipairs(Players:GetPlayers()) do task.spawn(setup,player) end
