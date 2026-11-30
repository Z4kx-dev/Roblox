-- Ilha do Horizonte: mapa-hub original para o crossover.
-- Construido proceduralmente no servidor para dispensar Roblox Studio.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ISLAND_NAME = "IlhaDoHorizonte"
local QUEST_TAG = "TrainingOpponent"
local rng = Random.new(241130)

local previous = Workspace:FindFirstChild(ISLAND_NAME)
if previous then previous:Destroy() end
local oldPlatform = Workspace:FindFirstChild("Platform")
if oldPlatform then oldPlatform:Destroy() end
local oldSpawn = Workspace:FindFirstChild("PlayerSpawn")
if oldSpawn then oldSpawn:Destroy() end

local island = Instance.new("Folder")
island.Name = ISLAND_NAME
island.Parent = Workspace

local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent or island
	return f
end

local terrain = Workspace.Terrain
terrain:Clear()
terrain:FillBlock(CFrame.new(0, -39, 0), Vector3.new(2300, 90, 2300), Enum.Material.Water)

local function part(parent, name, size, cf, color, material, opts)
	opts = opts or {}
	local p = Instance.new(opts.className or "Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = opts.anchored ~= false
	p.CanCollide = opts.canCollide ~= false
	p.CanTouch = opts.canTouch ~= false
	p.CanQuery = opts.canQuery ~= false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color or Color3.fromRGB(255, 255, 255)
	p.Transparency = opts.transparency or 0
	p.CastShadow = opts.castShadow ~= false
	if opts.shape then p.Shape = opts.shape end
	if opts.reflectance then p.Reflectance = opts.reflectance end
	if opts.massless then p.Massless = true end
	p.Parent = parent or island
	return p
end

local function block(parent, name, pos, size, color, material, rotation, opts)
	return part(parent, name, size, CFrame.new(pos) * (rotation or CFrame.new()), color, material, opts)
end

local function ball(parent, name, pos, size, color, material, opts)
	local settings = {}
	for k, v in pairs(opts or {}) do settings[k] = v end
	settings.shape = Enum.PartType.Ball
	return part(parent, name, size, CFrame.new(pos), color, material, settings)
end

local function cylinder(parent, name, pos, diameter, height, color, material)
	return part(parent, name, Vector3.new(height, diameter, diameter), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, material, {shape = Enum.PartType.Cylinder})
end

local function beamBetween(parent, name, a, b, width, color, material)
	local delta = b - a
	return part(parent, name, Vector3.new(width, width, delta.Magnitude), CFrame.lookAt((a + b) / 2, b), color, material)
end

local function addLight(parent, color, brightness, range, shadows)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = shadows ~= false
	light.Parent = parent
	return light
end

local function grantIslandXP(player, amount)
	local total = math.max(0, math.floor(player:GetAttribute("TotalExperience") or 0)) + math.floor(amount)
	local level, remaining = 1, total
	while level < 1000 do
		local required = 5 * level * level + 10 * level + 20
		if remaining < required then break end
		remaining -= required
		level += 1
	end
	local required = level < 1000 and (5 * level * level + 10 * level + 20) or 0
	player:SetAttribute("TotalExperience", total)
	player:SetAttribute("Level", level)
	player:SetAttribute("Experience", remaining)
	player:SetAttribute("ExperienceToNextLevel", required)
	player:SetAttribute("CombatDamageMultiplier", 1 + math.min((level - 1) * 0.02, 0.30))
end

local function addPrompt(parent, action, object, distance, hold)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = distance or 12
	prompt.HoldDuration = hold or 0
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = parent
	return prompt
end

-- Atmosfera e oceano.
Lighting.ClockTime = 16.35
Lighting.Brightness = 2.2
Lighting.EnvironmentDiffuseScale = 0.38
Lighting.EnvironmentSpecularScale = 0.55
Lighting.GlobalShadows = true
Lighting.Ambient = Color3.fromRGB(112, 128, 139)
Lighting.OutdoorAmbient = Color3.fromRGB(145, 164, 174)
Lighting.FogColor = Color3.fromRGB(174, 207, 216)
Lighting.FogStart = 900
Lighting.FogEnd = 2300
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmosphere.Density = 0.24
atmosphere.Offset = 0.12
atmosphere.Color = Color3.fromRGB(199, 224, 231)
atmosphere.Decay = Color3.fromRGB(84, 121, 144)
atmosphere.Glare = 0.18
atmosphere.Haze = 1.4
atmosphere.Parent = Lighting
local bloom = Lighting:FindFirstChild("IslandBloom") or Instance.new("BloomEffect")
bloom.Name = "IslandBloom"
bloom.Intensity = 0.22
bloom.Size = 22
bloom.Threshold = 1.35
bloom.Parent = Lighting
local colorCorrection = Lighting:FindFirstChild("IslandColor") or Instance.new("ColorCorrectionEffect")
colorCorrection.Name = "IslandColor"
colorCorrection.Saturation = 0.08
colorCorrection.Contrast = 0.06
colorCorrection.TintColor = Color3.fromRGB(255, 245, 226)
colorCorrection.Parent = Lighting

-- GEOGRAFIA ETAPA 1: Ilha irregular de aproximadamente 1.500 studs.
-- O relevo é gerado em células de terreno contínuas, com alturas calculadas por bioma.
terrain:Clear()
terrain:FillBlock(CFrame.new(0,-42,0),Vector3.new(2600,100,2600),Enum.Material.Water)

local function gaussian(x,z,cx,cz,sx,sz,amplitude)
	local dx=(x-cx)/sx
	local dz=(z-cz)/sz
	return amplitude*math.exp(-0.5*(dx*dx+dz*dz))
end

local function coastRadius(angle)
	return 690
		+ 34*math.sin(angle*2+0.55)
		+ 23*math.sin(angle*3-1.1)
		+ 17*math.cos(angle*5+0.4)
end

local function groundHeight(x,z)
	local angle=math.atan2(z,x)
	local radius=math.sqrt(x*x+z*z)
	local edge=coastRadius(angle)
	local coastBlend=math.clamp((edge-radius)/115,0,1)
	local base=13+coastBlend*8
	local hills=
		gaussian(x,z,0,75,185,170,12)
		+gaussian(x,z,-80,-455,220,190,62)
		+gaussian(x,z,315,-300,210,190,34)
		+gaussian(x,z,495,-20,145,260,88)
		+gaussian(x,z,-350,250,180,150,8)
	local ridge=math.max(0,1-math.abs(x-500)/145)*math.max(0,1-math.abs(z+20)/310)*28
	local undulation=2.4*math.sin(x/83)*math.cos(z/107)+1.4*math.sin((x+z)/49)
	return math.max(7,base+hills+ridge+undulation)
end

local CELL=40
for x=-800,800,CELL do
	for z=-720,920,CELL do
		local radius=math.sqrt(x*x+z*z)
		local edge=coastRadius(math.atan2(z,x))
		local isMain=radius<=edge
		local islandDx=x-220
		local islandDz=z-815
		local isOffshore=(islandDx*islandDx+islandDz*islandDz)<=112*112
		if isMain or isOffshore then
			local h
			if isOffshore then
				h=12+gaussian(x,z,220,815,75,75,13)+2*math.sin(x/21)*math.cos(z/19)
			else
				h=groundHeight(x,z)
			end
			local material=Enum.Material.Grass
			if isOffshore then material=Enum.Material.Rock
			elseif h>82 then material=Enum.Material.Rock
			elseif h<25 or radius>edge-78 then material=Enum.Material.Sand
			elseif h<36 then material=Enum.Material.Ground end
			local height=h+58
			terrain:FillBlock(CFrame.new(x,h/2-29,z),Vector3.new(CELL+2,height,CELL+2),material)
			if not isOffshore and radius>edge-46 then
				terrain:FillBlock(CFrame.new(x,h/2-27,z),Vector3.new(CELL+3,h+54,CELL+3),Enum.Material.Sand)
			end
		end
	end
end

-- Lago elevado no nordeste e rio sinuoso até a costa sul.
local lakeCenter=Vector3.new(315,groundHeight(315,-300)-4,-300)
terrain:FillBall(lakeCenter-Vector3.new(0,15,0),76,Enum.Material.Air)
terrain:FillBall(lakeCenter-Vector3.new(0,23,0),69,Enum.Material.Water)
local riverPoints={
	Vector3.new(285,groundHeight(285,-245)-5,-245),
	Vector3.new(255,groundHeight(255,-160)-5,-160),
	Vector3.new(210,groundHeight(210,-75)-5,-75),
	Vector3.new(160,groundHeight(160,20)-5,20),
	Vector3.new(120,groundHeight(120,115)-5,115),
	Vector3.new(88,groundHeight(88,210)-5,210),
	Vector3.new(52,groundHeight(52,305)-5,305),
	Vector3.new(20,groundHeight(20,405)-5,405),
	Vector3.new(0,groundHeight(0,520)-5,520)
}
for i=1,#riverPoints-1 do
	local a,b=riverPoints[i],riverPoints[i+1]
	local distance=(b-a).Magnitude
	local steps=math.max(2,math.ceil(distance/22))
	for n=0,steps do
		local p=a:Lerp(b,n/steps)
		terrain:FillBall(p,13,Enum.Material.Air)
		terrain:FillBall(p-Vector3.new(0,7,0),10,Enum.Material.Water)
	end
end

-- Queda principal e pequenos cursos d'água em degraus naturais.
local waterFeatures=folder("Hidrografia")
local function waterSheet(name,a,b,width,transparency)
	local delta=b-a
	local sheet=part(waterFeatures,name,Vector3.new(width,delta.Magnitude,width),CFrame.lookAt((a+b)/2,b)*CFrame.Angles(math.rad(90),0,0),Color3.fromRGB(91,177,194),Enum.Material.Glass,{transparency=transparency or 0.22,canCollide=false,castShadow=false})
	return sheet
end
waterSheet("Cortina da cachoeira",Vector3.new(315,groundHeight(315,-300)-6,-300),Vector3.new(315,groundHeight(315,-300)-47,-300),28,0.18)
for i=1,3 do
	local stream=part(waterFeatures,"Pequena queda d'agua",Vector3.new(7,15,2),CFrame.new(270-i*18,groundHeight(270-i*18,-220)-8,-220+i*12),Color3.fromRGB(105,181,192),Enum.Material.Glass,{transparency=0.3,canCollide=false})
end

-- Estradas e trilhas acompanham as alturas do relevo.
local roads=folder("Caminhos")
local function path(a,b,width,color)
	local delta=b-a
	return part(roads,"Caminho de pedra",Vector3.new(width,0.9,delta.Magnitude),CFrame.lookAt((a+b)/2,b),color or Color3.fromRGB(166,155,128),Enum.Material.Cobblestone)
end
local function groundPoint(x,z,offset)
	return Vector3.new(x,groundHeight(x,z)+(offset or 1),z)
end
local roadPoints={
	groundPoint(0,650),groundPoint(0,500),groundPoint(15,390),groundPoint(20,280),
	groundPoint(0,185),groundPoint(-45,90),groundPoint(-125,15),groundPoint(-220,-95),
	groundPoint(-300,-230),groundPoint(-160,-390),groundPoint(0,-485),
	groundPoint(170,-400),groundPoint(300,-300),groundPoint(430,-180),
	groundPoint(510,-30),groundPoint(430,130),groundPoint(250,190)
}
for i=1,#roadPoints-1 do path(roadPoints[i],roadPoints[i+1],i<5 and 15 or 9) end
path(groundPoint(-45,90),groundPoint(-360,280),9)
path(groundPoint(250,190),groundPoint(400,300),7)
path(groundPoint(300,-300),groundPoint(480,-420),7)
path(groundPoint(510,-30),groundPoint(585,80),6)
path(groundPoint(0,-485),groundPoint(-120,-610),6)

-- Vegetação regional: mata úmida no nordeste, bosques no norte e vegetação costeira.
local vegetation=folder("Vegetacao")
local palettes={
	{Color3.fromRGB(37,93,67),Color3.fromRGB(52,119,76),Color3.fromRGB(81,139,86)},
	{Color3.fromRGB(44,104,91),Color3.fromRGB(61,132,104),Color3.fromRGB(91,151,112)},
	{Color3.fromRGB(91,119,62),Color3.fromRGB(119,146,73),Color3.fromRGB(148,160,88)},
	{Color3.fromRGB(55,100,73),Color3.fromRGB(74,126,83),Color3.fromRGB(104,145,93)}
}
local function makeTree(x,z,scale,variant)
	local y=groundHeight(x,z)
	local trunkHeight=13*scale
	local trunk=cylinder(vegetation,"Tronco",Vector3.new(x,y+trunkHeight/2,z),2.1*scale,trunkHeight,Color3.fromRGB(100,69,46),Enum.Material.Wood)
	trunk.CFrame*=CFrame.Angles(0,0,rng:NextNumber(-0.07,0.07))
	local palette=palettes[variant or rng:NextInteger(1,#palettes)]
	local crownY=y+trunkHeight+2.5*scale
	for i=1,3 do
		local offset=Vector3.new(rng:NextNumber(-2.5,2.5),(i-2)*2.5*scale,rng:NextNumber(-2.5,2.5))
		ball(vegetation,"Copa",Vector3.new(x,crownY,z)+offset,Vector3.new(9,8,9)*scale,palette[i],Enum.Material.Grass)
	end
end

local treePositions={
	{-520,-350,1.25},{-450,-420,1.1},{-350,-490,1.25},{-230,-540,1.1},{-100,-560,1.2},
	{90,-540,1.2},{180,-500,1.15},{250,-430,1.2},{350,-390,1.3},{410,-320,1.1},
	{430,-220,1.2},{380,-130,1.35},{-520,-100,1.25},{-450,30,1.1},{-430,180,1.2},
	{-500,340,1.15},{-360,420,1.2},{-220,480,1.15},{120,480,1.1},{250,420,1.25},
	{360,330,1.2},{440,250,1.15},{570,160,1.3},{580,-120,1.1},{-300,-300,1.2},
	{-250,-230,1.1},{300,-250,1.25},{350,-190,1.15},{-170,310,1.1},{180,280,1.15}
}
for _,data in ipairs(treePositions) do makeTree(data[1],data[2],data[3]) end
for i=1,105 do
	local angle=rng:NextNumber(0,math.pi*2)
	local radius=rng:NextNumber(250,610)
	local x,z=math.cos(angle)*radius,math.sin(angle)*radius
	local inSettlement=(math.abs(x)<155 and z> -20 and z<260) or (math.abs(x)<95 and z>360)
	local inLake=math.abs(x-315)<105 and math.abs(z+300)<105
	if not inSettlement and not inLake and math.sqrt(x*x+z*z)<coastRadius(angle)-28 then
		makeTree(x,z,rng:NextNumber(0.72,1.18))
	end
end

for i=1,190 do
	local angle=rng:NextNumber(0,math.pi*2)
	local radius=rng:NextNumber(120,650)
	local x,z=math.cos(angle)*radius,math.sin(angle)*radius
	if math.sqrt(x*x+z*z)<coastRadius(angle)-18 then
		local y=groundHeight(x,z)
		local s=rng:NextNumber(2,5)
		ball(vegetation,"Arbusto",Vector3.new(x,y+s*0.25,z),Vector3.new(s*1.5,s,s),Color3.fromRGB(rng:NextInteger(43,82),rng:NextInteger(95,137),rng:NextInteger(54,88)),Enum.Material.Grass)
		if i%4==0 then
			ball(vegetation,"Flor silvestre",Vector3.new(x+1,y+1.2,z+1),Vector3.new(1.1,1.1,1.1),Color3.fromRGB(231,190,119),Enum.Material.SmoothPlastic)
		end
	end
end

-- Afloramentos, praias rochosas e enseadas.
local coastFolder=folder("Costa")
for i=1,72 do
	local angle=math.pi*2*i/72
	local radius=coastRadius(angle)
	local x,z=math.cos(angle)*radius,math.sin(angle)*radius
	local size=rng:NextNumber(14,32)
	local rock=ball(coastFolder,"Rocha costeira",Vector3.new(x,groundHeight(x,z)-2,z),Vector3.new(size,size*rng:NextNumber(0.55,1.2),size*0.8),Color3.fromRGB(91,98,94),Enum.Material.Rock)
	rock.CFrame*=CFrame.Angles(rng:NextNumber(-0.25,0.25),rng:NextNumber(0,math.pi),rng:NextNumber(-0.2,0.2))
end

-- Ilha secundária com praia rochosa e ruína no topo.
local secondary=folder("IlhaSecundaria")
local ruinBase=Vector3.new(220,groundHeight(220,815)+4,815)
cylinder(secondary,"Plataforma de pedra antiga",ruinBase,48,5,Color3.fromRGB(105,105,94),Enum.Material.Rock)
block(secondary,"Ruina antiga",ruinBase+Vector3.new(0,9,0),Vector3.new(20,18,16),Color3.fromRGB(123,119,103),Enum.Material.Slate)
for side=-1,1,2 do
	block(secondary,"Pilar da ruina",ruinBase+Vector3.new(side*13,8,0),Vector3.new(3,16,3),Color3.fromRGB(139,132,111),Enum.Material.Slate)
end

-- Iluminação, sinalização e referências ambientais.
local props=folder("Detalhes")
local function streetLamp(pos,warm)
	local pole=cylinder(props,"Poste",pos+Vector3.new(0,6,0),1,12,Color3.fromRGB(56,63,63),Enum.Material.Metal)
	local cap=block(props,"Lanterna",pos+Vector3.new(0,12.5,0),Vector3.new(2.5,2.5,2.5),Color3.fromRGB(71,78,78),Enum.Material.Metal)
	local glass=ball(props,"Luz",pos+Vector3.new(0,12,0),Vector3.new(1.4,1.4,1.4),warm or Color3.fromRGB(255,214,139),Enum.Material.Neon)
	addLight(glass,warm or Color3.fromRGB(255,214,139),1.8,22)
end
for _,pos in ipairs({
	groundPoint(-35,75,4),groundPoint(35,75,4),groundPoint(-35,145,4),groundPoint(35,145,4),
	groundPoint(-115,10,4),groundPoint(115,10,4),groundPoint(-10,265,4),groundPoint(10,265,4),
	groundPoint(250,-60,4),groundPoint(-210,-120,4),groundPoint(0,-300,4)
}) do streetLamp(pos) end

-- Casas completas com paredes, telhado, janelas e mobiliário interno.
local buildings = folder("Construcoes")
local function buildHouse(name, center, width, depth, wallHeight, wallColor, roofColor, style)
	style = style or {}
	local model = folder(name, buildings)
	local x, y, z = center.X, center.Y, center.Z
	local floorY = y
	local wood = style.wood or Color3.fromRGB(111, 78, 53)
	local trim = style.trim or Color3.fromRGB(232, 211, 168)
	block(model, "Fundacao", Vector3.new(x, floorY - 1, z), Vector3.new(width + 4, 2, depth + 4), Color3.fromRGB(94, 89, 75), Enum.Material.Slate)
	block(model, "Piso interno", Vector3.new(x, floorY + 0.1, z), Vector3.new(width, 0.5, depth), Color3.fromRGB(151, 116, 79), Enum.Material.WoodPlanks)
	local t = 2
	-- Parede frontal com vão central para a porta.
	block(model, "Parede frontal esquerda", Vector3.new(x - width * 0.31, floorY + wallHeight/2, z + depth/2), Vector3.new(width*0.38, wallHeight, t), wallColor, Enum.Material.WoodPlanks)
	block(model, "Parede frontal direita", Vector3.new(x + width * 0.31, floorY + wallHeight/2, z + depth/2), Vector3.new(width*0.38, wallHeight, t), wallColor, Enum.Material.WoodPlanks)
	block(model, "Parede frontal superior", Vector3.new(x, floorY + wallHeight - 1.5, z + depth/2), Vector3.new(width*0.25, 3, t), wallColor, Enum.Material.WoodPlanks)
	block(model, "Parede traseira", Vector3.new(x, floorY + wallHeight/2, z - depth/2), Vector3.new(width, wallHeight, t), wallColor, Enum.Material.WoodPlanks)
	block(model, "Parede lateral esquerda", Vector3.new(x - width/2, floorY + wallHeight/2, z), Vector3.new(t, wallHeight, depth), wallColor, Enum.Material.WoodPlanks)
	block(model, "Parede lateral direita", Vector3.new(x + width/2, floorY + wallHeight/2, z), Vector3.new(t, wallHeight, depth), wallColor, Enum.Material.WoodPlanks)
	-- Moldura da entrada.
	block(model, "Batente esquerdo", Vector3.new(x - width*0.13, floorY + wallHeight/2, z + depth/2 + 1.2), Vector3.new(1.2, wallHeight, 1), trim, Enum.Material.Wood)
	block(model, "Batente direito", Vector3.new(x + width*0.13, floorY + wallHeight/2, z + depth/2 + 1.2), Vector3.new(1.2, wallHeight, 1), trim, Enum.Material.Wood)
	-- Telhado em duas águas, com beiral.
	local roofAngle = math.rad(28)
	local roofLength = math.sqrt((width/2 + 3)^2 + (width*0.26)^2)
	local roofPartSize = Vector3.new(roofLength, 2.5, depth + 8)
	local roofY = floorY + wallHeight + width*0.13
	part(model, "Telhado esquerdo", roofPartSize, CFrame.new(x - width*0.24, roofY, z) * CFrame.Angles(0, 0, -roofAngle), roofColor, Enum.Material.WoodPlanks)
	part(model, "Telhado direito", roofPartSize, CFrame.new(x + width*0.24, roofY, z) * CFrame.Angles(0, 0, roofAngle), roofColor, Enum.Material.WoodPlanks)
	block(model, "Cumeeira", Vector3.new(x, floorY + wallHeight + width*0.28, z), Vector3.new(2, 2, depth + 10), trim, Enum.Material.Wood)
	-- Janelas de vidro e molduras.
	for _, side in ipairs({-1, 1}) do
		local wx = x + side * (width/2 + 0.08)
		local window = block(model, "Janela", Vector3.new(wx, floorY + wallHeight*0.58, z - depth*0.12), Vector3.new(0.35, 5, 7), Color3.fromRGB(132, 190, 205), Enum.Material.Glass, nil, {transparency = 0.28})
		block(model, "Divisoria da janela", Vector3.new(wx + side*0.22, floorY + wallHeight*0.58, z - depth*0.12), Vector3.new(0.5, 5.2, 0.5), trim, Enum.Material.Wood)
		window.Reflectance = 0.08
	end
	-- Móveis simples, mas com interiores de verdade.
	block(model, "Tapete", Vector3.new(x, floorY + 0.42, z - 2), Vector3.new(width*0.42, 0.15, depth*0.32), style.rug or Color3.fromRGB(133, 75, 58), Enum.Material.Fabric)
	block(model, "Mesa", Vector3.new(x - width*0.2, floorY + 3, z - depth*0.18), Vector3.new(7, 1, 5), wood, Enum.Material.Wood)
	for dx = -2.5, 2.5, 5 do
		for dz = -1.5, 1.5, 3 do
			block(model, "Perna da mesa", Vector3.new(x - width*0.2 + dx, floorY + 1.5, z - depth*0.18 + dz), Vector3.new(0.6, 3, 0.6), wood, Enum.Material.Wood)
		end
	end
	block(model, "Balcao", Vector3.new(x + width*0.22, floorY + 2, z - depth*0.28), Vector3.new(3, 4, 10), wood, Enum.Material.WoodPlanks)
	block(model, "Prateleira", Vector3.new(x - width*0.22, floorY + wallHeight*0.65, z - depth*0.43), Vector3.new(width*0.35, 1, 2), trim, Enum.Material.Wood)
	block(model, "Cama ou banco", Vector3.new(x + width*0.22, floorY + 1.2, z + depth*0.05), Vector3.new(8, 1.5, 4), style.fabric or Color3.fromRGB(92, 119, 135), Enum.Material.Fabric)
	local door = block(model, "Porta", Vector3.new(x, floorY + wallHeight*0.34, z + depth/2 + 0.2), Vector3.new(width*0.22, wallHeight*0.68, 0.7), wood, Enum.Material.Wood)
	door.CanCollide = false
	local sign = block(model, "Placa", Vector3.new(x, floorY + wallHeight + 3, z + depth/2 + 2), Vector3.new(math.min(width*0.65, 18), 2, 0.5), trim, Enum.Material.Wood)
	return model
end

-- Vila do cais.
buildHouse("Taverna da Baleia Azul", Vector3.new(78, 25, 118), 34, 28, 17, Color3.fromRGB(143, 103, 70), Color3.fromRGB(70, 65, 58), {rug=Color3.fromRGB(116,63,48),fabric=Color3.fromRGB(95,104,82)})
buildHouse("Oficina do Ferreiro", Vector3.new(-82, 25, 105), 30, 25, 16, Color3.fromRGB(112, 93, 76), Color3.fromRGB(66, 60, 58), {rug=Color3.fromRGB(90,73,58),fabric=Color3.fromRGB(91,91,91)})
buildHouse("Casa da Cartografa", Vector3.new(-72, 25, -52), 27, 24, 15, Color3.fromRGB(190, 158, 111), Color3.fromRGB(95, 76, 63), {rug=Color3.fromRGB(57,105,112),fabric=Color3.fromRGB(90,120,137)})
buildHouse("Casa do Pescador", Vector3.new(83, 25, -75), 26, 23, 15, Color3.fromRGB(170, 151, 119), Color3.fromRGB(77, 91, 83), {rug=Color3.fromRGB(113,88,61),fabric=Color3.fromRGB(75,117,135)})
buildHouse("Armazem do Porto", Vector3.new(-120, 25, 225), 34, 26, 18, Color3.fromRGB(133, 104, 76), Color3.fromRGB(74, 67, 56))
buildHouse("Posto dos Vigias", Vector3.new(235, 25, 85), 25, 23, 16, Color3.fromRGB(117, 130, 119), Color3.fromRGB(63, 74, 69))
buildHouse("Cabana da Floresta", Vector3.new(-265, 25, -205), 24, 22, 14, Color3.fromRGB(111, 91, 68), Color3.fromRGB(54, 72, 56))

-- Praça central e fonte.
local plaza = folder("PracaCentral", buildings)
cylinder(plaza, "Piso da praca", Vector3.new(0, 26.3, 75), 76, 1, Color3.fromRGB(174, 166, 143), Enum.Material.Cobblestone)
cylinder(plaza, "Borda da fonte", Vector3.new(0, 28, 75), 20, 3, Color3.fromRGB(118, 132, 132), Enum.Material.Slate)
cylinder(plaza, "Agua da fonte", Vector3.new(0, 29.6, 75), 15, 0.5, Color3.fromRGB(87, 170, 190), Enum.Material.Glass)
cylinder(plaza, "Coluna da fonte", Vector3.new(0, 33, 75), 3, 7, Color3.fromRGB(180, 174, 151), Enum.Material.Marble)
ball(plaza, "Orbe da fonte", Vector3.new(0, 37.5, 75), Vector3.new(5,5,5), Color3.fromRGB(120, 205, 220), Enum.Material.Neon)
addLight(plaza:FindFirstChild("Orbe da fonte"), Color3.fromRGB(108, 205, 235), 1.4, 18)

-- Porto de madeira, cais, guindaste, barcos e redes.
local dock = folder("Porto", buildings)
local dockZ = 438
for i = 0, 13 do
	block(dock, "Tabua do cais", Vector3.new(0, 27, 390 + i*12), Vector3.new(34, 2, 11.5), Color3.fromRGB(126, 88, 57), Enum.Material.WoodPlanks)
end
for x = -15, 15, 10 do
	for z = 405, 555, 30 do
		cylinder(dock, "Pilar do cais", Vector3.new(x, 13.5, z), 2.5, 29, Color3.fromRGB(91, 65, 46), Enum.Material.Wood)
	end
end
for side = -1, 1, 2 do
	for z = 405, 555, 25 do
		block(dock, "Mourao", Vector3.new(side*16, 32, z), Vector3.new(2.5, 10, 2.5), Color3.fromRGB(99, 69, 47), Enum.Material.Wood)
		ball(dock, "Topo do mourao", Vector3.new(side*16, 37, z), Vector3.new(3,2,3), Color3.fromRGB(142, 103, 69), Enum.Material.Wood)
	end
end
beamBetween(dock, "Cabo do cais", Vector3.new(-16,36,415), Vector3.new(-16,36,545), 0.45, Color3.fromRGB(194, 177, 135), Enum.Material.Fabric)
beamBetween(dock, "Cabo do cais", Vector3.new(16,36,415), Vector3.new(16,36,545), 0.45, Color3.fromRGB(194, 177, 135), Enum.Material.Fabric)
-- Guindaste de carga.
block(dock, "Guindaste vertical", Vector3.new(-27, 47, 455), Vector3.new(3, 28, 3), Color3.fromRGB(95, 66, 45), Enum.Material.Wood)
beamBetween(dock, "Braco do guindaste", Vector3.new(-27,59,455), Vector3.new(-2,59,455), 2.5, Color3.fromRGB(95,66,45), Enum.Material.Wood)
beamBetween(dock, "Corda do guindaste", Vector3.new(-2,58,455), Vector3.new(-2,39,455), 0.35, Color3.fromRGB(198,178,136), Enum.Material.Fabric)
block(dock, "Caixa de carga", Vector3.new(-2,37,455), Vector3.new(7,5,7), Color3.fromRGB(135,92,54), Enum.Material.WoodPlanks)
-- Barco de pesca.
local boat = folder("Barco de pesca", dock)
block(boat, "Casco", Vector3.new(44, 8, 520), Vector3.new(18, 5, 42), Color3.fromRGB(105, 67, 48), Enum.Material.Wood)
block(boat, "Convés", Vector3.new(44, 11, 520), Vector3.new(16, 1, 36), Color3.fromRGB(153, 112, 72), Enum.Material.WoodPlanks)
block(boat, "Cabine", Vector3.new(44, 16, 513), Vector3.new(10, 9, 12), Color3.fromRGB(184, 160, 118), Enum.Material.WoodPlanks)
block(boat, "Mastro", Vector3.new(44, 29, 530), Vector3.new(1.4, 30, 1.4), Color3.fromRGB(96, 68, 45), Enum.Material.Wood)
block(boat, "Vela", Vector3.new(44, 31, 530), Vector3.new(13, 16, 0.5), Color3.fromRGB(226, 219, 187), Enum.Material.Fabric)
-- Bóias e redes.
for i = 1, 8 do
	local x = rng:NextNumber(-22, 22)
	local z = rng:NextNumber(430, 560)
	ball(dock, "Boia", Vector3.new(x, 29, z), Vector3.new(3,3,3), i%2==0 and Color3.fromRGB(208,89,65) or Color3.fromRGB(232,220,174), Enum.Material.SmoothPlastic)
end

-- Farol no promontório leste.
local lighthouse = folder("Farol", buildings)
local lx, lz = 335, -30
cylinder(lighthouse, "Base do farol", Vector3.new(lx, 40, lz), 32, 26, Color3.fromRGB(203, 196, 170), Enum.Material.Limestone)
cylinder(lighthouse, "Torre do farol", Vector3.new(lx, 75, lz), 20, 52, Color3.fromRGB(224, 215, 187), Enum.Material.Concrete)
for y = 56, 91, 17 do
	cylinder(lighthouse, "Faixa vermelha", Vector3.new(lx, y, lz), 20.4, 5, Color3.fromRGB(166, 77, 61), Enum.Material.SmoothPlastic)
end
cylinder(lighthouse, "Galeria", Vector3.new(lx, 103, lz), 27, 4, Color3.fromRGB(72, 76, 74), Enum.Material.Metal)
cylinder(lighthouse, "Lanterna", Vector3.new(lx, 112, lz), 18, 14, Color3.fromRGB(94, 150, 161), Enum.Material.Glass)
cylinder(lighthouse, "Teto do farol", Vector3.new(lx, 121, lz), 23, 4, Color3.fromRGB(65, 73, 68), Enum.Material.Metal)
local beacon = ball(lighthouse, "Luz do farol", Vector3.new(lx, 112, lz), Vector3.new(5,5,5), Color3.fromRGB(255, 239, 174), Enum.Material.Neon)
local beaconLight = Instance.new("PointLight")
beaconLight.Color = Color3.fromRGB(255, 229, 165)
beaconLight.Brightness = 4
beaconLight.Range = 75
beaconLight.Parent = beacon
for i = 1, 4 do
	local angle = (i-1)*math.pi/2
	local wx = lx + math.cos(angle)*10.1
	local wz = lz + math.sin(angle)*10.1
	block(lighthouse, "Janela do farol", Vector3.new(wx, 112, wz), Vector3.new(0.5,7,5), Color3.fromRGB(155,211,220), Enum.Material.Glass, CFrame.Angles(0,-angle,0), {transparency=0.2})
end
-- Escada externa em espiral estilizada.
for i = 0, 18 do
	local a = i * math.pi * 2 / 18
	local y = 29 + i * 3.8
	local x = lx + math.cos(a)*14
	local z = lz + math.sin(a)*14
	block(lighthouse, "Degrau do farol", Vector3.new(x,y,z), Vector3.new(7,1.2,4), Color3.fromRGB(131,123,105), Enum.Material.Concrete, CFrame.Angles(0,-a,0))
end

-- Ruínas antigas e portal de mundos.
local ruins = folder("RuinasDoEclipse", buildings)
local rx, rz = 0, -315
cylinder(ruins, "Plataforma ancestral", Vector3.new(rx, 27, rz), 100, 3, Color3.fromRGB(108, 112, 103), Enum.Material.Slate)
for i = 1, 10 do
	local a = i*math.pi*2/10
	local x, z = rx+math.cos(a)*39, rz+math.sin(a)*39
	cylinder(ruins, "Coluna antiga", Vector3.new(x, 43, z), 5, 31, Color3.fromRGB(137, 139, 125), Enum.Material.Limestone)
	cylinder(ruins, "Capitel", Vector3.new(x, 59, z), 8, 3, Color3.fromRGB(157, 154, 133), Enum.Material.Slate)
end
-- Arco central.
for side = -1, 1, 2 do
	block(ruins, "Pilar do arco", Vector3.new(rx+side*13, 43, rz-4), Vector3.new(4,32,5), Color3.fromRGB(128,137,126), Enum.Material.Slate)
end
block(ruins, "Lintel do arco", Vector3.new(rx, 60, rz-4), Vector3.new(30,5,5), Color3.fromRGB(128,137,126), Enum.Material.Slate)
local portal = part(ruins, "Portal adormecido", Vector3.new(18,25,1), CFrame.new(rx,45,rz-6), Color3.fromRGB(91,179,201), Enum.Material.Neon, {transparency=0.34,canCollide=false})
addLight(portal, Color3.fromRGB(87,190,224), 1.5, 28)
local portalPrompt = addPrompt(portal, "Examinar", "Portal dos Mundos", 14, 0.7)
portalPrompt.Triggered:Connect(function(player)
	local event = ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if event then event:FireClient(player, "O portal ainda está adormecido. Há marcas de quatro mundos diferentes ao redor do arco...", "SEGREDO DESCOBERTO", "As quatro marcas aguardam seus respectivos mundos.") end
end)
for i, c in ipairs({
	Color3.fromRGB(83,184,220),Color3.fromRGB(190,105,220),Color3.fromRGB(221,161,75),Color3.fromRGB(103,197,128)
}) do
	local a = (i-1)*math.pi/2
	local rune = ball(ruins, "Runa de mundo", Vector3.new(rx+math.cos(a)*25,31,rz+math.sin(a)*25), Vector3.new(3,1.5,3), c, Enum.Material.Neon)
	addLight(rune,c,0.6,9)
end

-- Gruta da maré: entrada, túnel e cristais luminosos.
local cave = folder("GrutaDaMare", buildings)
local cx, cz = -315, -265
ball(cave, "Rocha esquerda da gruta", Vector3.new(cx-34,42,cz), Vector3.new(35,55,85), Color3.fromRGB(78,87,80), Enum.Material.Rock)
ball(cave, "Rocha direita da gruta", Vector3.new(cx+34,42,cz), Vector3.new(35,55,85), Color3.fromRGB(78,87,80), Enum.Material.Rock)
ball(cave, "Teto rochoso da gruta", Vector3.new(cx,62,cz), Vector3.new(48,20,85), Color3.fromRGB(78,87,80), Enum.Material.Rock)
ball(cave, "Fundo rochoso da gruta", Vector3.new(cx,42,cz-31), Vector3.new(58,55,24), Color3.fromRGB(78,87,80), Enum.Material.Rock)
block(cave, "Abertura da gruta", Vector3.new(cx,30,cz+37), Vector3.new(34,25,4), Color3.fromRGB(19,28,29), Enum.Material.Slate, nil, {canCollide=false})
-- O corredor e a câmara ficam visíveis ao entrar no morro.
block(cave, "Chao da gruta", Vector3.new(cx,25,cz+58), Vector3.new(55,2,70), Color3.fromRGB(74,78,73), Enum.Material.Slate)
for side = -1, 1, 2 do
	block(cave, "Parede interna", Vector3.new(cx+side*27,36,cz+60), Vector3.new(4,24,70), Color3.fromRGB(63,73,72), Enum.Material.Rock)
end
block(cave, "Teto da gruta", Vector3.new(cx,49,cz+60), Vector3.new(55,4,70), Color3.fromRGB(64,74,72), Enum.Material.Rock)
for i = 1, 7 do
	local x = cx + rng:NextNumber(-19,19)
	local z = cz + rng:NextNumber(42,84)
	local crystal = part(cave, "Cristal azul", Vector3.new(rng:NextNumber(2,4),rng:NextNumber(8,15),rng:NextNumber(2,4)), CFrame.new(x,31,z)*CFrame.Angles(0,0,rng:NextNumber(-0.2,0.2)), Color3.fromRGB(91,209,226), Enum.Material.Neon, {className="Part"})
	crystal.Shape = Enum.PartType.Block
	addLight(crystal, Color3.fromRGB(76,194,231), 1.1, 18)
end
local secretChest = block(cave, "Baú esquecido", Vector3.new(cx,27,cz+91), Vector3.new(8,5,6), Color3.fromRGB(117,75,43), Enum.Material.WoodPlanks)
block(cave, "Tampa do baú", Vector3.new(cx,30,cz+91), Vector3.new(8.5,1.5,6.5), Color3.fromRGB(166,119,61), Enum.Material.Wood)
local chestPrompt = addPrompt(secretChest, "Abrir", "Baú da Maré Antiga", 10, 1)
local chestClaimed = {}
chestPrompt.Triggered:Connect(function(player)
	if chestClaimed[player.UserId] then
		local event = ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"O baú está vazio. Você já encontrou o tesouro.","BAÚ ANTIGO","") end
		return
	end
	chestClaimed[player.UserId] = true
	player:SetAttribute("Gold", (player:GetAttribute("Gold") or 0) + 125)
	local event = ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if event then event:FireClient(player,"Você encontrou 125 moedas antigas escondidas na gruta!","TESOURO SECRETO","+125 moedas") end
end)

-- Cachoeira e lagoa escondem a entrada da gruta.
local waterfall = part(cave, "Cachoeira", Vector3.new(31,39,2), CFrame.new(cx,44,cz+28), Color3.fromRGB(100,198,218), Enum.Material.Glass, {transparency=0.3,canCollide=false})
addLight(waterfall, Color3.fromRGB(88,193,220), 0.45, 22)
cylinder(cave, "Lagoa da cachoeira", Vector3.new(cx,26,cz+22), 55, 2, Color3.fromRGB(68,151,173), Enum.Material.Glass)

-- Trilha suspensa entre as árvores e mirante.
local lookout = folder("Mirante", buildings)
for i = 0, 8 do
	local z = -165 - i*16
	local y = 34 + math.sin(i/8*math.pi)*9
	block(lookout, "Passarela elevada", Vector3.new(-205,y,z), Vector3.new(16,1.2,15), Color3.fromRGB(126,92,61), Enum.Material.WoodPlanks)
	for side = -1, 1, 2 do
		block(lookout, "Guarda corpo", Vector3.new(-205+side*7,y+3,z), Vector3.new(0.8,5,15), Color3.fromRGB(103,76,53), Enum.Material.Wood)
	end
end
block(lookout, "Plataforma do mirante", Vector3.new(-205,42,-300), Vector3.new(32,2,28), Color3.fromRGB(131,99,66), Enum.Material.WoodPlanks)
local telescope = cylinder(lookout, "Telescopio", Vector3.new(-205,48,-300), 3, 13, Color3.fromRGB(65,77,83), Enum.Material.Metal)
telescope.CFrame *= CFrame.Angles(math.rad(65),0,math.rad(25))

-- Placas de orientação.
local function sign(pos, title, subtitle)
	local model = folder("Placa_"..title, props)
	block(model,"Poste",pos+Vector3.new(0,4,0),Vector3.new(1.2,8,1.2),Color3.fromRGB(94,67,46),Enum.Material.Wood)
	local board = block(model,"Placa",pos+Vector3.new(0,8,0),Vector3.new(18,6,1),Color3.fromRGB(112,77,49),Enum.Material.WoodPlanks)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(600,220)
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1,1)
	label.BackgroundTransparency = 1
	label.Text = title.."\n"..subtitle
	label.TextColor3 = Color3.fromRGB(255,232,190)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
end
sign(Vector3.new(0,26,255),"PORTO","Vila e cais")
sign(Vector3.new(0,26,-250),"RUINAS","Siga as pedras antigas")
sign(Vector3.new(210,26,45),"FAROL","Leste da ilha")
sign(Vector3.new(-220,26,-180),"FLORESTA","Trilha da cachoeira")

-- NPCs da ilha: personagens originais, com identidade visual e conversa contextual.
local npcFolder = folder("Habitantes")
local npcDefinitions = {
	{name="Capita Mara",role="Capitã do Porto",pos=Vector3.new(0,27,310),coat=Color3.fromRGB(54,83,104),skin=Color3.fromRGB(224,181,145),hair=Color3.fromRGB(72,47,37),quest="Maré de Problemas",dialog="Os corsários da névoa estão rondando a costa. A vila precisa de ajuda.",action="Conversar",kind="captain"},
	{name="Nilo",role="Cartógrafo",pos=Vector3.new(-72,27,-28),coat=Color3.fromRGB(76,119,121),skin=Color3.fromRGB(190,143,105),hair=Color3.fromRGB(49,54,50),quest="Pedaços do Mapa",dialog="Meu mapa se partiu durante a tempestade. Encontre os cinco fragmentos perdidos.",action="Conversar",kind="map"},
	{name="Dona Bruma",role="Guardiã do Farol",pos=Vector3.new(305,27,-7),coat=Color3.fromRGB(125,112,83),skin=Color3.fromRGB(211,177,145),hair=Color3.fromRGB(184,185,177),quest="Luz para os Navegantes",dialog="Três cristais da gruta podem reacender o farol. Traga-os até mim.",action="Conversar",kind="light"},
	{name="Tav",role="Ferreiro",pos=Vector3.new(-82,27,140),coat=Color3.fromRGB(93,87,78),skin=Color3.fromRGB(176,126,91),hair=Color3.fromRGB(54,48,42),dialog="O metal daqui guarda histórias. Um dia vou forjar algo digno de outro mundo.",action="Conversar",kind="smith"},
	{name="Luma",role="Pescadora",pos=Vector3.new(88,27,-35),coat=Color3.fromRGB(91,125,136),skin=Color3.fromRGB(224,183,145),hair=Color3.fromRGB(135,83,52),dialog="Dizem que há uma estrela caída no fundo da lagoa. Eu acredito.",action="Conversar",kind="fisher"},
	{name="Vigia Orin",role="Sentinela das Ruínas",pos=Vector3.new(0,28,-260),coat=Color3.fromRGB(84,99,87),skin=Color3.fromRGB(173,132,101),hair=Color3.fromRGB(63,57,47),dialog="As ruínas não são antigas. Elas são anteriores ao próprio mapa.",action="Conversar",kind="guard"}
}

local function createVillager(def)
	local model = folder(def.name, npcFolder)
	model:SetAttribute("NPCName",def.name)
	model:SetAttribute("Role",def.role)
	local x,y,z = def.pos.X,def.pos.Y,def.pos.Z
	local root = block(model,"HumanoidRootPart",Vector3.new(x,y+4,z),Vector3.new(2,2,1),Color3.new(1,1,1),Enum.Material.SmoothPlastic,nil,{transparency=1,canCollide=false,canTouch=false})
	model.PrimaryPart = root
	block(model,"Pernas",Vector3.new(x,y+1.5,z),Vector3.new(2.3,3,1.3),Color3.fromRGB(63,69,70),Enum.Material.Fabric)
	block(model,"Torso",Vector3.new(x,y+5,z),Vector3.new(3.2,4,1.7),def.coat,Enum.Material.Fabric)
	block(model,"Cabeca",Vector3.new(x,y+8,z),Vector3.new(2.5,2.5,2.3),def.skin,Enum.Material.SmoothPlastic)
	ball(model,"Cabelo",Vector3.new(x,y+9.15,z-0.12),Vector3.new(2.65,1.2,2.45),def.hair,Enum.Material.SmoothPlastic)
	for side=-1,1,2 do
		block(model,"Braco",Vector3.new(x+side*2.1,y+5,z),Vector3.new(1,3.8,1.1),def.coat,Enum.Material.Fabric,CFrame.Angles(0,0,math.rad(side*8)))
		ball(model,"Mao",Vector3.new(x+side*2.1,y+2.9,z),Vector3.new(0.9,0.9,0.9),def.skin,Enum.Material.SmoothPlastic)
	end
	-- Acessório que diferencia cada habitante.
	if def.kind=="captain" then
		block(model,"Chapeu",Vector3.new(x,y+10.1,z),Vector3.new(3.6,0.55,2.8),Color3.fromRGB(43,54,68),Enum.Material.Fabric)
		block(model,"Emblema",Vector3.new(x,y+10.42,z+0.2),Vector3.new(0.8,0.18,0.4),Color3.fromRGB(220,183,91),Enum.Material.Metal)
	elseif def.kind=="smith" then
		block(model,"Avental",Vector3.new(x,y+4.8,z+0.9),Vector3.new(2.2,3.2,0.25),Color3.fromRGB(68,65,59),Enum.Material.Fabric)
	elseif def.kind=="guard" then
		block(model,"Elmo",Vector3.new(x,y+9.5,z),Vector3.new(2.8,1.1,2.5),Color3.fromRGB(104,117,108),Enum.Material.Metal)
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Nome"
	billboard.Size = UDim2.fromOffset(190,48)
	billboard.StudsOffset = Vector3.new(0,11.5,0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 85
	billboard.Parent = root
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1,1)
	label.BackgroundTransparency = 1
	label.Text = def.name.."\n"..def.role
	label.TextColor3 = Color3.fromRGB(255,241,208)
	label.TextStrokeTransparency = 0.3
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = billboard
	local prompt = addPrompt(root,def.action,def.name,13,0.15)
	prompt.Triggered:Connect(function(player)
		local event = ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if not event then return end
		if def.kind=="captain" or def.kind=="map" or def.kind=="light" then
			local qid = def.kind
			local state = player:GetAttribute("IslandQuest_"..qid.."_State") or "NONE"
			local progress = player:GetAttribute("IslandQuest_"..qid.."_Progress") or 0
			local goal = qid=="captain" and 3 or (qid=="map" and 5 or 3)
			if state=="NONE" then
				player:SetAttribute("IslandQuest_"..qid.."_State","ACTIVE")
				player:SetAttribute("IslandQuest_"..qid.."_Progress",0)
				event:FireClient(player,def.dialog,"MISSÃO: "..def.quest,"0 / "..goal)
			elseif state=="ACTIVE" and progress>=goal then
				local rewards = {captain={gold=90,xp=55},map={gold=110,xp=65},light={gold=140,xp=85}}
				local reward = rewards[qid]
				player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+reward.gold)
				grantIslandXP(player,reward.xp)
				player:SetAttribute("IslandQuest_"..qid.."_State","DONE")
				event:FireClient(player,"Missão concluída. A ilha ficou um pouco mais segura graças a você.","MISSÃO CONCLUÍDA","+"..reward.gold.." moedas  |  +"..reward.xp.." XP")
			elseif state=="ACTIVE" then
				event:FireClient(player,def.dialog,"MISSÃO: "..def.quest,tostring(progress).." / "..goal)
			else
				event:FireClient(player,"Você já ajudou nesta tarefa. Há outros habitantes precisando de ajuda.",""..def.quest,"Concluída")
			end
		else
			event:FireClient(player,def.dialog,def.role,def.quest or "Habitante da Ilha do Horizonte")
		end
	end)
