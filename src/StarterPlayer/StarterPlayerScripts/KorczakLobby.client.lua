-- Lobby visual do Korczak World: avatar real, câmera fixa e cinco áreas de menu.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local ContextActionService=game:GetService("ContextActionService")
local StarterGui=game:GetService("StarterGui")
local UserInputService=game:GetService("UserInputService")
local Lighting=game:GetService("Lighting")
local TextChatService=game:GetService("TextChatService")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
local IconAssets=require(ReplicatedStorage:WaitForChild("KorczakIconAssets"))
if Config.RuntimeMode~="Lobby" then return end
local player=Players.LocalPlayer
local guiParent=player:WaitForChild("PlayerGui")
local getProfile=ReplicatedStorage:WaitForChild("LobbyGetProfile",10)
local saveNotes=ReplicatedStorage:WaitForChild("LobbySaveNotes",10)
local saveWorldNotes=ReplicatedStorage:WaitForChild("LobbySaveWorldNotes",10)
local saveSettings=ReplicatedStorage:WaitForChild("LobbySaveSettings",10)
local allocateStat=ReplicatedStorage:WaitForChild("LobbyAllocateStat",10)
local applyOutfit=ReplicatedStorage:WaitForChild("LobbyApplyOutfit",10)
local profileUpdated=ReplicatedStorage:WaitForChild("LobbyProfileUpdated",10)
local feedback=ReplicatedStorage:WaitForChild("LobbyActionFeedback",10)
local gameplayAction=ReplicatedStorage:WaitForChild("KorczakGameplayAction",10)
local getCatalog=ReplicatedStorage:WaitForChild("KorczakGetCatalog",10)
local rotateAvatar=ReplicatedStorage:WaitForChild("LobbyRotateAvatar",30)
local catalog=nil
if not(getProfile and saveNotes and saveWorldNotes and saveSettings and allocateStat and applyOutfit and profileUpdated and feedback and gameplayAction and getCatalog and rotateAvatar) then warn("[KorczakLobby] Um ou mais remotes ainda não chegaram; a interface será exibida em modo parcial.") end

local function disableDefaultControls()
 local scripts=player:FindFirstChild("PlayerScripts")
 local moduleScript=scripts and scripts:FindFirstChild("PlayerModule")
 if moduleScript then
  local ok,module=pcall(require,moduleScript)
  if ok and module and module.GetControls then
   local success,controls=pcall(function() return module:GetControls() end)
   if success and controls then pcall(function() controls:Disable() end) end
  end
 end
end
task.spawn(function()
 for _=1,40 do disableDefaultControls(); task.wait(.25) end
end)
local function sinkLobbyMovement()
 return Enum.ContextActionResult.Sink
end
ContextActionService:BindActionAtPriority("KorczakLobby_BlockMovement",sinkLobbyMovement,false,10000,
 Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,
 Enum.KeyCode.Up,Enum.KeyCode.Down,Enum.KeyCode.Left,Enum.KeyCode.Right,
 Enum.KeyCode.Space,Enum.KeyCode.ButtonA,Enum.KeyCode.Thumbstick1)
player.CharacterAdded:Connect(function(character)
 task.defer(disableDefaultControls)
 local humanoid=character:WaitForChild("Humanoid",10)
 if humanoid then
  humanoid.WalkSpeed=0; humanoid.JumpPower=0; humanoid.JumpHeight=0; humanoid.AutoRotate=false
  pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping,false) end)
 end
end)
disableDefaultControls()
for _,kind in ipairs({Enum.CoreGuiType.Backpack,Enum.CoreGuiType.Health,Enum.CoreGuiType.PlayerList,Enum.CoreGuiType.EmotesMenu,Enum.CoreGuiType.Chat}) do
 pcall(function() StarterGui:SetCoreGuiEnabled(kind,false) end)
end
pcall(function() TextChatService.ChatWindowConfiguration.Enabled=false end)
pcall(function() TextChatService.ChatInputBarConfiguration.Enabled=false end)
task.spawn(function()
 for _=1,20 do
  pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat,false) end)
  pcall(function() TextChatService.ChatWindowConfiguration.Enabled=false end)
  pcall(function() TextChatService.ChatInputBarConfiguration.Enabled=false end)
  task.wait(.5)
 end
end)
local blur=Lighting:FindFirstChild("KorczakLobbyBlur") or Instance.new("BlurEffect")
blur.Name="KorczakLobbyBlur"; blur.Size=0; blur.Parent=Lighting
local cameraBindName="KorczakLobby_CameraLock"
local function updateCamera()
 local camera=workspace.CurrentCamera
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not camera then return end
 camera.CameraType=Enum.CameraType.Scriptable
 camera.CameraSubject=nil
 camera.FieldOfView=34
 local base=root and root.Position or Vector3.new(0,4.15,0)
 local target=base+Vector3.new(0,2.45,0)
 -- Mantém a câmera no lado para o qual o avatar está virado, enquadrando-o de frente.
 local forward=root and Vector3.new(root.CFrame.LookVector.X,0,root.CFrame.LookVector.Z) or Vector3.new(0,0,1)
 if forward.Magnitude<0.001 then forward=Vector3.new(0,0,1) else forward=forward.Unit end
 local cameraPosition=base+forward*25+Vector3.new(0,3.0,0)
 camera.CFrame=CFrame.lookAt(cameraPosition,target)
 camera.Focus=CFrame.new(target)
end
local function bindCamera()
 RunService:UnbindFromRenderStep(cameraBindName)
 RunService:BindToRenderStep(cameraBindName,Enum.RenderPriority.Camera.Value+1,updateCamera)
 updateCamera()
end
player.CharacterAdded:Connect(function() task.wait(.2); bindCamera(); disableDefaultControls() end)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
bindCamera()

