-- Inicialização do lobby, avatar R15, perfil e remotes do Korczak World.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local Workspace=game:GetService("Workspace")
local Lighting=game:GetService("Lighting")
local StarterPlayer=game:GetService("StarterPlayer")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
if Config.RuntimeMode~="Lobby" then return end
Players.CharacterAutoLoads=false
Players.RespawnTime=5
pcall(function() StarterPlayer.CharacterRigType=Enum.HumanoidRigType.R15 end)
local function remote(name,class)
 local item=ReplicatedStorage:FindFirstChild(name)
 if item and not item:IsA(class) then item:Destroy(); item=nil end
 if not item then item=Instance.new(class); item.Name=name; item.Parent=ReplicatedStorage end
 return item
end
local getProfile=remote("LobbyGetProfile","RemoteFunction")
local saveNotes=remote("LobbySaveNotes","RemoteEvent")
local allocateStat=remote("LobbyAllocateStat","RemoteEvent")
local applyOutfit=remote("LobbyApplyOutfit","RemoteEvent")
local profileUpdated=remote("LobbyProfileUpdated","RemoteEvent")
local feedback=remote("LobbyActionFeedback","RemoteEvent")
local gameplayAction=remote("KorczakGameplayAction","RemoteEvent")
local getCatalog=remote("KorczakGetCatalog","RemoteFunction")
local rotateAvatar=remote("LobbyRotateAvatar","RemoteEvent")
local Profiles=require(script.Parent:WaitForChild("KorczakWorldProfileService"))
local Gameplay=require(script.Parent:WaitForChild("KorczakGameplayService"))
local function part(parent,name,size,cf,color,material,shape)
 local p=Instance.new("Part"); p.Name=name; p.Size=size; p.CFrame=cf; p.Anchored=true
 p.CanCollide=true; p.CanTouch=false; p.Material=material; p.Color=color
 if shape then p.Shape=shape end; p.Parent=parent; return p
end
local function buildStage()
 local old=Workspace:FindFirstChild("KorczakLobbyStage"); if old then old:Destroy() end
 local folder=Instance.new("Folder"); folder.Name="KorczakLobbyStage"; folder.Parent=Workspace
 local floor=Workspace:FindFirstChild("Platform")
 if not floor then floor=part(Workspace,"Platform",Vector3.new(500,1,500),CFrame.new(0,-.5,0),Color3.fromRGB(24,29,41),Enum.Material.Slate) end
 floor.Anchored=true; floor.Size=Vector3.new(500,1,500); floor.Position=Vector3.new(0,-.5,0)
 floor.Material=Enum.Material.Slate; floor.Color=Color3.fromRGB(24,29,41)
 part(folder,"AvatarPedestal",Vector3.new(1.2,28,28),CFrame.new(0,.65,0)*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(43,51,69),Enum.Material.Metal,Enum.PartType.Cylinder)
 part(folder,"PedestalTrim",Vector3.new(.22,29.4,29.4),CFrame.new(0,1.31,0)*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(177,145,91),Enum.Material.Neon,Enum.PartType.Cylinder)
 part(folder,"PedestalTop",Vector3.new(.16,26.6,26.6),CFrame.new(0,1.48,0)*CFrame.Angles(0,0,math.rad(90)),Color3.fromRGB(54,62,80),Enum.Material.Slate,Enum.PartType.Cylinder)
 local spawn=Workspace:FindFirstChild("PlayerSpawn")
 if not spawn or not spawn:IsA("SpawnLocation") then
  if spawn then spawn:Destroy() end; spawn=Instance.new("SpawnLocation"); spawn.Name="PlayerSpawn"; spawn.Parent=Workspace
 end
 spawn.Anchored=true; spawn.Neutral=true; spawn.AllowTeamChangeOnTouch=false
 spawn.Size=Vector3.new(7,1,7); spawn.Position=Vector3.new(0,1.9,0)
 spawn.Transparency=1; spawn.CanCollide=false; spawn.CanTouch=false
 Lighting.ClockTime=17.2; Lighting.Brightness=2
 Lighting.Ambient=Color3.fromRGB(92,103,128); Lighting.OutdoorAmbient=Color3.fromRGB(126,137,159)
 local sky=Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
 sky.Name="KorczakLobbySky"; sky.Parent=Lighting
 sky.CelestialBodiesShown=true; sky.StarCount=1800; sky.SunAngularSize=18; sky.MoonAngularSize=10
 Lighting.EnvironmentDiffuseScale=.45; Lighting.EnvironmentSpecularScale=.65
 local atmosphere=Lighting:FindFirstChild("KorczakLobbyAtmosphere") or Instance.new("Atmosphere")
 atmosphere.Name="KorczakLobbyAtmosphere"; atmosphere.Density=.22; atmosphere.Offset=.1
 atmosphere.Color=Color3.fromRGB(190,204,224); atmosphere.Decay=Color3.fromRGB(77,91,121)
 atmosphere.Glare=.12; atmosphere.Haze=1.1; atmosphere.Parent=Lighting