end
for _, def in ipairs(npcDefinitions) do createVillager(def) end

-- Fragmentos de mapa espalhados em locais de exploração.
local fragments = folder("FragmentosDoMapa")
local fragmentPositions = {
	Vector3.new(-220,28,-120),Vector3.new(210,28,245),Vector3.new(-350,28,75),
	Vector3.new(250,28,-260),Vector3.new(0,28,-365)
}
for i,pos in ipairs(fragmentPositions) do
	local fragment = ball(fragments,"Fragmento "..i,pos+Vector3.new(0,2,0),Vector3.new(2.4,0.6,3.4),Color3.fromRGB(232,205,135),Enum.Material.Neon)
	fragment.CFrame *= CFrame.Angles(math.rad(18),math.rad(i*27),math.rad(7))
	addLight(fragment,Color3.fromRGB(255,211,125),0.7,11)
	local prompt = addPrompt(fragment,"Recolher","Fragmento de mapa",10,0.25)
	prompt.Triggered:Connect(function(player)
		if (player:GetAttribute("IslandQuest_map_State") or "NONE")~="ACTIVE" then return end
		local count=player:GetAttribute("IslandQuest_map_Progress") or 0
		if fragment:GetAttribute("CollectedBy_"..player.UserId) then return end
		fragment:SetAttribute("CollectedBy_"..player.UserId,true)
		count += 1
		player:SetAttribute("IslandQuest_map_Progress",count)
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"Você encontrou um fragmento do mapa antigo.","PEDAÇOS DO MAPA",count.." / 5") end
	end)
