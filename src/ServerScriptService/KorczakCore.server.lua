-- Inicialização do lobby, avatar R15, perfil e remotes do Korczak World.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local Workspace=game:GetService("Workspace")
local MarketplaceService=game:GetService("MarketplaceService")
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
local saveWorldNotes=remote("LobbySaveWorldNotes","RemoteEvent")
local saveSettings=remote("LobbySaveSettings","RemoteEvent")
local allocateStat=remote("LobbyAllocateStat","RemoteEvent")
local applyOutfit=remote("LobbyApplyOutfit","RemoteEvent")
local profileUpdated=remote("LobbyProfileUpdated","RemoteEvent")
local feedback=remote("LobbyActionFeedback","RemoteEvent")
local gameplayAction=remote("KorczakGameplayAction","RemoteEvent")
local getCatalog=remote("KorczakGetCatalog","RemoteFunction")
local rotateAvatar=remote("LobbyRotateAvatar","RemoteEvent")
local Profiles=require(script.Parent:WaitForChild("KorczakWorldProfileService"))
local Gameplay=require(script.Parent:WaitForChild("KorczakGameplayService"))
local gemAmountByProduct={}
for amount,productId in pairs(Config.GemProducts or {}) do
 if typeof(productId)=="number" and productId>0 then gemAmountByProduct[productId]=amount end
end
MarketplaceService.ProcessReceipt=function(receiptInfo)
 local amount=gemAmountByProduct[receiptInfo.ProductId]
 if not amount then
  warn("[KorczakShop] Produto sem pacote de gemas configurado: "..tostring(receiptInfo.ProductId))
  return Enum.ProductPurchaseDecision.NotProcessedYet
 end
 local player=Players:GetPlayerByUserId(receiptInfo.PlayerId)
 if not player or not Profiles:IsLoaded(player) then return Enum.ProductPurchaseDecision.NotProcessedYet end
 local granted=Profiles:GrantGemProduct(player,amount,tostring(receiptInfo.PurchaseId))
 if not granted then return Enum.ProductPurchaseDecision.NotProcessedYet end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"GemsPurchased")
 feedback:FireClient(player,true,tostring(amount).." gemas adicionadas à sua conta.")
 return Enum.ProductPurchaseDecision.PurchaseGranted
end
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

