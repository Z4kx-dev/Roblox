-- Lobby visual do Korczak World: avatar real, câmera fixa e cinco áreas de menu.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local StarterGui=game:GetService("StarterGui")
local Lighting=game:GetService("Lighting")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
if Config.RuntimeMode~="Lobby" then return end
local player=Players.LocalPlayer
local guiParent=player:WaitForChild("PlayerGui")
local getProfile=ReplicatedStorage:WaitForChild("LobbyGetProfile",30)
local saveNotes=ReplicatedStorage:WaitForChild("LobbySaveNotes",30)
local allocateStat=ReplicatedStorage:WaitForChild("LobbyAllocateStat",30)
local applyOutfit=ReplicatedStorage:WaitForChild("LobbyApplyOutfit",30)
local profileUpdated=ReplicatedStorage:WaitForChild("LobbyProfileUpdated",30)
local feedback=ReplicatedStorage:WaitForChild("LobbyActionFeedback",30)
local gameplayAction=ReplicatedStorage:WaitForChild("KorczakGameplayAction",30)
local getCatalog=ReplicatedStorage:WaitForChild("KorczakGetCatalog",30)
local catalog=nil
if not(getProfile and saveNotes and allocateStat and applyOutfit and profileUpdated and feedback and gameplayAction and getCatalog) then warn("[KorczakLobby] Remotes ausentes."); return end

pcall(function()
 local module=require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
 module:GetControls():Disable()
end)
for _,kind in ipairs({Enum.CoreGuiType.Backpack,Enum.CoreGuiType.Health,Enum.CoreGuiType.PlayerList,Enum.CoreGuiType.EmotesMenu}) do
 pcall(function() StarterGui:SetCoreGuiEnabled(kind,false) end)
end
local blur=Lighting:FindFirstChild("KorczakLobbyBlur") or Instance.new("BlurEffect")
blur.Name="KorczakLobbyBlur"; blur.Size=5; blur.Parent=Lighting
local cameraConnection
local function updateCamera()
 local camera=workspace.CurrentCamera
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not camera or not root then return end
 camera.CameraType=Enum.CameraType.Scriptable; camera.FieldOfView=34
 camera.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,2.15,9.8),root.Position+Vector3.new(0,1.25,0))
end
local function bindCamera()
 if cameraConnection then cameraConnection:Disconnect() end
 cameraConnection=RunService.RenderStepped:Connect(updateCamera); updateCamera()
end
player.CharacterAdded:Connect(function() task.wait(.2); bindCamera() end)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

local old=guiParent:FindFirstChild("KorczakLobby"); if old then old:Destroy() end
local gui=Instance.new("ScreenGui"); gui.Name="KorczakLobby"; gui.ResetOnSpawn=false
gui.IgnoreGuiInset=true; gui.DisplayOrder=100; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=guiParent
local bg=Instance.new("Frame"); bg.Name="Background"; bg.Size=UDim2.fromScale(1,1)
bg.BackgroundColor3=Color3.fromRGB(10,13,22); bg.BorderSizePixel=0; bg.Parent=gui
local grad=Instance.new("UIGradient"); grad.Rotation=25
grad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(13,20,35)),ColorSequenceKeypoint.new(.5,Color3.fromRGB(22,28,45)),ColorSequenceKeypoint.new(1,Color3.fromRGB(9,12,21))}); grad.Parent=bg
local function round(obj,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r); c.Parent=obj end
local function outline(obj)
 local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(180,151,103); s.Transparency=.58; s.Parent=obj
end
local function text(parent,name,value,size,pos,font,color)
 local t=Instance.new("TextLabel"); t.Name=name; t.Size=size; t.Position=pos
 t.BackgroundTransparency=1; t.Text=value; t.TextColor3=color or Color3.fromRGB(235,239,247)
 t.Font=font or Enum.Font.Gotham; t.TextSize=13; t.TextWrapped=true
 t.TextXAlignment=Enum.TextXAlignment.Left; t.TextYAlignment=Enum.TextYAlignment.Center; t.Parent=parent
 return t
