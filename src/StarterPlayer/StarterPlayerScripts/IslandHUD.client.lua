-- HUD da Ilha do Horizonte: mensagens, missões e moedas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local event = ReplicatedStorage:WaitForChild("IslandMessageEvent", 30)
if not event then return end

local old = playerGui:FindFirstChild("IslandHUD")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "IslandHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 12
gui.Parent = playerGui

local function makeLabel(parent,name,size,pos,text,color,fontSize,font)
	local label=Instance.new("TextLabel")
	label.Name=name
	label.Size=size
	label.Position=pos
	label.BackgroundTransparency=1
	label.Text=text or ""
	label.TextColor3=color or Color3.fromRGB(244,235,214)
	label.TextSize=fontSize or 16
	label.Font=font or Enum.Font.Gotham
	label.TextWrapped=true
	label.TextXAlignment=Enum.TextXAlignment.Left
	label.TextYAlignment=Enum.TextYAlignment.Center
	label.Parent=parent
	return label
end

local panel=Instance.new("Frame")
panel.Name="QuestPanel"
panel.AnchorPoint=Vector2.new(0,1)
panel.Position=UDim2.new(0,18,1,-18)
panel.Size=UDim2.fromOffset(310,112)
panel.BackgroundColor3=Color3.fromRGB(25,34,35)
panel.BackgroundTransparency=0.14
panel.BorderSizePixel=0
panel.Parent=gui
local corner=Instance.new("UICorner")
corner.CornerRadius=UDim.new(0,12)
corner.Parent=panel
local stroke=Instance.new("UIStroke")
stroke.Color=Color3.fromRGB(192,161,103)
stroke.Transparency=0.35
stroke.Thickness=1.2
stroke.Parent=panel
local accent=Instance.new("Frame")
accent.Size=UDim2.new(0,4,1,-18)
accent.Position=UDim2.fromOffset(10,9)
accent.BackgroundColor3=Color3.fromRGB(221,178,104)
accent.BorderSizePixel=0
accent.Parent=panel
local title=makeLabel(panel,"QuestTitle",UDim2.new(1,-34,0,25),UDim2.fromOffset(24,9),"ILHA DO HORIZONTE",Color3.fromRGB(242,204,132),14,Enum.Font.GothamBold)
local objective=makeLabel(panel,"Objective",UDim2.new(1,-34,0,43),UDim2.fromOffset(24,36),"Explore a ilha e converse com seus habitantes.",Color3.fromRGB(238,235,219),13,Enum.Font.Gotham)
objective.TextYAlignment=Enum.TextYAlignment.Top
local progress=makeLabel(panel,"Progress",UDim2.new(1,-34,0,20),UDim2.fromOffset(24,83),"",Color3.fromRGB(144,206,209),12,Enum.Font.GothamBold)

local gold=Instance.new("Frame")
gold.Name="GoldCounter"
gold.AnchorPoint=Vector2.new(1,0)
gold.Position=UDim2.new(1,-18,0,18)
gold.Size=UDim2.fromOffset(150,42)
gold.BackgroundColor3=Color3.fromRGB(25,34,35)
gold.BackgroundTransparency=0.12
gold.BorderSizePixel=0
gold.Parent=gui
local goldCorner=Instance.new("UICorner")
goldCorner.CornerRadius=UDim.new(0,10)
goldCorner.Parent=gold
local goldStroke=Instance.new("UIStroke")
goldStroke.Color=Color3.fromRGB(192,161,103)
goldStroke.Transparency=0.4
goldStroke.Parent=gold
local goldText=makeLabel(gold,"Gold",UDim2.fromScale(1,1),UDim2.fromOffset(12,0),"◈  0",Color3.fromRGB(255,219,133),16,Enum.Font.GothamBold)
goldText.TextXAlignment=Enum.TextXAlignment.Center

local toast=Instance.new("Frame")
toast.Name="Toast"
toast.AnchorPoint=Vector2.new(0.5,0)
toast.Position=UDim2.new(0.5,0,0,-150)
toast.Size=UDim2.new(0.72,0,0,112)
toast.BackgroundColor3=Color3.fromRGB(24,33,35)
toast.BackgroundTransparency=0.08
toast.BorderSizePixel=0
toast.Parent=gui
local toastCorner=Instance.new("UICorner")
toastCorner.CornerRadius=UDim.new(0,13)
toastCorner.Parent=toast
local toastStroke=Instance.new("UIStroke")
toastStroke.Color=Color3.fromRGB(210,177,116)
toastStroke.Transparency=0.25
toastStroke.Thickness=1.4
toastStroke.Parent=toast
local toastTitle=makeLabel(toast,"ToastTitle",UDim2.new(1,-28,0,24),UDim2.fromOffset(14,8),"",Color3.fromRGB(245,205,133),14,Enum.Font.GothamBold)
toastTitle.TextXAlignment=Enum.TextXAlignment.Center
local toastBody=makeLabel(toast,"ToastBody",UDim2.new(1,-28,0,43),UDim2.fromOffset(14,34),"",Color3.fromRGB(241,239,225),14,Enum.Font.Gotham)
toastBody.TextXAlignment=Enum.TextXAlignment.Center
local toastReward=makeLabel(toast,"ToastReward",UDim2.new(1,-28,0,20),UDim2.fromOffset(14,82),"",Color3.fromRGB(144,211,191),12,Enum.Font.GothamBold)
toastReward.TextXAlignment=Enum.TextXAlignment.Center