-- Arrastar fora dos controles gira somente o avatar. A câmera permanece fixa.
local panel,header
local rotating=false
local lastPointerX=nil
local activeTouchInput=nil
local function pointerOverGui(position)
 local ok,objects=pcall(function() return guiParent:GetGuiObjectsAtPosition(position.X,position.Y) end)
 if not ok then return false end
 for _,object in ipairs(objects) do
  if object:IsA("GuiButton") or object:IsA("TextBox") then return true end
  if panel and (object==panel or object:IsDescendantOf(panel)) then return true end
  if header and (object==header or object:IsDescendantOf(header)) then return true end
 end
 -- Frames de fundo transparentes não bloqueiam mais o arraste sobre o avatar.
 return false
end
local function rotateFromX(x)
 if lastPointerX then
  local delta=math.clamp((x-lastPointerX)*0.012,-0.30,0.30)
  if math.abs(delta)>0.001 and rotateAvatar then rotateAvatar:FireServer(delta) end
 end
 lastPointerX=x
end
UserInputService.InputBegan:Connect(function(input,processed)
 if input.UserInputType==Enum.UserInputType.MouseButton1 then
  local pos=UserInputService:GetMouseLocation()
  if not pointerOverGui(pos) then rotating=true; lastPointerX=pos.X end
 elseif input.UserInputType==Enum.UserInputType.Touch then
  if not pointerOverGui(input.Position) then activeTouchInput=input; lastPointerX=input.Position.X end
 end
end)
UserInputService.InputChanged:Connect(function(input)
 if rotating and input.UserInputType==Enum.UserInputType.MouseMovement then rotateFromX(input.Position.X) end
end)
UserInputService.TouchMoved:Connect(function(input,processed)
 if activeTouchInput==input then rotateFromX(input.Position.X) end
end)
UserInputService.InputEnded:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.MouseButton1 then rotating=false; lastPointerX=nil end
 if activeTouchInput==input and input.UserInputType==Enum.UserInputType.Touch then activeTouchInput=nil; lastPointerX=nil end
end)

local old=guiParent:FindFirstChild("KorczakLobby"); if old then old:Destroy() end
local gui=Instance.new("ScreenGui"); gui.Name="KorczakLobby"; gui.ResetOnSpawn=false
gui.IgnoreGuiInset=true; gui.DisplayOrder=100; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=guiParent
local bg=Instance.new("Frame"); bg.Name="Background"; bg.Size=UDim2.fromScale(1,1)
bg.BackgroundTransparency=1; bg.BorderSizePixel=0; bg.Parent=gui
local function round(obj,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r); c.Parent=obj end
local function outline(obj)
 local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(190,194,198); s.Transparency=.12; s.Thickness=1.5; s.Parent=obj
end
local function buttonOutline(obj)
 local s=Instance.new("UIStroke"); s.Color=Color3.fromRGB(0,0,0); s.Transparency=0; s.Thickness=1.5; s.Parent=obj
end

-- Ícones vetoriais próprios, desenhados com traços Roblox UI (sem emojis ou fontes de símbolos).
local ICON_INK=Color3.fromRGB(12,15,18)
local function iconCanvas(parent,name)
 local c=Instance.new("Frame"); c.Name=name; c.Size=UDim2.fromScale(.72,.72)
 c.AnchorPoint=Vector2.new(.5,.5); c.Position=UDim2.fromScale(.5,.5)
 c.BackgroundTransparency=1; c.BorderSizePixel=0; c.Parent=parent
 local aspect=Instance.new("UIAspectRatioConstraint"); aspect.AspectRatio=1; aspect.Parent=c
 return c
end
local function iconLine(parent,x1,y1,x2,y2,thickness,color,gradient)
 local dx,dy=x2-x1,y2-y1; local length=math.sqrt(dx*dx+dy*dy)
 local l=Instance.new("Frame"); l.Name="Stroke"; l.AnchorPoint=Vector2.new(.5,.5)
 l.Position=UDim2.fromScale((x1+x2)/200,(y1+y2)/200); l.Size=UDim2.new(length/100,0,thickness/100,0)
 l.Rotation=math.deg(math.atan2(dy,dx)); l.BackgroundColor3=color or ICON_INK
 l.BorderSizePixel=0; l.Parent=parent
 local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(1,0); corner.Parent=l
 if gradient then local g=Instance.new("UIGradient"); g.Color=ColorSequence.new(gradient[1],gradient[2]); g.Rotation=0; g.Parent=l end
 return l
end
local function iconRing(parent,x,y,w,h,thickness,color)
 local r=Instance.new("Frame"); r.AnchorPoint=Vector2.new(.5,.5); r.Position=UDim2.fromScale(x/100,y/100)
 r.Size=UDim2.fromScale(w/100,h/100); r.BackgroundTransparency=1; r.BorderSizePixel=0; r.Parent=parent
 local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(1,0); c.Parent=r
 local st=Instance.new("UIStroke"); st.Color=color or ICON_INK; st.Thickness=thickness or 3; st.Parent=r
 return r