end
buildStage()

-- Montanhas low-poly do lobby.
-- A câmera fica em +Z, olha para -Z e usa FOV 34. Por isso o conjunto
-- precisa ficar concentrado no centro da tela, não espalhado pelo horizonte.
local function buildMountainBackdrop()
 local previous=Workspace:FindFirstChild("KorczakLobbyMountains")
 if previous then previous:Destroy() end

 local mountains=Instance.new("Model")
 mountains.Name="KorczakLobbyMountains"
 mountains.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
 mountains.Parent=Workspace

 local palette={
  Color3.fromRGB(43,55,73),
  Color3.fromRGB(53,67,87),
  Color3.fromRGB(64,77,96),
  Color3.fromRGB(75,87,104),
 }
 local snow=Color3.fromRGB(184,194,205)

 local function peak(name,x,width,height,z,color,withSnow)
  -- A face triangular fica voltada para a câmera, que observa a partir de +Z.
  local body=Instance.new("WedgePart")
  body.Name=name
  body.Size=Vector3.new(width,height,34)
  body.CFrame=CFrame.new(x,height*.5-0.2,z)*CFrame.Angles(0,math.rad(90),0)
  body.Anchored=true
  body.CanCollide=false
  body.CanTouch=false
  body.CanQuery=false
  body.CastShadow=true
  body.Material=Enum.Material.Slate
  body.Color=color
  body.Transparency=0
  body.Parent=mountains

  -- Segunda face dá volume ao pico sem esconder a silhueta triangular.
  local side=Instance.new("WedgePart")
  side.Name=name.."_Side"
  side.Size=Vector3.new(width*.72,height*.86,27)
  side.CFrame=CFrame.new(x+width*.13,height*.43-0.2,z-13)*CFrame.Angles(0,math.rad(-90),0)
  side.Anchored=true
  side.CanCollide=false
  side.CanTouch=false
  side.CanQuery=false
  side.CastShadow=true
  side.Material=Enum.Material.Slate
  side.Color=color:Lerp(Color3.new(0,0,0),.16)
  side.Transparency=0
  side.Parent=mountains

  if withSnow then
   local cap=Instance.new("Part")
   cap.Name=name.."_Snow"
   cap.Shape=Enum.PartType.Ball
   cap.Size=Vector3.new(width*.24, height*.18, 8)
   cap.Position=Vector3.new(x,height*.91,z+2)
   cap.Anchored=true
   cap.CanCollide=false
   cap.CanTouch=false
   cap.CanQuery=false
   cap.Material=Enum.Material.Snow
   cap.Color=snow
   cap.Transparency=0
   cap.Parent=mountains
  end
 end

 -- O enquadramento cobre aproximadamente 90-100 studs de largura nessa distância.
 -- Picos centrais garantem que a montanha entre na imagem mesmo em telas estreitas.
 local peaks={
  {"Peak_Left",-53,58,57,-105,1,true},
  {"Peak_CenterLeft",-25,62,78,-116,2,false},
  {"Peak_Center",5,68,88,-122,3,true},
  {"Peak_CenterRight",34,62,72,-114,4,false},
  {"Peak_Right",61,54,55,-103,2,true},
 }
 for _,p in ipairs(peaks) do
  peak(p[1],p[2],p[3],p[4],p[5],palette[p[6]],p[7])
 end

 print("[KorczakLobby] BACKDROP_OK | peças="..#mountains:GetChildren()..
  " | centro=(0,-110) | boundsX=-82..88")
 return mountains
end

-- Retry explícito e diagnóstico no Output caso a criação falhe.
task.spawn(function()
 for attempt=1,3 do
  local ok,result=pcall(buildMountainBackdrop)
  if ok and result and result.Parent==Workspace and #result:GetChildren()>0 then
   print("[KorczakLobby] BACKDROP_READY | montanhas replicadas no Workspace")
   break
  end
  warn("[KorczakLobby] BACKDROP_FAIL tentativa "..attempt..": "..tostring(result))
  task.wait(2)
 end
end)