end

-- Cristais da gruta necessários para reacender o farol.
local crystalQuestPositions = {Vector3.new(-330,31,-215),Vector3.new(-300,31,-205),Vector3.new(-315,31,-185)}
for i,pos in ipairs(crystalQuestPositions) do
	local crystal=ball(cave,"Cristal de energia "..i,pos,Vector3.new(3.2,5,3.2),Color3.fromRGB(112,223,236),Enum.Material.Neon)
	addLight(crystal,Color3.fromRGB(99,217,235),1,15)
	local prompt=addPrompt(crystal,"Absorver","Cristal da maré",9,0.4)
	prompt.Triggered:Connect(function(player)
		if (player:GetAttribute("IslandQuest_light_State") or "NONE")~="ACTIVE" then return end
		if crystal:GetAttribute("CollectedBy_"..player.UserId) then return end
		crystal:SetAttribute("CollectedBy_"..player.UserId,true)
		local count=(player:GetAttribute("IslandQuest_light_Progress") or 0)+1
		player:SetAttribute("IslandQuest_light_Progress",count)
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"O cristal pulsa em sua mão e se apaga na gruta.","LUZ PARA OS NAVEGANTES",count.." / 3") end
	end)
end

-- Easter egg: patinho dourado escondido na chaminé da taverna.
local duck = ball(buildings,"Patinho dourado",Vector3.new(78,47,118),Vector3.new(2.4,2,2.7),Color3.fromRGB(255,203,56),Enum.Material.Metal)
ball(buildings,"Bico do patinho",Vector3.new(78,46.7,116.6),Vector3.new(1,0.65,0.9),Color3.fromRGB(255,126,48),Enum.Material.SmoothPlastic)
local duckPrompt=addPrompt(duck,"Investigar","Objeto estranho na chaminé",8,0.5)
local duckClaims={}
duckPrompt.Triggered:Connect(function(player)
	local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if duckClaims[player.UserId] then
		if event then event:FireClient(player,"O patinho continua observando tudo em silêncio.","SEGREDO","Quack.") end
		return
	end
	duckClaims[player.UserId]=true
	player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+37)
	if event then event:FireClient(player,"Um patinho dourado estava escondido na chaminé. Você ganhou 37 moedas.","EASTER EGG: QUACK","+37 moedas") end