end
local ICON_ASSET_KEYS={
 Personagem="Perfil", ["Inventário"]="Inventario", ["Missões"]="Missoes",
 ["Objetivos"]="Objetivos", ["Anotações"]="Anotacoes", ["Configurações"]="Config",
 Joia="Esmeraldas", Mais="Comprar",
}
local function drawIcon(parent,kind)
 local key=ICON_ASSET_KEYS[kind]
 local assetId=key and IconAssets[key]
 if type(assetId)=="string" and assetId~="" then
  local image=Instance.new("ImageLabel")
  image.Name="UploadedPNGIcon"
  image.BackgroundTransparency=1
  image.BorderSizePixel=0
  image.AnchorPoint=Vector2.new(.5,.5)
  image.Position=kind=="Joia" and UDim2.new(.5,0,.5,-2) or UDim2.fromScale(.5,.5)
  image.Size=UDim2.fromScale(kind=="Joia" and 1.5 or .88,kind=="Joia" and 1.5 or .88)
  image.ZIndex=kind=="Joia" and 1000 or parent.ZIndex+1
  image.ScaleType=Enum.ScaleType.Fit
   if kind=="Joia" then
    -- Recorte mais amplo para preservar a silhueta completa do diamante.
    image.ImageRectOffset=Vector2.new(300,50)
    image.ImageRectSize=Vector2.new(1200,900)
   end
  image.Image="rbxassetid://"..assetId
  image.Parent=parent
  return image
 end
 local c=iconCanvas(parent,"OriginalIcon")
 if kind=="Personagem" then
  iconRing(c,50,29,27,27,3)
  iconLine(c,22,83,25,72,3); iconLine(c,25,72,35,62,3); iconLine(c,35,62,50,58,3)
  iconLine(c,50,58,65,62,3); iconLine(c,65,62,75,72,3); iconLine(c,75,72,78,83,3)
  iconLine(c,22,83,78,83,3)
 elseif kind=="Inventário" then
  iconLine(c,25,38,25,82,3); iconLine(c,25,82,75,82,3); iconLine(c,75,82,75,38,3); iconLine(c,75,38,25,38,3)
  iconLine(c,36,38,36,28,3); iconLine(c,36,28,64,28,3); iconLine(c,64,28,64,38,3)
  iconLine(c,25,48,75,48,2.5); iconLine(c,50,48,50,57,2.5)
 elseif kind=="Missões" then
  iconLine(c,50,18,50,61,7); iconRing(c,50,80,8,8,3)
 elseif kind=="Anotações" then
  iconLine(c,30,17,70,17,3); iconLine(c,70,17,70,84,3); iconLine(c,70,84,30,84,3); iconLine(c,30,84,30,17,3)
  for y=34,67,16 do iconLine(c,42,y,61,y,2.6) end
  for y=27,75,12 do iconLine(c,23,y,29,y,2.5) end
 elseif kind=="Objetivos" then
  iconRing(c,50,50,72,72,3); iconRing(c,50,50,46,46,3); iconRing(c,50,50,18,18,3)
 elseif kind=="Configurações" then
  iconRing(c,50,50,36,36,3.5)
  iconRing(c,50,50,13,13,3)
  for a=0,7 do local ang=a*math.pi/4; local x1=50+21*math.cos(ang); local y1=50+21*math.sin(ang); local x2=50+35*math.cos(ang); local y2=50+35*math.sin(ang); iconLine(c,x1,y1,x2,y2,6) end
 elseif kind=="Joia" then
  local blue=Color3.fromRGB(65,185,255); local pink=Color3.fromRGB(244,104,190)
  iconLine(c,15,34,35,15,3,blue); iconLine(c,35,15,65,15,3,blue); iconLine(c,65,15,85,34,3,blue)
  iconLine(c,15,34,50,87,3,blue); iconLine(c,85,34,50,87,3,blue); iconLine(c,15,34,85,34,3,pink)
  iconLine(c,35,15,50,87,2.8,blue,{blue,pink}); iconLine(c,65,15,50,87,2.8,pink,{pink,blue})
  iconLine(c,15,34,35,15,2.5,pink,{pink,blue}); iconLine(c,65,15,85,34,2.5,blue,{blue,pink})
 elseif kind=="Mais" then
  local yellow=Color3.fromRGB(255,211,64)
  iconLine(c,50,24,50,76,7,yellow); iconLine(c,24,50,76,50,7,yellow)
 end
 return c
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
 b.BackgroundColor3=Color3.fromRGB(78,82,86); b.BackgroundTransparency=.15; b.BorderSizePixel=0; b.AutoButtonColor=true
 b.Text=value; b.TextColor3=Color3.fromRGB(230,234,243); b.TextSize=12; b.Font=Enum.Font.GothamBold
 b.Parent=parent; round(b,9); buttonOutline(b); b.Activated:Connect(callback); return b
end
local profile={}
local toast
header=Instance.new("Frame"); header.Name="Header"; header.Position=UDim2.new(0,0,0,0)
header.Size=UDim2.new(.70,0,0,78); header.BackgroundColor3=Color3.fromRGB(48,51,53); header.BackgroundTransparency=.30
header.BorderSizePixel=0; header.Parent=gui
local headerTip=Instance.new("Frame"); headerTip.Name="HeaderDiagonalTip"; headerTip.Size=UDim2.fromOffset(78,78)
headerTip.Position=UDim2.new(1,0,0,0); headerTip.BackgroundColor3=header.BackgroundColor3
headerTip.BackgroundTransparency=.30; headerTip.BorderSizePixel=0; headerTip.ZIndex=header.ZIndex; headerTip.Parent=gui
local tipGradient=Instance.new("UIGradient"); tipGradient.Rotation=45
 tipGradient.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(.499,0),NumberSequenceKeypoint.new(.501,1),NumberSequenceKeypoint.new(1,1)})
 tipGradient.Parent=headerTip
local avatar=Instance.new("ImageLabel"); avatar.Name="RobloxAvatar"; avatar.Size=UDim2.fromOffset(62,62)
avatar.Position=UDim2.fromOffset(28,8); avatar.BackgroundColor3=Color3.fromRGB(58,62,62); avatar.BorderSizePixel=0; avatar.Parent=header; round(avatar,31); outline(avatar)
task.spawn(function()
 local ok,url=pcall(function() return Players:GetUserThumbnailAsync(player.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size100x100) end)
 if ok and avatar.Parent then avatar.Image=url end
end)
local playerName=text(header,"PlayerName",player.DisplayName,UDim2.new(.38,0,1,0),UDim2.fromOffset(116,0),Enum.Font.Garamond,Color3.fromRGB(255,248,239)); playerName.TextSize=34
local emerald=Instance.new("Frame"); emerald.Name="EmeraldIcon"; emerald.Size=UDim2.fromOffset(44,44); emerald.Position=UDim2.new(.53,0,0,17); emerald.BackgroundTransparency=1; emerald.ZIndex=999; emerald.Parent=header; drawIcon(emerald,"Joia")
local gems=text(header,"EmeraldBalance",tostring(profile.gems or 0),UDim2.fromOffset(60,44),UDim2.new(.59,0,0,17),Enum.Font.Garamond,Color3.fromRGB(255,248,239)); gems.TextSize=30
local function applyLobbySettings()
 local settings=profile.settings or {}
 local blurEnabled=settings.Blur==true
 blur.Size=blurEnabled and 8 or 0
 local headerVisible=settings.HideHeader~=true
 header.Visible=headerVisible
 headerTip.Visible=headerVisible
 Lighting.GlobalShadows=settings.ReducedEffects~=true