local function freezeAvatar(player,character)
 local humanoid=character:WaitForChild("Humanoid",15); if not humanoid then return end
 humanoid.WalkSpeed=0; humanoid.JumpPower=0; humanoid.JumpHeight=0; humanoid.AutoRotate=false
 humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 humanoid.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false) end)
 local root=character:WaitForChild("HumanoidRootPart",15); if not root then return end
 root.Anchored=true
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false) end)
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing,false) end)
 pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming,false) end)
 root.CFrame=CFrame.lookAt(Vector3.new(0,4.15,0),Vector3.new(0,4.15,10))
 character:SetAttribute("KorczakLobbyAvatar",true); player:SetAttribute("LobbyMode",true)
end
-- O cliente envia apenas o deslocamento horizontal; o servidor gira o avatar ancorado.
-- A posição é preservada para que o personagem continue centralizado no pedestal.
rotateAvatar.OnServerEvent:Connect(function(player,delta)
 if player:GetAttribute("LobbyMode")~=true then return end
 if typeof(delta)~="number" or delta~=delta or math.abs(delta)>0.31 then return end
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not root or not root.Anchored or character:GetAttribute("KorczakLobbyAvatar")~=true then return end
 local position=root.Position
 root.CFrame=CFrame.new(position)*(root.CFrame-root.CFrame.Position)*CFrame.Angles(0,-delta,0)
end)
local cooldowns=setmetatable({}, {__mode="k"})
local function allow(player,key,delay)
 cooldowns[player]=cooldowns[player] or {}; local now=os.clock(); local last=cooldowns[player][key] or 0
 if now-last<delay then return false end; cooldowns[player][key]=now; return true
end
getCatalog.OnServerInvoke=function(player) if not Profiles:IsLoaded(player) then return nil end return Gameplay.CatalogSnapshot() end
local function commitGameplay(player,ok,message)
 if not ok then feedback:FireClient(player,false,message); return end
 Gameplay.CheckAchievements(player,Profiles)
 if not Profiles:Save(player) then player:SetAttribute("ProfileReady",false); player:Kick("Falha ao salvar seu progresso. Entre novamente."); return end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"ProfileUpdated")
 feedback:FireClient(player,true,message)
end
gameplayAction.OnServerEvent:Connect(function(player,action,a,b)
 if not Profiles:IsLoaded(player) or typeof(action)~="string" or not allow(player,"gameplay",.3) then return end
 local ok,msg=false,"Ação inválida."
 if action=="Purchase" and typeof(a)=="string" then ok,msg=Gameplay.Purchase(player,Profiles,a)
 elseif action=="Equip" and typeof(a)=="string" then ok,msg=Gameplay.Equip(player,Profiles,a)
 elseif action=="Unequip" and typeof(a)=="string" then ok,msg=Gameplay.Unequip(player,Profiles,a)
 elseif action=="UseItem" and typeof(a)=="string" then ok,msg=Gameplay.Use(player,Profiles,a)
 elseif action=="UnlockSkill" and typeof(a)=="string" then ok,msg=Gameplay.UnlockSkill(player,Profiles,a)
 elseif action=="AssignSkill" and typeof(a)=="string" and typeof(b)=="string" then ok,msg=Gameplay.AssignSkill(player,Profiles,tonumber(a),b)
 elseif action=="ClaimMission" and typeof(a)=="string" then ok,msg=Gameplay.ClaimMission(player,Profiles,a)
 elseif action=="StartMission" and typeof(a)=="string" then ok,msg=Gameplay.StartMission(player,Profiles,a) end
 commitGameplay(player,ok,msg)
end)
getProfile.OnServerInvoke=function(player)
 if not Profiles:IsLoaded(player) then return nil end; return Profiles:GetClientSnapshot(player)
end
saveNotes.OnServerEvent:Connect(function(player,value)
 if not allow(player,"notes",1) then return end
 if not Profiles:UpdateNotes(player,value) then feedback:FireClient(player,false,"Não foi possível atualizar as anotações."); return end
 Profiles:RecordActivity(player,"Anotações","Atualizou suas anotações")
 if not Profiles:Save(player) then
  player:SetAttribute("ProfileReady",false)
  feedback:FireClient(player,false,"Falha ao persistir o perfil. Sua sessão será encerrada para proteger os dados.")
  player:Kick("Falha ao salvar seus dados. Entre novamente.")
  return
 end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"NotesSaved")