end)

-- Baús menores, acampamentos e pontos de interesse.
local camps=folder("Acampamentos")
for _,center in ipairs({Vector3.new(-270,26,-145),Vector3.new(270,26,-210),Vector3.new(180,26,260)}) do
	for i=1,3 do
		local angle=i*math.pi*2/3
		ball(camps,"Pedra da fogueira",center+Vector3.new(math.cos(angle)*5,1,math.sin(angle)*5),Vector3.new(2.2,1.4,2.2),Color3.fromRGB(95,92,82),Enum.Material.Rock)
	end
	local fire=ball(camps,"Fogueira",center+Vector3.new(0,2,0),Vector3.new(3,3,3),Color3.fromRGB(255,132,53),Enum.Material.Neon)
	addLight(fire,Color3.fromRGB(255,130,58),2,24)
	for i=1,4 do
		local log=block(camps,"Lenha",center+Vector3.new(rng:NextNumber(-3,3),1.5,rng:NextNumber(-3,3)),Vector3.new(5,1,1),Color3.fromRGB(95,64,42),Enum.Material.Wood,CFrame.Angles(0,rng:NextNumber(0,math.pi),0))
	end
end

-- Inimigos R15: Corsários da Névoa e Guardiões das Ruínas.
local enemiesFolder=folder("Inimigos")
local enemySpawns={
	{pos=Vector3.new(-255,28,-130),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)},
	{pos=Vector3.new(-290,28,-170),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)},
	{pos=Vector3.new(250,28,-230),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)},
	{pos=Vector3.new(280,28,-260),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)},
	{pos=Vector3.new(-70,28,-350),name="Guardião das Ruínas",health=125,damage=11,color=Color3.fromRGB(104,112,92)},
	{pos=Vector3.new(65,28,-350),name="Guardião das Ruínas",health=125,damage=11,color=Color3.fromRGB(104,112,92)},
	{pos=Vector3.new(310,28,175),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)},
	{pos=Vector3.new(-340,28,105),name="Corsário da Névoa",health=85,damage=8,color=Color3.fromRGB(76,92,103)}
}
local function spawnEnemy(def,index)
	local description=Instance.new("HumanoidDescription")
	description.HeadColor=BrickColor.new("Light orange")
	description.TorsoColor=BrickColor.new(def.color)
	description.LeftArmColor=BrickColor.new(def.color)
	description.RightArmColor=BrickColor.new(def.color)
	description.LeftLegColor=BrickColor.new("Dark stone grey")
	description.RightLegColor=BrickColor.new("Dark stone grey")
	description.HeightScale=1
	description.WidthScale=1
	description.DepthScale=1
	description.HeadScale=1
	local ok,modelOrError=pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description,Enum.HumanoidRigType.R15)
	end)
	description:Destroy()
	if not ok or not modelOrError then
		warn("[Ilha] Nao foi possivel criar inimigo R15: "..tostring(modelOrError))
		return
	end
	local model=modelOrError
	model.Name=def.name.."_"..index
	model:SetAttribute("IslandEnemy",true)
	model:SetAttribute("EnemyKind",def.name)
	model:SetAttribute("CombatKillRewarded",false)
	model.Parent=enemiesFolder
	local humanoid=model:FindFirstChildOfClass("Humanoid")
	local root=model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then model:Destroy() return end
	model:PivotTo(CFrame.new(def.pos))
	humanoid.DisplayName=def.name
	humanoid.MaxHealth=def.health
	humanoid.Health=def.health
	humanoid.WalkSpeed=12
	humanoid.JumpPower=38
	humanoid.BreakJointsOnDeath=false
	humanoid.AutoRotate=true
	for _,d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			pcall(function() d:SetNetworkOwner(nil) end)
		end
	end
	CollectionService:AddTag(model,QUEST_TAG)
	local highlight=Instance.new("Highlight")
	highlight.FillColor=def.color
	highlight.OutlineColor=Color3.fromRGB(210,220,204)
	highlight.FillTransparency=0.86
	highlight.OutlineTransparency=0.72
	highlight.DepthMode=Enum.HighlightDepthMode.Occluded
	highlight.Parent=model
	local billboard=Instance.new("BillboardGui")
	billboard.Size=UDim2.fromOffset(170,28)
	billboard.StudsOffset=Vector3.new(0,4.5,0)
	billboard.MaxDistance=65
	billboard.AlwaysOnTop=true
	billboard.Parent=root
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Text=def.name
	label.TextColor3=Color3.fromRGB(230,220,195)
	label.TextStrokeTransparency=0.25
	label.TextScaled=true
	label.Font=Enum.Font.GothamBold
	label.Parent=billboard
	local nextHit={}
	local alive=true
	local function questKillCredit()
		local userId=model:GetAttribute("CombatLastAttackerUserId") or 0
		local player=Players:GetPlayerByUserId(userId)
		if player and (player:GetAttribute("IslandQuest_captain_State") or "NONE")=="ACTIVE" then
			local count=player:GetAttribute("IslandQuest_captain_Progress") or 0
			if count<3 then
				count+=1
				player:SetAttribute("IslandQuest_captain_Progress",count)
				local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
				if event then event:FireClient(player,"Um corsário foi derrotado.","MARÉ DE PROBLEMAS",count.." / 3") end
			end
		end
	end
	humanoid.Died:Connect(function()
		if not alive then return end
		alive=false
		questKillCredit()
		task.delay(5,function() if model.Parent then model:Destroy() end end)
		task.delay(18,function() spawnEnemy(def,index) end)
	end)
	task.spawn(function()
		while alive and model.Parent and humanoid.Health>0 do
			task.wait(0.35)
			local nearest,nearestDistance
			for _,player in ipairs(Players:GetPlayers()) do
				local character=player.Character
				local ph=character and character:FindFirstChildOfClass("Humanoid")
				local pr=character and character:FindFirstChild("HumanoidRootPart")
				if ph and pr and ph.Health>0 then
					local distance=(pr.Position-root.Position).Magnitude
					if distance<62 and (not nearestDistance or distance<nearestDistance) then
						nearest,nearestDistance=character,distance
					end
				end
			end
			if nearest and nearestDistance then
				local targetRoot=nearest:FindFirstChild("HumanoidRootPart")
				local targetHumanoid=nearest:FindFirstChildOfClass("Humanoid")
				if targetRoot and targetHumanoid then
					if nearestDistance>4.7 then
						humanoid:MoveTo(targetRoot.Position)
					else
						humanoid:MoveTo(root.Position)
						local player=Players:GetPlayerFromCharacter(nearest)
						local key=player and player.UserId or nearest
						local now=os.clock()
						if now-(nextHit[key] or 0)>1.45 then
							nextHit[key]=now
							local damage=def.damage
							if nearest:GetAttribute("CombatBlocking")==true then damage=math.max(2,math.floor(damage*0.25)) end
							targetHumanoid:TakeDamage(damage)
							nearest:SetAttribute("IslandLastEnemyHitAt",Workspace:GetServerTimeNow())
						end
					end
				end
			else
				humanoid:MoveTo(def.pos)
			end
		end
	end)