end
local function makeButton(parent,name,value,size,pos,callback)
 local b=Instance.new("TextButton"); b.Name=name; b.Size=size; b.Position=pos
 b.BackgroundColor3=Color3.fromRGB(37,46,65); b.BorderSizePixel=0; b.AutoButtonColor=true
 b.Text=value; b.TextColor3=Color3.fromRGB(230,234,243); b.TextSize=12; b.Font=Enum.Font.GothamBold
 b.Parent=parent; round(b,9); outline(b); b.Activated:Connect(callback); return b
end
local header=Instance.new("Frame"); header.Name="Header"; header.Position=UDim2.fromOffset(24,18)
header.Size=UDim2.new(1,-48,0,72); header.BackgroundColor3=Color3.fromRGB(16,21,34); header.BackgroundTransparency=.16
header.BorderSizePixel=0; header.Parent=gui; round(header,14); outline(header)
local brand=text(header,"Brand","KORCZAK",UDim2.fromOffset(210,30),UDim2.fromOffset(20,8),Enum.Font.GothamBlack,Color3.fromRGB(241,207,143)); brand.TextSize=23
local subtitle=text(header,"Subtitle","WORLD  /  CROSSOVER RPG",UDim2.fromOffset(260,20),UDim2.fromOffset(22,39),Enum.Font.GothamBold,Color3.fromRGB(158,171,196)); subtitle.TextSize=10
local status=text(header,"Status","LOBBY  •  KORCZAK WORLD",UDim2.new(0,250,0,24),UDim2.new(1,-270,0,24),Enum.Font.GothamBold,Color3.fromRGB(195,205,221)); status.TextXAlignment=Enum.TextXAlignment.Right

local nav=Instance.new("Frame"); nav.Name="Navigation"; nav.BackgroundTransparency=1; nav.Parent=gui
local panel=Instance.new("Frame"); panel.Name="ContentPanel"; panel.BackgroundColor3=Color3.fromRGB(17,23,37)
panel.BackgroundTransparency=.08; panel.BorderSizePixel=0; panel.Parent=gui; round(panel,16); outline(panel)
local scroll=Instance.new("ScrollingFrame"); scroll.Name="PageScroll"; scroll.Position=UDim2.fromOffset(12,12)
scroll.Size=UDim2.new(1,-24,1,-24); scroll.BackgroundTransparency=1; scroll.BorderSizePixel=0
scroll.ScrollBarThickness=3; scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.CanvasSize=UDim2.new()
scroll.Parent=panel
local page=Instance.new("Frame"); page.Name="Page"; page.Size=UDim2.new(1,-6,0,620); page.BackgroundTransparency=1; page.Parent=scroll
local profile={}
local active="Personagem"
local navButtons={}
local function toast(message,success)
 local previous=gui:FindFirstChild("LobbyToast"); if previous then previous:Destroy() end
 local t=Instance.new("TextLabel"); t.Name="LobbyToast"; t.AnchorPoint=Vector2.new(.5,0)
 t.Position=UDim2.new(.5,0,0,100); t.Size=UDim2.new(.72,0,0,42)
 t.BackgroundColor3=success and Color3.fromRGB(37,78,68) or Color3.fromRGB(93,49,54)
 t.BorderSizePixel=0; t.Text=tostring(message or ""); t.TextColor3=Color3.new(1,1,1)
 t.TextSize=12; t.Font=Enum.Font.GothamBold; t.TextWrapped=true; t.Parent=gui; round(t,9)
 task.delay(3,function() if t.Parent then t:Destroy() end end)
end
local function getSnapshot()
 local ok,result=pcall(function() return getProfile:InvokeServer() end)
 if ok and typeof(result)=="table" then profile=result; return true end
 return false
end
local function addTitle(title,desc)
 local a=text(page,"PageTitle",title,UDim2.new(1,-12,0,34),UDim2.fromOffset(8,4),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); a.TextSize=20
 local b=text(page,"PageSubtitle",desc,UDim2.new(1,-12,0,38),UDim2.fromOffset(8,38),Enum.Font.Gotham,Color3.fromRGB(166,178,199)); b.TextSize=11
end
local function addSection(value,y)
 local t=text(page,"Section",value,UDim2.new(1,-14,0,24),UDim2.fromOffset(8,y),Enum.Font.GothamBold,Color3.fromRGB(224,195,143)); t.TextSize=12