end)
allocateStat.OnServerEvent:Connect(function(player,key)
 if not allow(player,"stat",.12) then return end
 local ok,message=Profiles:AllocateStat(player,key)
 if not ok then feedback:FireClient(player,false,message); return end
 Profiles:RecordActivity(player,"Atributos","Distribuiu um ponto em "..key)
 Gameplay.ApplyStats(player,Profiles.Profiles[player])
 if not Profiles:Save(player) then
  player:SetAttribute("ProfileReady",false)
  feedback:FireClient(player,false,"Falha ao persistir o perfil. Sua sessão será encerrada para proteger os dados.")
  player:Kick("Falha ao salvar seus dados. Entre novamente.")
  return
 end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"ProfileUpdated")
end)
applyOutfit.OnServerEvent:Connect(function(player,shirt,pants)
 if not allow(player,"outfit",2) then return end
 if typeof(shirt)~="number" or typeof(pants)~="number" then feedback:FireClient(player,false,"IDs das roupas precisam ser números."); return end
 local ok,message=Profiles:ApplyOutfit(player,shirt,pants)
 if not ok then feedback:FireClient(player,false,message); return end
 Profiles:RecordActivity(player,"Aparência","Atualizou as roupas do personagem")
 if not Profiles:Save(player) then
  player:SetAttribute("ProfileReady",false)
  feedback:FireClient(player,false,"Falha ao persistir o perfil. Sua sessão será encerrada para proteger os dados.")
  player:Kick("Falha ao salvar seus dados. Entre novamente.")
  return
 end
 if player.Character then task.defer(freezeAvatar,player,player.Character) end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"OutfitSaved")
end)
local function setupPlayer(player)
 player:SetAttribute("LobbyMode",true); player:SetAttribute("ProfileReady",false)
 player.CharacterAdded:Connect(function(character)
  task.spawn(function()
   local outfitOk,outfitErr=Profiles:ApplySavedOutfit(player)
   if not outfitOk then warn("[KorczakLobby] Não foi possível reaplicar a roupa salva: "..tostring(outfitErr)) end
   freezeAvatar(player,character)
   if Profiles:IsLoaded(player) then Gameplay.ApplyStats(player,Profiles.Profiles[player]) end
   local humanoid=character:FindFirstChildOfClass("Humanoid")
   if humanoid then humanoid.Died:Connect(function()
    task.delay(3,function() if player.Parent and Profiles:IsLoaded(player) then pcall(function() player:LoadCharacterAsync() end) end end)
   end) end
  end)
 end)
 if not Profiles:Load(player) then
  if player.Parent then player:Kick("Não foi possível carregar seu perfil do Korczak World com segurança. Tente novamente.") end
  return
 end
 if player.Parent then
  if not player.Character then
   local ok,err=pcall(function() player:LoadCharacterAsync() end)
   if not ok then warn("[KorczakLobby] "..tostring(err)); player:Kick("Não foi possível carregar seu avatar. Tente novamente."); return end
  else
   task.spawn(function()
    local outfitOk,outfitErr=Profiles:ApplySavedOutfit(player)
    if not outfitOk then warn("[KorczakLobby] Não foi possível aplicar a roupa salva ao avatar existente: "..tostring(outfitErr)) end
    if player.Character then freezeAvatar(player,player.Character) end
   end)
  end
  Gameplay.ApplyStats(player,Profiles.Profiles[player])
  profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"ProfileLoaded")
 end
 task.spawn(function()
  local lastSave=os.clock()
  while player.Parent and Profiles:IsLoaded(player) do
   task.wait(Config.SessionRenewInterval)
   if not player.Parent or not Profiles:IsLoaded(player) then break end
   if not Profiles:Renew(player) then player:SetAttribute("ProfileReady",false); player:Kick("Sua sessão perdeu a proteção de dados. Entre novamente."); break end
   if os.clock()-lastSave>=Config.AutosaveInterval then
    if not Profiles:Save(player) then
     player:SetAttribute("ProfileReady",false)
     player:Kick("Não foi possível salvar seu progresso. Entre novamente para proteger seus dados.")
     break
    end
    lastSave=os.clock()
   end
  end
 end)
end
Players.PlayerAdded:Connect(setupPlayer)
for _,player in ipairs(Players:GetPlayers()) do task.spawn(setupPlayer,player) end
Players.PlayerRemoving:Connect(function(player) Profiles:Release(player); cooldowns[player]=nil end)
game:BindToClose(function()
 local pending=0
 for _,player in ipairs(Players:GetPlayers()) do pending+=1; task.spawn(function() Profiles:Release(player); pending-=1 end) end
 local deadline=os.clock()+25
 while pending>0 and os.clock()<deadline do task.wait(.1) end
end)