local toastToken=0
local function showToast(body,heading,detail)
	toastToken+=1
	local token=toastToken
	toastTitle.Text=heading or "ILHA DO HORIZONTE"
	toastBody.Text=body or ""
	toastReward.Text=detail or ""
	TweenService:Create(toast,TweenInfo.new(0.32,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position=UDim2.new(0.5,0,0,18)}):Play()
	task.delay(4.8,function()
		if token~=toastToken then return end
		TweenService:Create(toast,TweenInfo.new(0.28,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{Position=UDim2.new(0.5,0,0,-150)}):Play()
	end)
end

local function updateGold()
	goldText.Text="◈  "..tostring(player:GetAttribute("Gold") or 0)
end
player:GetAttributeChangedSignal("Gold"):Connect(updateGold)
updateGold()


-- Diário de campo: progresso de exploração, coleta e contratos.
local field=Instance.new("Frame")
field.Name="FieldJournal"
field.AnchorPoint=Vector2.new(1,1)
field.Position=UDim2.new(1,-18,1,-18)
field.Size=UDim2.fromOffset(224,116)
field.BackgroundColor3=Color3.fromRGB(25,34,35)
field.BackgroundTransparency=0.14
field.BorderSizePixel=0
field.Parent=gui
local fieldCorner=Instance.new("UICorner")
fieldCorner.CornerRadius=UDim.new(0,10)
fieldCorner.Parent=field
local fieldStroke=Instance.new("UIStroke")
fieldStroke.Color=Color3.fromRGB(192,161,103)
fieldStroke.Transparency=0.45
fieldStroke.Parent=field
makeLabel(field,"FieldTitle",UDim2.new(1,-20,0,23),UDim2.fromOffset(12,7),"DIÁRIO DE CAMPO",Color3.fromRGB(242,204,132),12,Enum.Font.GothamBold)
local fieldStats=makeLabel(field,"FieldStats",UDim2.new(1,-20,1,-35),UDim2.fromOffset(12,32),"Descobertas: 0 / 8\nErvas: 0 | Materiais: 0\nContratos: nenhum ativo",Color3.fromRGB(238,235,219),12,Enum.Font.Gotham)
fieldStats.TextYAlignment=Enum.TextYAlignment.Top
local function updateField()
 local discoveries=player:GetAttribute("IslandDiscoveries") or 0
 local herbs=player:GetAttribute("IslandHerbs") or 0
 local salvage=player:GetAttribute("IslandSalvage") or 0
 local cs=player:GetAttribute("IslandContract_corsairs_State") or "NONE"
 local gs=player:GetAttribute("IslandContract_guardians_State") or "NONE"
 local cp=player:GetAttribute("IslandContract_corsairs_Progress") or 0
 local gp=player:GetAttribute("IslandContract_guardians_Progress") or 0
 local active={}
 if cs=="ACTIVE" then table.insert(active,"Costa "..cp.."/3") elseif cs=="DONE" then table.insert(active,"Costa ✓") end
 if gs=="ACTIVE" then table.insert(active,"Eclipse "..gp.."/2") elseif gs=="DONE" then table.insert(active,"Eclipse ✓") end
 fieldStats.Text="Descobertas: "..discoveries.." / 8\nErvas: "..herbs.." | Materiais: "..salvage.."\nContratos: "..(#active>0 and table.concat(active,"  ") or "nenhum ativo")
end
for _,attribute in ipairs({"IslandDiscoveries","IslandHerbs","IslandSalvage","IslandContract_corsairs_State","IslandContract_corsairs_Progress","IslandContract_guardians_State","IslandContract_guardians_Progress"}) do
 player:GetAttributeChangedSignal(attribute):Connect(updateField)
end
updateField()

-- Reorganiza o diario em telas estreitas para nao colidir com o painel de missao.
local viewportConnection
local function updateResponsiveLayout()
	local camera = workspace.CurrentCamera
	local viewportWidth = camera and camera.ViewportSize.X or 1024
	if viewportWidth < 640 then
		local panelWidth = math.max(220, viewportWidth - 36)
		panel.Size = UDim2.fromOffset(panelWidth, 112)
		panel.Position = UDim2.new(0, 18, 1, -18)
		field.AnchorPoint = Vector2.new(0, 1)
		field.Position = UDim2.new(0, 18, 1, -134)
		field.Size = UDim2.fromOffset(panelWidth, 82)
		fieldStats.Position = UDim2.fromOffset(12, 30)
		fieldStats.Size = UDim2.new(1, -24, 1, -34)
	else
		panel.Size = UDim2.fromOffset(310, 112)
		panel.Position = UDim2.new(0, 18, 1, -18)
		field.AnchorPoint = Vector2.new(1, 1)
		field.Position = UDim2.new(1, -18, 1, -18)
		field.Size = UDim2.fromOffset(224, 116)
		fieldStats.Position = UDim2.fromOffset(12, 32)
		fieldStats.Size = UDim2.new(1, -20, 1, -35)
	end
end
local function bindViewport()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveLayout)
	end
	updateResponsiveLayout()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewport)
bindViewport()

event.OnClientEvent:Connect(function(body,heading,detail)
	if heading and string.find(heading,"MISSÃO",1,true) then
		title.Text=heading
		objective.Text=body or ""
		progress.Text=detail or ""
	elseif heading=="PEDAÇOS DO MAPA" or heading=="LUZ PARA OS NAVEGANTES" or heading=="MARÉ DE PROBLEMAS" then
		title.Text=heading
		objective.Text=body or ""
		progress.Text=detail or ""
	elseif heading=="MISSÃO CONCLUÍDA" then
		title.Text="ILHA DO HORIZONTE"
		objective.Text=body or "Missão concluída."
		progress.Text=detail or ""
	else
		title.Text=heading or "ILHA DO HORIZONTE"
		objective.Text=body or ""
		progress.Text=detail or ""
	end
	showToast(body,heading,detail)
	updateGold()
end)