end

local addGems=Instance.new("TextButton"); addGems.Name="AddCurrency"; addGems.Size=UDim2.fromOffset(42,42); addGems.Position=UDim2.new(.84,0,0,17)
addGems.BackgroundColor3=Color3.fromRGB(78,82,86); addGems.BackgroundTransparency=.15; addGems.BorderSizePixel=0; addGems.Text=""; addGems.Parent=header; round(addGems,21); buttonOutline(addGems); drawIcon(addGems,"Mais")
local showTab
addGems.Activated:Connect(function() if showTab then showTab("Loja") end; panel.Visible=true end)
local nav=Instance.new("Frame"); nav.Name="Navigation"; nav.BackgroundTransparency=1; nav.Parent=gui
panel=Instance.new("Frame"); panel.Name="ContentPanel"; panel.BackgroundColor3=Color3.fromRGB(17,23,37)
panel.Position=UDim2.new(0,96,0,94); panel.AnchorPoint=Vector2.new(0,0); panel.Size=UDim2.new(1,-116,1,-114)
panel.BackgroundTransparency=.10; panel.BorderSizePixel=0; panel.Parent=gui
-- Área de conteúdo contínua, ocupando a tela como uma página de site, sem cartão flutuante.

local closePanel=Instance.new("TextButton"); closePanel.Name="ClosePanel"; closePanel.Size=UDim2.fromOffset(30,30)
closePanel.Position=UDim2.new(1,-40,0,8); closePanel.BackgroundColor3=Color3.fromRGB(78,82,86); closePanel.BackgroundTransparency=.15
closePanel.BorderSizePixel=0; closePanel.Text="×"; closePanel.TextColor3=Color3.fromRGB(235,239,247)
closePanel.TextSize=22; closePanel.Font=Enum.Font.GothamBold; closePanel.Parent=panel; round(closePanel,15); buttonOutline(closePanel)
closePanel.Visible=false
local scroll=Instance.new("ScrollingFrame"); scroll.Name="PageScroll"; scroll.Position=UDim2.fromOffset(12,46)
scroll.Size=UDim2.new(1,-24,1,-58); scroll.BackgroundTransparency=1; scroll.BorderSizePixel=0
scroll.ScrollBarThickness=3; scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.CanvasSize=UDim2.new()
scroll.Parent=panel
local page=Instance.new("Frame"); page.Name="Page"; page.Size=UDim2.new(1,-6,0,620); page.BackgroundTransparency=1; page.Parent=scroll
local profile={}
local active="Personagem"
local navButtons={}
toast=function(message,success)
 local previous=gui:FindFirstChild("LobbyToast"); if previous then previous:Destroy() end
 local t=Instance.new("TextLabel"); t.Name="LobbyToast"; t.AnchorPoint=Vector2.new(.5,0)
 t.Position=UDim2.new(.5,0,0,100); t.Size=UDim2.new(.72,0,0,42)
 t.BackgroundColor3=success and Color3.fromRGB(37,78,68) or Color3.fromRGB(93,49,54)
 t.BorderSizePixel=0; t.Text=tostring(message or ""); t.TextColor3=Color3.new(1,1,1)
 t.TextSize=12; t.Font=Enum.Font.GothamBold; t.TextWrapped=true; t.Parent=gui; round(t,9)
 task.delay(3,function() if t.Parent then t:Destroy() end end)
end
local function getSnapshot()
 if not getProfile then return false end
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
local WORLD_LIST={
 {id="OuterPirates",label="OUTER PIRATES"},
 {id="GrimoireKiller",label="GRIMOIRE KILLER"},
 {id="KorczakWorld",label="KORCZAK WORLD"},
 {id="KorczakSouls",label="KORCZAK SOULS"},
 {id="SoulsHunter",label="SOULS HUNTER"},
}
local worldLabels={OuterPirates="Outer Pirates",GrimoireKiller="Grimoire Killer",KorczakWorld="Korczak World",KorczakSouls="Korczak Souls",SoulsHunter="Souls Hunter"}
local selectedWorld="KorczakWorld"
local function pageCard(name,y,height)
 local f=Instance.new("Frame"); f.Name=name; f.Position=UDim2.fromOffset(8,y); f.Size=UDim2.new(1,-22,0,height)
 f.BackgroundColor3=Color3.fromRGB(29,38,56); f.BackgroundTransparency=.12; f.BorderSizePixel=0; f.Parent=page; round(f,9); outline(f); return f
end
local function worldSelector(y)
 local holder=Instance.new("Frame"); holder.Name="WorldSelector"; holder.Position=UDim2.fromOffset(8,y)
 holder.Size=UDim2.new(1,-22,0,76); holder.BackgroundTransparency=1; holder.Parent=page
 local grid=Instance.new("UIGridLayout"); grid.CellPadding=UDim2.fromOffset(5,5); grid.CellSize=UDim2.new(.32,-4,0,32); grid.SortOrder=Enum.SortOrder.LayoutOrder; grid.Parent=holder
 for index,world in ipairs(WORLD_LIST) do
  local b=Instance.new("TextButton"); b.Name="World_"..world.id; b.LayoutOrder=index
  b.BackgroundColor3=selectedWorld==world.id and Color3.fromRGB(119,91,55) or Color3.fromRGB(55,65,83)
  b.BackgroundTransparency=.08; b.BorderSizePixel=0; b.Text=world.label; b.TextColor3=Color3.fromRGB(240,242,248)
  b.TextSize=9; b.TextWrapped=true; b.Font=Enum.Font.GothamBold; b.Parent=holder; round(b,7); outline(b)
  b.Activated:Connect(function() selectedWorld=world.id; showTab(active) end)
 end
 return y+82