end
local function input(name,placeholder,y,value,height)
 local box=Instance.new("TextBox"); box.Name=name; box.Position=UDim2.fromOffset(8,y); box.Size=UDim2.new(1,-22,0,height)
 box.BackgroundColor3=Color3.fromRGB(28,36,53); box.BorderSizePixel=0; box.ClearTextOnFocus=false
 box.MultiLine=height>50; box.TextWrapped=true; box.TextXAlignment=Enum.TextXAlignment.Left
 box.TextYAlignment=box.MultiLine and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
 box.Font=Enum.Font.Gotham; box.TextSize=13; box.TextColor3=Color3.fromRGB(240,242,248)
 box.PlaceholderColor3=Color3.fromRGB(132,145,168); box.PlaceholderText=placeholder; box.Text=value or ""
 box.Parent=page; round(box,8); outline(box); return box
end
local function showTab(tab)
 active=tab
 for _,child in ipairs(page:GetChildren()) do child:Destroy() end
 if tab=="Personagem" then
  addTitle("PERSONAGEM","Este é o avatar original da sua conta Roblox.")
  text(page,"PlayerName",player.DisplayName.."  @"..player.Name,UDim2.new(1,-16,0,28),UDim2.fromOffset(8,82),Enum.Font.GothamBold).TextSize=14
  local wallet=text(page,"Wallet","OURO  "..tostring(profile.gold or 0).."   •   GEMAS  "..tostring(profile.gems or 0),UDim2.new(1,-16,0,20),UDim2.fromOffset(8,180),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); wallet.TextSize=10
  local level=text(page,"Level","NÍVEL  "..tostring(profile.level or 1),UDim2.new(1,-16,0,26),UDim2.fromOffset(8,112),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); level.TextSize=14
  local req=tonumber(profile.experienceToNextLevel) or 0; local cur=tonumber(profile.experience) or 0
  local back=Instance.new("Frame"); back.Position=UDim2.fromOffset(8,146); back.Size=UDim2.new(1,-22,0,10); back.BackgroundColor3=Color3.fromRGB(42,50,67); back.BorderSizePixel=0; back.Parent=page; round(back,5)
  local fill=Instance.new("Frame"); fill.Size=UDim2.fromScale(req>0 and math.clamp(cur/req,0,1) or 1,1); fill.BackgroundColor3=Color3.fromRGB(197,158,91); fill.BorderSizePixel=0; fill.Parent=back; round(fill,5)
  local xp=text(page,"XP",cur.." / "..(req>0 and req or "MAX").." XP",UDim2.new(1,-16,0,20),UDim2.fromOffset(8,160),Enum.Font.Gotham); xp.TextSize=10
  local points=text(page,"Points","PONTOS DISPONÍVEIS: "..tostring(profile.statPoints or 0),UDim2.new(1,-16,0,24),UDim2.fromOffset(8,210),Enum.Font.GothamBold,Color3.fromRGB(141,215,190)); points.TextSize=12
  addSection("ATRIBUTOS",240)
  local y=270
  for _,def in ipairs(Config.StatDefinitions) do
   local val=profile.stats and profile.stats[def.key] or 1
   local row=text(page,"Stat_"..def.key,def.label.."     "..tostring(val),UDim2.new(1,-76,0,32),UDim2.fromOffset(8,y),Enum.Font.GothamMedium); row.TextSize=12
   makeButton(page,"Add_"..def.key,"+",UDim2.fromOffset(42,30),UDim2.new(1,-56,0,y),function() allocateStat:FireServer(def.key) end)
   y+=36
  end
  addSection("HABILIDADES",y+2); y+=32
  for id,skill in pairs(catalog and catalog.skills or {}) do
   local unlocked=table.find(profile.unlockedSkills or {},id)~=nil
   local row=text(page,"Skill_"..id,skill.name.."  •  Nv. "..tostring(skill.level).."  •  Energia "..tostring(skill.energy),UDim2.new(1,-116,0,32),UDim2.fromOffset(8,y),Enum.Font.GothamMedium,Color3.fromRGB(230,234,243)); row.TextSize=10
   if unlocked then makeButton(page,"SkillSlot_"..id,"SLOT 1",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() gameplayAction:FireServer("AssignSkill","1",id) end)
   else makeButton(page,"UnlockSkill_"..id,"DESBLOQ.",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() gameplayAction:FireServer("UnlockSkill",id) end) end
   y+=36
  end
  addSection("APARÊNCIA",y+2)
  local help=text(page,"WardrobeHelp","IDs de camisa e calça do catálogo Roblox. Use 0 para manter a peça original.",UDim2.new(1,-16,0,36),UDim2.fromOffset(8,y+28),Enum.Font.Gotham,Color3.fromRGB(166,178,199)); help.TextSize=10
  text(page,"ShirtLabel","CAMISA (ID)",UDim2.new(1,-16,0,18),UDim2.fromOffset(8,y+68),Enum.Font.GothamBold).TextSize=10
  local shirt=input("ShirtId","0 = original",y+88,tostring(profile.shirtAssetId or 0),36)
  text(page,"PantsLabel","CALÇA (ID)",UDim2.new(1,-16,0,18),UDim2.fromOffset(8,y+130),Enum.Font.GothamBold).TextSize=10
  local pants=input("PantsId","0 = original",y+150,tostring(profile.pantsAssetId or 0),36)
  makeButton(page,"ApplyOutfit","APLICAR APARÊNCIA",UDim2.new(1,-22,0,38),UDim2.fromOffset(8,y+196),function()
   local s,p=tonumber(shirt.Text),tonumber(pants.Text)
   if not s or not p then toast("Informe IDs numéricos válidos.",false); return end
   applyOutfit:FireServer(s,p)
  end)
  page.Size=UDim2.new(1,-6,0,y+250)
 elseif tab=="Anotações" then
  addTitle("ANOTAÇÕES","Notas privadas salvas no perfil do Korczak World.")
  local box=input("Notes","Escreva suas anotações...",100,profile.notes or "",260)
  makeButton(page,"SaveNotes","SALVAR ANOTAÇÕES",UDim2.new(1,-22,0,40),UDim2.fromOffset(8,374),function() saveNotes:FireServer(box.Text) end)
  local hint=text(page,"Limit","Limite: "..Config.MaxNotesLength.." caracteres.",UDim2.new(1,-16,0,22),UDim2.fromOffset(8,422),Enum.Font.Gotham,Color3.fromRGB(150,164,187)); hint.TextSize=10
  page.Size=UDim2.new(1,-6,0,470)
 elseif tab=="Inventário" then
  addTitle("INVENTÁRIO","Itens, quantidades e equipamentos do Korczak World.")
  local y=96
  addSection("ITENS",y); y+=30
  local items=profile.inventory or {}
  if #items==0 then
   local empty=text(page,"EmptyInventory","Seu inventário está vazio. Itens recebidos no mundo aparecerão aqui.",UDim2.new(1,-20,0,54),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); empty.TextSize=12
   y+=64
  else
   for index,item in ipairs(items) do
    local row=text(page,"Item_"..index,(item.name or item.itemId).."  x"..tostring(item.quantity or 1).."  •  "..tostring(item.rarity or "Comum"),UDim2.new(1,-112,0,34),UDim2.fromOffset(8,y),Enum.Font.GothamMedium,Color3.fromRGB(230,234,243)); row.TextSize=11
    local def=catalog and catalog.items and catalog.items[item.itemId]
    if def and def.slot then makeButton(page,"Equip_"..index,"EQUIPAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() gameplayAction:FireServer("Equip",item.itemId) end)
    elseif def and def.category=="Consumable" then makeButton(page,"Use_"..index,"USAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() gameplayAction:FireServer("UseItem",item.itemId) end) end
    y+=38
   end
  end
  addSection("EQUIPAMENTOS",y+4); y+=34
  local equipment=profile.equipment or {}
  for _,slot in ipairs({{"Weapon","Arma"},{"Armor","Armadura"},{"Accessory1","Acessório 1"},{"Accessory2","Acessório 2"}}) do
   local value=equipment[slot[1]] or "Vazio"
   local row=text(page,"Slot_"..slot[1],slot[2].."  •  "..tostring(value),UDim2.new(1,-20,0,30),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); row.TextSize=11
   y+=34
  end
  addSection("LOJA",y+6); y+=38
  for id,item in pairs(catalog and catalog.items or {}) do
   if item.price then
    local row=text(page,"Shop_"..id,item.name.."  •  "..tostring(item.price).." Ouro  •  Nv. "..tostring(item.level),UDim2.new(1,-116,0,32),UDim2.fromOffset(8,y),Enum.Font.GothamMedium,Color3.fromRGB(230,234,243)); row.TextSize=10
    makeButton(page,"Buy_"..id,"COMPRAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() gameplayAction:FireServer("Purchase",id) end)
    y+=36
   end
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 elseif tab=="Objetivos" then
  addTitle("OBJETIVOS","Metas, progresso e atividade recente.")
  local y=96
  local objectives=profile.objectives or {}
  if #objectives==0 then
   local empty=text(page,"EmptyObjectives","Nenhum objetivo ativo no momento.",UDim2.new(1,-20,0,42),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); empty.TextSize=12
   y+=50
  else
   for index,item in ipairs(objectives) do
    local row=text(page,"Objective_"..index,(item.title or item.id).."  •  "..tostring(item.progress or 0).."/"..tostring(item.target or 1).."  •  "..tostring(item.status or "ACTIVE"),UDim2.new(1,-20,0,48),UDim2.fromOffset(8,y),Enum.Font.GothamMedium,Color3.fromRGB(230,234,243)); row.TextSize=11
    y+=52
   end
  end
  addSection("ATIVIDADE RECENTE",y+4); y+=34
  local history=profile.history or {}
  if #history==0 then
   local empty=text(page,"EmptyHistory","Suas atividades recentes aparecerão aqui.",UDim2.new(1,-20,0,40),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(166,178,199)); empty.TextSize=11
   y+=46
  else
   for index,item in ipairs(history) do
    local row=text(page,"History_"..index,"["..tostring(item.category or "Geral").."] "..tostring(item.message or ""),UDim2.new(1,-20,0,38),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); row.TextSize=10
    y+=42
   end
  end
  page.Size=UDim2.new(1,-6,0,y+20)
  addSection("CONQUISTAS",y+4); y+=36
  for id,achievement in pairs(catalog and catalog.achievements or {}) do
   local unlocked=table.find(profile.achievements or {},id)~=nil
   local row=text(page,"Achievement_"..id,(unlocked and "✓ " or "◇ ")..achievement.name.."  •  "..achievement.description,UDim2.new(1,-20,0,34),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); row.TextSize=10
   y+=38
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 elseif tab=="Missões" then
  addTitle("MISSÕES","Missões ativas, concluídas e seus objetivos.")
  local y=96
  for id,mission in pairs(catalog and catalog.missions or {}) do
   local started=false
   for _,record in ipairs(profile.missions or {}) do if record.id==id then started=true break end end
   if not started then
    local row=text(page,"AvailableMission_"..id,mission.title.."  •  "..mission.description,UDim2.new(1,-116,0,36),UDim2.fromOffset(8,y),Enum.Font.GothamMedium,Color3.fromRGB(230,234,243)); row.TextSize=10
    makeButton(page,"StartMission_"..id,"INICIAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+3),function() gameplayAction:FireServer("StartMission",id) end)
    y+=40
   end
  end
  local missions=profile.missions or {}
  if #missions==0 then
   local empty=text(page,"EmptyMissions","Você ainda não possui missões. Quando receber uma missão, ela será registrada aqui.",UDim2.new(1,-20,0,58),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)); empty.TextSize=12
   y+=68
  else
   for index,item in ipairs(missions) do
    local title=text(page,"Mission_"..index,(item.title or item.id).."  •  "..tostring(item.status or "ACTIVE"),UDim2.new(1,-20,0,30),UDim2.fromOffset(8,y),Enum.Font.GothamBold,Color3.fromRGB(230,234,243)); title.TextSize=12
    y+=30
    local desc=text(page,"MissionDesc_"..index,(item.description or "").."  "..tostring(item.progress or 0).."/"..tostring(item.target or 1),UDim2.new(1,-20,0,42),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(166,178,199)); desc.TextSize=10
    y+=48
    if item.status=="COMPLETED" and not table.find(profile.claimedMissions or {},item.id) then
     makeButton(page,"Claim_"..item.id,"RESGATAR RECOMPENSA",UDim2.new(1,-22,0,30),UDim2.fromOffset(8,y),function() gameplayAction:FireServer("ClaimMission",item.id) end)
     y+=36
    end
   end
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 end
 scroll.CanvasPosition=Vector2.zero
 for name,b in pairs(navButtons) do b.BackgroundColor3=name==tab and Color3.fromRGB(89,72,52) or Color3.fromRGB(37,46,65) end
end
local tabs={"Personagem","Inventário","Anotações","Objetivos","Missões"}
for i,name in ipairs(tabs) do
 local b=makeButton(nav,"Tab_"..name,name,UDim2.fromOffset(184,46),UDim2.fromOffset(0,(i-1)*54),function() showTab(name) end)
 navButtons[name]=b
end
local worldCard=Instance.new("Frame"); worldCard.Name="WorldCard"; worldCard.Size=UDim2.fromOffset(208,104)
worldCard.Position=UDim2.new(0,24,1,-128); worldCard.BackgroundColor3=Color3.fromRGB(16,22,35); worldCard.BackgroundTransparency=.12
worldCard.BorderSizePixel=0; worldCard.Parent=gui; round(worldCard,13); outline(worldCard)
local worldName=text(worldCard,"WorldName","KORCZAK WORLD",UDim2.new(1,-20,0,24),UDim2.fromOffset(12,10),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); worldName.TextSize=12
local worldState=text(worldCard,"WorldState","UNIVERSO EM DESENVOLVIMENTO",UDim2.new(1,-20,0,32),UDim2.fromOffset(12,38),Enum.Font.GothamBold,Color3.fromRGB(168,180,199)); worldState.TextSize=9

local function layout()
 local camera=workspace.CurrentCamera
 local size=camera and camera.ViewportSize or Vector2.new(1280,720)
 local mobile=size.X<760
 if mobile then
  header.Position=UDim2.fromOffset(10,8); header.Size=UDim2.new(1,-20,0,58)
  brand.Position=UDim2.fromOffset(12,4); brand.Size=UDim2.fromOffset(180,26); brand.TextSize=18
  subtitle.Position=UDim2.fromOffset(14,31); subtitle.Size=UDim2.fromOffset(190,16); status.Visible=false
  nav.Position=UDim2.new(0,10,1,-66); nav.Size=UDim2.new(1,-20,0,54)
  local w=(size.X-36)/5
  for i,name in ipairs(tabs) do local b=navButtons[name]; b.Position=UDim2.fromOffset((i-1)*(w+3),0); b.Size=UDim2.fromOffset(w,50); b.TextSize=9 end
  panel.Position=UDim2.fromOffset(10,math.max(78,size.Y-390)); panel.Size=UDim2.new(1,-20,0,310); worldCard.Visible=false
 else
  header.Position=UDim2.fromOffset(24,18); header.Size=UDim2.new(1,-48,0,72)
  brand.Position=UDim2.fromOffset(20,8); brand.Size=UDim2.fromOffset(210,30); brand.TextSize=23
  subtitle.Position=UDim2.fromOffset(22,39); subtitle.Size=UDim2.fromOffset(260,20); status.Visible=true
  nav.Position=UDim2.fromOffset(24,126); nav.Size=UDim2.fromOffset(190,270)
  for i,name in ipairs(tabs) do local b=navButtons[name]; b.Position=UDim2.fromOffset(0,(i-1)*54); b.Size=UDim2.fromOffset(184,46); b.TextSize=12 end
  panel.Position=UDim2.new(1,-386,0,112); panel.Size=UDim2.new(0,360,1,-136); worldCard.Visible=true
 end
end
profileUpdated.OnClientEvent:Connect(function(data,reason)
 pcall(function() catalog=getCatalog:InvokeServer() end)
 if typeof(data)=="table" then profile=data; showTab(active) end
 if reason=="NotesSaved" then toast("Anotações salvas.",true)
 elseif reason=="OutfitSaved" then toast("Aparência salva.",true) end
end)
feedback.OnClientEvent:Connect(function(ok,message) toast(message,ok==true) end)
pcall(function() catalog=getCatalog:InvokeServer() end)
local function bindLayout()
 layout()
 local cam=workspace.CurrentCamera
 if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindLayout)
bindLayout()
if getSnapshot() then showTab("Personagem") else
 task.spawn(function() for _=1,10 do task.wait(1); if getSnapshot() then showTab(active); return end end end)
end