-- Cordilheira circular em duas fileiras desencontradas ao redor do avatar.
-- As bases começam exatamente no nível superior do chão (Y=0): sem peças suspensas.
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
  Color3.fromRGB(58,70,89),
 }
 local snow=Color3.fromRGB(184,194,205)
 local rotationPattern={-17,11,29,-8,22,-25,5,34,-13,16,-31,8,25,-4,19,-21,2,31}

 local function makePeak(name,angleDeg,radius,width,height,depth,color,rotationOffset,withSnow)
  local angle=math.rad(angleDeg)
  local x=math.cos(angle)*radius
  local z=math.sin(angle)*radius
  -- Cada pico aponta em direção ligeiramente diferente. A variação é limitada
  -- para manter a cordilheira orgânica sem deixar cunhas deitadas ou invertidas.
  local yaw=math.rad(angleDeg+90+rotationOffset)
  local base=CFrame.new(x,height*.5,z)*CFrame.Angles(0,yaw,0)

  local body=Instance.new("WedgePart")
  body.Name=name
  body.Size=Vector3.new(width,height,depth)
  body.CFrame=base
  body.Anchored=true
  body.CanCollide=false
  body.CanTouch=false
  body.CanQuery=false
  body.CastShadow=true
  body.Material=Enum.Material.Slate
  body.Color=color
  body.Transparency=0
  body.Parent=mountains

  -- Face lateral deslocada tangencialmente, nunca abaixo do chão.
  local side=Instance.new("WedgePart")
  side.Name=name.."_Side"
  side.Size=Vector3.new(width*.68,height*.82,depth*.78)
  side.CFrame=base*CFrame.new(width*.2,-height*.09,-depth*.24)*CFrame.Angles(0,math.rad(180),0)
  side.Anchored=true
  side.CanCollide=false
  side.CanTouch=false
  side.CanQuery=false
  side.CastShadow=true
  side.Material=Enum.Material.Slate
  side.Color=color:Lerp(Color3.new(0,0,0),.17)
  side.Transparency=0
  side.Parent=mountains

  if withSnow then
   local cap=Instance.new("Part")
   cap.Name=name.."_Snow"
   cap.Shape=Enum.PartType.Ball
   cap.Size=Vector3.new(width*.24,height*.16,depth*.2)
   cap.CFrame=CFrame.new(x,height*.91,z)*CFrame.Angles(0,yaw,0)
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

 local innerCount=18
 local outerCount=18
 -- Fileira interna: círculo principal, a 150 studs do centro.
 for i=1,innerCount do
  local angle=(i-1)*(360/innerCount)
  local variation=rotationPattern[(i-1)%#rotationPattern+1]
  local width=48+((i*7)%17)
  local height=54+((i*13)%43)
  local depth=28+((i*5)%13)
  makePeak(
   "Inner_"..string.format("%02d",i),
   angle,150,width,height,depth,
   palette[(i-1)%#palette+1],variation,
   i%3~=0
  )
 end

 -- Fileira externa: deslocada meia divisão angular e mais para trás.
 -- O desencontro evita duas linhas paralelas e fecha os espaços entre picos.
 for i=1,outerCount do
  local angle=(i-1)*(360/outerCount)+10
  local variation=rotationPattern[((i+6)-1)%#rotationPattern+1]
  local width=56+((i*11)%19)
  local height=66+((i*17)%48)
  local depth=34+((i*7)%15)
  makePeak(
   "Outer_"..string.format("%02d",i),
   angle,194,width,height,depth,
   palette[(i+2)%#palette+1],variation,
   i%2==0
  )
 end

 print("[KorczakLobby] BACKDROP_OK | 2 fileiras circulares | "..innerCount..
  "+"..outerCount.." montanhas | raios 150/194 | chão Y=0")
 return mountains
end

task.spawn(function()
 for attempt=1,3 do
  local ok,result=pcall(buildMountainBackdrop)
  if ok and result and result.Parent==Workspace and #result:GetChildren()>0 then
   print("[KorczakLobby] BACKDROP_READY | cordilheira circular replicada")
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
 elseif action=="BuyGems" and typeof(a)=="string" then
  local amount=tonumber(a)
  local productId=amount and (Config.GemProducts or {})[amount]
  if not amount or not table.find({50,100,250,500,1000},amount) then
   ok,msg=false,"Pacote de gemas inválido."
  elseif typeof(productId)~="number" or productId<=0 then
   ok,msg=false,"Este pacote ainda precisa do ID do Produto de Desenvolvedor para liberar a compra."
  else
   local prompted,promptError=pcall(function() MarketplaceService:PromptProductPurchase(player,productId) end)
   ok=prompted; msg=prompted and "Janela de compra aberta." or ("Não foi possível abrir a compra: "..tostring(promptError))
  end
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
saveSettings.OnServerEvent:Connect(function(player,key,value)
 if not allow(player,"settings",.25) then return end
 if not Profiles:UpdateSetting(player,key,value) then feedback:FireClient(player,false,"Configuração inválida."); return end
 if not Profiles:Save(player) then
  player:SetAttribute("ProfileReady",false)
  feedback:FireClient(player,false,"Falha ao salvar as configurações. Entre novamente.")
  player:Kick("Falha ao salvar seus dados. Entre novamente.")
  return
 end
 profileUpdated:FireClient(player,Profiles:GetClientSnapshot(player),"SettingsSaved")
end)
saveWorldNotes.OnServerEvent:Connect(function(player,worldId,value)
 if not allow(player,"worldnotes",1) then return end
 local validWorlds={OuterPirates=true,GrimoireKiller=true,KorczakWorld=true,KorczakSouls=true,SoulsHunter=true}
 if not validWorlds[worldId] or typeof(value)~="string" then feedback:FireClient(player,false,"Mundo ou anotação inválida."); return end
 if worldId=="KorczakWorld" then feedback:FireClient(player,false,"Use o salvamento principal deste mundo."); return end
 if not Profiles:UpdateWorldNotes(player,worldId,value) then feedback:FireClient(player,false,"Não foi possível atualizar as anotações deste mundo."); return end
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