end
local function getWorldData()
 local all=profile.worlds or {}
 local data=all[selectedWorld] or {}
 if selectedWorld=="KorczakWorld" then
  data={
   inventory=profile.inventory or {},equipment=profile.equipment or {},
   missions=profile.missions or {},objectives=profile.objectives or {},
   notes=profile.notes or "",history=profile.history or {},
   achievements=profile.achievements or {},claimedMissions=profile.claimedMissions or {},
  }
 end
 return data
end
showTab=function(tab)
 active=tab
 for _,child in ipairs(page:GetChildren()) do child:Destroy() end
 if tab=="Personagem" then
  addTitle("PERFIL DO JOGADOR","Informações da conta, progressão, atributos, habilidades e aparência.")
  local card=pageCard("IdentityCard",84,86)
  local thumb=Instance.new("ImageLabel"); thumb.Name="ProfileAvatar"; thumb.Size=UDim2.fromOffset(66,66); thumb.Position=UDim2.fromOffset(10,10)
  thumb.BackgroundColor3=Color3.fromRGB(54,64,82); thumb.BorderSizePixel=0; thumb.Parent=card; round(thumb,33)
  task.spawn(function() local ok,url=pcall(function() return Players:GetUserThumbnailAsync(player.UserId,Enum.ThumbnailType.AvatarBust,Enum.ThumbnailSize.Size150x150) end); if ok and thumb.Parent then thumb.Image=url end end)
  local identity=text(card,"Identity",player.DisplayName.."\n@"..player.Name,UDim2.new(1,-94,0,58),UDim2.fromOffset(86,12),Enum.Font.GothamBold); identity.TextSize=14
  local level=text(page,"Level","NÍVEL "..tostring(profile.level or 1),UDim2.new(1,-20,0,25),UDim2.fromOffset(8,180),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); level.TextSize=15
  local current=tonumber(profile.experience) or 0; local required=tonumber(profile.experienceToNextLevel) or 0
  local xpBack=Instance.new("Frame"); xpBack.Position=UDim2.fromOffset(8,210); xpBack.Size=UDim2.new(1,-22,0,12); xpBack.BackgroundColor3=Color3.fromRGB(42,50,67); xpBack.BorderSizePixel=0; xpBack.Parent=page; round(xpBack,6)
  local xpFill=Instance.new("Frame"); xpFill.Size=UDim2.fromScale(required>0 and math.clamp(current/required,0,1) or 1,1); xpFill.BackgroundColor3=Color3.fromRGB(197,158,91); xpFill.BorderSizePixel=0; xpFill.Parent=xpBack; round(xpFill,6)
  text(page,"XP",current.." / "..(required>0 and required or "MAX").." XP",UDim2.new(1,-20,0,20),UDim2.fromOffset(8,225),Enum.Font.Gotham).TextSize=10
  local wallet=text(page,"Wallet","OURO  "..tostring(profile.gold or 0).."     GEMAS  "..tostring(profile.gems or 0),UDim2.new(1,-20,0,24),UDim2.fromOffset(8,250),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); wallet.TextSize=11
  text(page,"Points","PONTOS DISPONÍVEIS: "..tostring(profile.statPoints or 0),UDim2.new(1,-20,0,24),UDim2.fromOffset(8,280),Enum.Font.GothamBold,Color3.fromRGB(141,215,190)).TextSize=11
  addSection("ATRIBUTOS",310); local y=340
  for _,def in ipairs(Config.StatDefinitions) do
   local val=profile.stats and profile.stats[def.key] or 1
   text(page,"Stat_"..def.key,def.label.."     "..tostring(val),UDim2.new(1,-82,0,30),UDim2.fromOffset(8,y),Enum.Font.GothamMedium).TextSize=12
   makeButton(page,"Add_"..def.key,"+",UDim2.fromOffset(42,28),UDim2.new(1,-56,0,y),function() if allocateStat then allocateStat:FireServer(def.key) end end); y+=34
  end
  addSection("HABILIDADES",y+2); y+=32
  for id,skill in pairs(catalog and catalog.skills or {}) do
   local unlocked=table.find(profile.unlockedSkills or {},id)~=nil
   text(page,"Skill_"..id,skill.name.." • Nv. "..tostring(skill.level).." • Energia "..tostring(skill.energy),UDim2.new(1,-116,0,34),UDim2.fromOffset(8,y),Enum.Font.GothamMedium).TextSize=10
   if unlocked then makeButton(page,"SkillSlot_"..id,"SLOT 1",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() if gameplayAction then gameplayAction:FireServer("AssignSkill","1",id) end end)
   else makeButton(page,"UnlockSkill_"..id,"DESBLOQ.",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() if gameplayAction then gameplayAction:FireServer("UnlockSkill",id) end end) end
   y+=38
  end
  addSection("APARÊNCIA",y+4); y+=34
  text(page,"WardrobeHelp","Personalize a roupa usando IDs de camisa e calça do catálogo Roblox. Use 0 para manter a peça original.",UDim2.new(1,-18,0,34),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(166,178,199)).TextSize=10
  text(page,"ShirtLabel","CAMISA (ID)",UDim2.new(1,-16,0,18),UDim2.fromOffset(8,y+36),Enum.Font.GothamBold).TextSize=10
  local shirt=input("ShirtId","ID da camisa",y+56,tostring(profile.shirtAssetId or 0),36)
  text(page,"PantsLabel","CALÇA (ID)",UDim2.new(1,-16,0,18),UDim2.fromOffset(8,y+98),Enum.Font.GothamBold).TextSize=10
  local pants=input("PantsId","ID da calça",y+118,tostring(profile.pantsAssetId or 0),36)
  makeButton(page,"ApplyOutfit","SALVAR APARÊNCIA",UDim2.new(1,-22,0,38),UDim2.fromOffset(8,y+164),function()
   local s,p=tonumber(shirt.Text),tonumber(pants.Text)
   if not s or not p then toast("Informe IDs numéricos válidos.",false); return end
   if applyOutfit then applyOutfit:FireServer(s,p) end
  end)
  page.Size=UDim2.new(1,-6,0,y+214)
 elseif tab=="Loja" then
  addTitle("LOJA DE GEMAS","Escolha um pacote de gemas. Os valores em dinheiro não são exibidos.")
  local packages={50,100,250,500,1000}; local y=100
  for _,amount in ipairs(packages) do
   local card=pageCard("GemPack_"..amount,y,76)
   local gemIcon=Instance.new("ImageLabel"); gemIcon.Name="GemIcon"; gemIcon.BackgroundTransparency=1; gemIcon.Size=UDim2.fromOffset(46,46); gemIcon.Position=UDim2.fromOffset(12,15); gemIcon.ScaleType=Enum.ScaleType.Fit; gemIcon.Image="rbxassetid://"..tostring(IconAssets.Esmeraldas or "0"); gemIcon.Parent=card
   text(card,"Amount",tostring(amount).." GEMAS",UDim2.new(1,-150,1,0),UDim2.fromOffset(68,0),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)).TextSize=16
   makeButton(card,"Select","COMPRAR",UDim2.fromOffset(112,36),UDim2.new(1,-124,.5,-18),function()
    if gameplayAction then gameplayAction:FireServer("BuyGems",tostring(amount))
    else toast("Sistema de compras indisponível no momento.",false) end
   end)
   y+=86
  end
  page.Size=UDim2.new(1,-6,0,y+12)
 elseif tab=="Inventário" then
  addTitle("INVENTÁRIO","Cada mundo possui itens e equipamentos independentes.")
  local y=worldSelector(88); local data=getWorldData()
  local worldName=worldLabels[selectedWorld] or selectedWorld
  local title=text(page,"SelectedWorld","INVENTÁRIO • "..string.upper(worldName),UDim2.new(1,-18,0,24),UDim2.fromOffset(8,y),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)); title.TextSize=12; y+=30
  addSection("ITENS",y); y+=28
  local items=data.inventory or {}
  if #items==0 then text(page,"EmptyInventory","Este inventário ainda está vazio. Os itens deste mundo aparecerão aqui.",UDim2.new(1,-20,0,48),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)).TextSize=11; y+=56
  else
   for index,item in ipairs(items) do
    text(page,"Item_"..index,(item.name or item.itemId).."  x"..tostring(item.quantity or 1).."  •  "..tostring(item.rarity or "Comum"),UDim2.new(1,-112,0,34),UDim2.fromOffset(8,y),Enum.Font.GothamMedium).TextSize=11
    local def=catalog and catalog.items and catalog.items[item.itemId]
    if def and def.slot then makeButton(page,"Equip_"..index,"EQUIPAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() if gameplayAction then gameplayAction:FireServer("Equip",item.itemId) end end)
    elseif def and def.category=="Consumable" then makeButton(page,"Use_"..index,"USAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+2),function() if gameplayAction then gameplayAction:FireServer("UseItem",item.itemId) end end) end
    y+=38
   end
  end
  addSection("EQUIPAMENTOS",y+4); y+=34
  for _,slot in ipairs({{"Weapon","Arma"},{"Armor","Armadura"},{"Accessory1","Acessório 1"},{"Accessory2","Acessório 2"}}) do
   text(page,"Slot_"..slot[1],slot[2].."  •  "..tostring((data.equipment or {})[slot[1]] or "Vazio"),UDim2.new(1,-20,0,28),UDim2.fromOffset(8,y),Enum.Font.Gotham).TextSize=11; y+=32
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 elseif tab=="Missões" then
  addTitle("MISSÕES","As missões são organizadas separadamente para cada mundo.")
  local y=worldSelector(88); local data=getWorldData()
  addSection("MISSÕES DISPONÍVEIS • "..string.upper(worldLabels[selectedWorld]),y); y+=30
  local worldMissions={}
  if selectedWorld=="KorczakWorld" then
   for id,m in pairs(catalog and catalog.missions or {}) do worldMissions[id]=m end
  end
  local startedIds={}
  for _,record in ipairs(data.missions or {}) do startedIds[record.id]=true end
  for id,mission in pairs(worldMissions) do
   if not startedIds[id] then
    text(page,"AvailableMission_"..id,mission.title.."\n"..mission.description,UDim2.new(1,-116,0,48),UDim2.fromOffset(8,y),Enum.Font.GothamMedium).TextSize=10
    makeButton(page,"StartMission_"..id,"INICIAR",UDim2.fromOffset(88,28),UDim2.new(1,-98,0,y+8),function() if gameplayAction then gameplayAction:FireServer("StartMission",id) end end); y+=54
   end
  end
  if #(data.missions or {})==0 and next(worldMissions)==nil then text(page,"EmptyMissions","Este mundo ainda não possui missões cadastradas.",UDim2.new(1,-20,0,48),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)).TextSize=11; y+=54 end
  addSection("SEU PROGRESSO",y+4); y+=34
  for i,item in ipairs(data.missions or {}) do
   text(page,"Mission_"..i,(item.title or item.id).." • "..tostring(item.status or "ACTIVE").."\n"..tostring(item.description or "").."  "..tostring(item.progress or 0).."/"..tostring(item.target or 1),UDim2.new(1,-20,0,48),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(210,218,231)).TextSize=10; y+=54
   if item.status=="COMPLETED" and not table.find(data.claimedMissions or profile.claimedMissions or {},item.id) then
    makeButton(page,"Claim_"..item.id,"RESGATAR RECOMPENSA",UDim2.new(1,-22,0,30),UDim2.fromOffset(8,y),function() if gameplayAction then gameplayAction:FireServer("ClaimMission",item.id) end end); y+=36
   end
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 elseif tab=="Objetivos" then
  addTitle("OBJETIVOS","Metas e conquistas separadas por mundo.")
  local y=worldSelector(88); local data=getWorldData()
  addSection("OBJETIVOS • "..string.upper(worldLabels[selectedWorld]),y); y+=30
  if #(data.objectives or {})==0 then text(page,"EmptyObjectives","Nenhum objetivo registrado neste mundo ainda.",UDim2.new(1,-20,0,46),UDim2.fromOffset(8,y),Enum.Font.Gotham,Color3.fromRGB(192,201,218)).TextSize=11; y+=52
  else
   for i,item in ipairs(data.objectives) do
    text(page,"Objective_"..i,(item.title or item.id).."\n"..tostring(item.progress or 0).."/"..tostring(item.target or 1).." • "..tostring(item.status or "ACTIVE"),UDim2.new(1,-20,0,46),UDim2.fromOffset(8,y),Enum.Font.GothamMedium).TextSize=11; y+=52
   end
  end
  addSection("CONQUISTAS DESTE MUNDO",y+4); y+=34
  for id,achievement in pairs(catalog and catalog.achievements or {}) do
   local unlocked=selectedWorld=="KorczakWorld" and table.find(data.achievements or {},id)~=nil
   text(page,"Achievement_"..id,(unlocked and "✓ " or "◇ ")..achievement.name.." • "..achievement.description,UDim2.new(1,-20,0,34),UDim2.fromOffset(8,y),Enum.Font.Gotham).TextSize=10; y+=38
  end
  page.Size=UDim2.new(1,-6,0,y+20)
 elseif tab=="Anotações" then
  addTitle("ANOTAÇÕES","Cadernos independentes para cada mundo.")
  local y=worldSelector(88); local data=getWorldData()
  text(page,"NotesWorld","CADERNO • "..string.upper(worldLabels[selectedWorld]),UDim2.new(1,-18,0,24),UDim2.fromOffset(8,y),Enum.Font.GothamBold,Color3.fromRGB(241,207,143)).TextSize=12
  local box=input("Notes","Anotações deste mundo...",y+30,data.notes or "",260)
  makeButton(page,"SaveNotes","SALVAR ANOTAÇÕES",UDim2.new(1,-22,0,40),UDim2.fromOffset(8,y+304),function()
   if selectedWorld=="KorczakWorld" and saveNotes then saveNotes:FireServer(box.Text)
   elseif saveWorldNotes then saveWorldNotes:FireServer(selectedWorld,box.Text)
   else toast("Salvamento de anotações indisponível.",false) end
  end)
  text(page,"Limit","Limite: "..Config.MaxNotesLength.." caracteres.",UDim2.new(1,-16,0,22),UDim2.fromOffset(8,y+352),Enum.Font.Gotham,Color3.fromRGB(150,164,187)).TextSize=10
  page.Size=UDim2.new(1,-6,0,y+390)
 elseif tab=="Configurações" then
  addTitle("CONFIGURAÇÕES","Preferências gerais do lobby.")
  local y=100
  local settings={
   {"Blur","Desfoque do fundo",false},
   {"HideHeader","Ocultar cabeçalho",false},
   {"ReducedEffects","Reduzir efeitos visuais",false},
  }
  for _,entry in ipairs(settings) do
   local card=pageCard("Setting_"..entry[1],y,54)
   text(card,"Label",entry[2],UDim2.new(1,-104,1,0),UDim2.fromOffset(12,0),Enum.Font.GothamMedium).TextSize=12
   local enabled=(profile.settings or {})[entry[1]]; if enabled==nil then enabled=entry[3] end
   local toggle=makeButton(card,"Toggle",enabled and "ATIVADO" or "DESATIVADO",UDim2.fromOffset(96,32),UDim2.new(1,-108,.5,-16),function()
    local nextValue=not enabled
    if saveSettings then saveSettings:FireServer(entry[1],nextValue) end
    profile.settings=profile.settings or {}; profile.settings[entry[1]]=nextValue
    applyLobbySettings()
    showTab("Configurações")
   end)
   toggle.BackgroundColor3=enabled and Color3.fromRGB(48,105,83) or Color3.fromRGB(75,78,85)
   y+=62
  end
  text(page,"CameraMode","CÂMERA • FIXA",UDim2.new(1,-18,0,28),UDim2.fromOffset(8,y+8),Enum.Font.GothamBold,Color3.fromRGB(141,215,190)).TextSize=12
  text(page,"AvatarMode","PERSONAGEM • GIRAR AO ARRASTAR",UDim2.new(1,-18,0,38),UDim2.fromOffset(8,y+40),Enum.Font.GothamBold,Color3.fromRGB(141,215,190)).TextSize=11
  page.Size=UDim2.new(1,-6,0,y+100)
 end
 scroll.CanvasPosition=Vector2.zero
 for name,b in pairs(navButtons) do
  b.BackgroundColor3=name==tab and Color3.fromRGB(119,91,55) or Color3.fromRGB(78,82,86)
  b.BackgroundTransparency=.15
 end
end
local tabs={"Personagem","Inventário","Missões","Objetivos","Anotações","Configurações","Loja"}
for i,name in ipairs(tabs) do
 local b=Instance.new("TextButton"); b.Name="Tab_"..name; b.Size=UDim2.fromOffset(62,62)
 b.BackgroundColor3=Color3.fromRGB(78,82,86); b.BackgroundTransparency=.15; b.BorderSizePixel=0; b.AutoButtonColor=true
 b.Text=""; b.Parent=nav; round(b,31); buttonOutline(b); drawIcon(b,name); navButtons[name]=b
 b.Activated:Connect(function()
  showTab(name)
  panel.Visible=true
 end)
end
local play=Instance.new("TextButton"); play.Name="PlayButton"; play.AnchorPoint=Vector2.new(1,1)
play.Size=UDim2.fromOffset(290,70); play.Position=UDim2.new(1,0,1,0)
play.BackgroundColor3=Color3.fromRGB(78,82,86); play.BackgroundTransparency=.15; play.BorderSizePixel=0; play.AutoButtonColor=true
play.Text="JOGAR"; play.TextColor3=Color3.fromRGB(255,248,239); play.TextSize=38; play.Font=Enum.Font.GothamBold; play.Parent=gui; buttonOutline(play)
play.Activated:Connect(function() toast("A entrada nos mundos será conectada na etapa de seleção de mundo.",false) end)

local function layout()
 local camera=workspace.CurrentCamera
 local size=camera and camera.ViewportSize or Vector2.new(1280,720)
 local mobile=size.X<760
 if mobile then
  local h=math.clamp(size.Y*.112,48,78)
  header.Position=UDim2.new(0,0,0,0); header.Size=UDim2.new(.70,0,0,h)
  headerTip.Size=UDim2.fromOffset(h,h); headerTip.Position=UDim2.new(.70,0,0,0)
  avatar.Position=UDim2.fromOffset(h*.36,h*.10); avatar.Size=UDim2.fromOffset(h*.80,h*.80)
  playerName.Position=UDim2.fromOffset(h*1.48,0); playerName.Size=UDim2.new(.38,0,1,0); playerName.TextSize=math.clamp(h*.43,19,34)
  emerald.Position=UDim2.new(.53,0,0,h*.18); emerald.Size=UDim2.fromOffset(h*.58,h*.58)
  gems.Position=UDim2.new(.59,0,0,h*.18); gems.Size=UDim2.fromOffset(h*.78,h*.62); gems.TextSize=h*.40
  addGems.Position=UDim2.new(.84,0,0,h*.18); addGems.Size=UDim2.fromOffset(h*.58,h*.58)
  local desiredButton,desiredGap=62,18
  local scale=math.min(1,(size.Y*.75)/(#tabs*desiredButton+(#tabs-1)*desiredGap))
  local buttonSize,gap=desiredButton*scale,desiredGap*scale
  local step=buttonSize+gap
  local stackHeight=#tabs*buttonSize+(#tabs-1)*gap
  nav.Position=UDim2.new(0,20,1,-(stackHeight+20)); nav.Size=UDim2.new(0,buttonSize,0,stackHeight)
  for i,name in ipairs(tabs) do local b=navButtons[name]; b.Position=UDim2.fromOffset(0,(i-1)*step); b.Size=UDim2.fromOffset(buttonSize,buttonSize); b.TextSize=16*scale end
  play.Size=UDim2.fromOffset(math.clamp(size.X*.14,112,190),math.clamp(size.Y*.075,34,52)); play.Position=UDim2.new(1,-12,1,-12); play.TextSize=math.clamp(size.Y*.043,16,27)
 else
  local h=math.clamp(size.Y*.112,58,78)
  header.Position=UDim2.new(0,0,0,0); header.Size=UDim2.new(.70,0,0,h)
  headerTip.Size=UDim2.fromOffset(h,h); headerTip.Position=UDim2.new(.70,0,0,0)
  avatar.Position=UDim2.fromOffset(h*.36,h*.10); avatar.Size=UDim2.fromOffset(h*.80,h*.80)
  playerName.Position=UDim2.fromOffset(h*1.48,0); playerName.Size=UDim2.new(.38,0,1,0); playerName.TextSize=math.clamp(h*.43,24,34)
  emerald.Position=UDim2.new(.53,0,0,h*.18); emerald.Size=UDim2.fromOffset(h*.58,h*.58)
  gems.Position=UDim2.new(.59,0,0,h*.18); gems.Size=UDim2.fromOffset(h*.78,h*.62); gems.TextSize=h*.40
  addGems.Position=UDim2.new(.84,0,0,h*.18); addGems.Size=UDim2.fromOffset(h*.58,h*.58)
  local desiredButton,desiredGap=62,18
  local scale=math.min(1,(size.Y*.75)/(#tabs*desiredButton+(#tabs-1)*desiredGap))
  local buttonSize,gap=desiredButton*scale,desiredGap*scale
  local step=buttonSize+gap
  local stackHeight=#tabs*buttonSize+(#tabs-1)*gap
  nav.Position=UDim2.new(0,20,1,-(stackHeight+20)); nav.Size=UDim2.new(0,buttonSize,0,stackHeight)
  for i,name in ipairs(tabs) do local b=navButtons[name]; b.Position=UDim2.fromOffset(0,(i-1)*step); b.Size=UDim2.fromOffset(buttonSize,buttonSize); b.TextSize=17*scale end
  play.Size=UDim2.fromOffset(math.clamp(size.X*.14,150,210),math.clamp(size.Y*.075,38,54)); play.Position=UDim2.new(1,-12,1,-12); play.TextSize=math.clamp(size.Y*.043,18,28)
 end
 panel.Visible=true
 if mobile then
  panel.Position=UDim2.new(0,76,0,math.max(82,h+10)); panel.AnchorPoint=Vector2.new(0,0)
  panel.Size=UDim2.new(1,-90,1,-math.max(102,h+30))
 else
  panel.Position=UDim2.new(0,96,0,h+16); panel.AnchorPoint=Vector2.new(0,0)
  panel.Size=UDim2.new(1,-116,1,-(h+36))
 end
end
if profileUpdated then profileUpdated.OnClientEvent:Connect(function(data,reason)
 pcall(function() if getCatalog then catalog=getCatalog:InvokeServer() end end)
 if typeof(data)=="table" then profile=data; gems.Text=tostring(profile.gems or 0); applyLobbySettings(); showTab(active) end
 if reason=="NotesSaved" then toast("Anotações salvas.",true)
 elseif reason=="OutfitSaved" then toast("Aparência salva.",true) end
end)
end
if feedback then feedback.OnClientEvent:Connect(function(ok,message) toast(message,ok==true) end) end
pcall(function() if getCatalog then catalog=getCatalog:InvokeServer() end end)
local function bindLayout()
 layout()
 local cam=workspace.CurrentCamera
 if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(layout) end
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindLayout)
bindLayout()
panel.Visible=true
showTab("Personagem")
if getSnapshot() then gems.Text=tostring(profile.gems or 0); applyLobbySettings(); showTab("Personagem") else
 task.spawn(function() for _=1,10 do task.wait(1); if getSnapshot() then showTab(active); return end end end)
end