end
for i,def in ipairs(enemySpawns) do task.spawn(spawnEnemy,def,i) end

-- Remote de mensagens e HUD de missões.
local messageEvent=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
if not messageEvent then
	messageEvent=Instance.new("RemoteEvent")
	messageEvent.Name="IslandMessageEvent"
	messageEvent.Parent=ReplicatedStorage
end
for _,player in ipairs(Players:GetPlayers()) do
	if player:GetAttribute("Gold")==nil then player:SetAttribute("Gold",0) end
	task.delay(3,function()
		if player.Parent and messageEvent then
			messageEvent:FireClient(player,"Bem-vindo à Ilha do Horizonte. Explore o porto, conheça os habitantes e descubra o que existe além das ruínas.","ILHA DO HORIZONTE","Fale com a Capitã Mara para começar.")
		end
	end)
end
Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Gold",0)
	task.delay(3,function()
		if player.Parent and messageEvent then
			messageEvent:FireClient(player,"Bem-vindo à Ilha do Horizonte. Explore o porto, conheça os habitantes e descubra o que existe além das ruínas.","ILHA DO HORIZONTE","Fale com a Capitã Mara para começar.")
		end
	end)
end)

-- Spawn no coração da vila.
local spawn=Instance.new("SpawnLocation")
spawn.Name="PlayerSpawn"
spawn.Size=Vector3.new(12,1.2,12)
spawn.CFrame=CFrame.new(0,28,185)
spawn.Anchored=true
spawn.Neutral=true
spawn.AllowTeamChangeOnTouch=false
spawn.Material=Enum.Material.WoodPlanks
spawn.Color=Color3.fromRGB(166,127,81)
spawn.Parent=island
cylinder(island,"Base do spawn",Vector3.new(0,26.8,185),20,2,Color3.fromRGB(119,105,83),Enum.Material.Slate)

-- Pequenos barcos à deriva para dar escala ao oceano.
for i=1,4 do
	local x=rng:NextNumber(-650,650)
	local z=rng:NextNumber(-650,650)
	if math.abs(x)>520 or math.abs(z)>520 then
		local raft=folder("Balsa distante "..i,props)
		block(raft,"Madeira",Vector3.new(x,-1,z),Vector3.new(15,2,25),Color3.fromRGB(117,83,55),Enum.Material.WoodPlanks)
		block(raft,"Mastro",Vector3.new(x,-1+9,z),Vector3.new(1,18,1),Color3.fromRGB(90,66,45),Enum.Material.Wood)
		block(raft,"Pano",Vector3.new(x,-1+11,z),Vector3.new(9,10,0.4),Color3.fromRGB(210,204,175),Enum.Material.Fabric)
	end
end

print("[Ilha do Horizonte] Etapa 1: terreno irregular de 1.500 studs, biomas, lago, cachoeira, rio, trilhas, costa e ilha secundária gerados.")
