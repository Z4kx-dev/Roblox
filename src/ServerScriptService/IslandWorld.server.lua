-- Ilha do Horizonte: mapa-hub original para o crossover.
-- Construido proceduralmente no servidor para dispensar Roblox Studio.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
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

local function secondaryGroundHeight(x,z)
	return 12+gaussian(x,z,220,815,75,75,13)+2*math.sin(x/21)*math.cos(z/19)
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
				h=secondaryGroundHeight(x,z)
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
local lakeGround=groundHeight(315,-300)
local lakeCenter=Vector3.new(315,lakeGround,-300)
-- Escava uma bacia ampla e mantém a lâmina d'água abaixo da borda natural.
terrain:FillBall(lakeCenter-Vector3.new(0,40,0),76,Enum.Material.Air)
terrain:FillBall(lakeCenter-Vector3.new(0,65,0),69,Enum.Material.Water)
local riverPoints={
	Vector3.new(285,groundHeight(285,-245)-5,-245),
	Vector3.new(255,groundHeight(255,-160)-5,-160),
	Vector3.new(210,groundHeight(210,-75)-5,-75),
	Vector3.new(160,groundHeight(160,20)-5,20),
	Vector3.new(120,groundHeight(120,115)-5,115),
	Vector3.new(88,groundHeight(88,210)-5,210),
	Vector3.new(52,groundHeight(52,305)-5,305),
	Vector3.new(20,groundHeight(20,405)-5,405),
	Vector3.new(0,groundHeight(0,520)-5,520),
	Vector3.new(0,groundHeight(0,640)-5,640),
	Vector3.new(0,groundHeight(0,690)-5,690)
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
waterSheet("Cortina da cachoeira",Vector3.new(315,lakeGround+3,-300),Vector3.new(315,groundHeight(315,-300)-47,-300),28,0.18)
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

local function inSettlementArea(x,z)
	return (math.abs(x)<220 and z> -50 and z<290)
		or (math.abs(x)<210 and z>330 and z<565)
		or (x> -525 and x< -280 and z>170 and z<390)
		or (x> -170 and x<145 and z> -575 and z< -405)
end

local treePositions={
	{-520,-350,1.25},{-450,-420,1.1},{-350,-490,1.25},{-230,-540,1.1},{-100,-560,1.2},
	{90,-540,1.2},{180,-500,1.15},{250,-430,1.2},{350,-390,1.3},{410,-320,1.1},
	{430,-220,1.2},{380,-130,1.35},{-520,-100,1.25},{-450,30,1.1},{-430,180,1.2},
	{-500,340,1.15},{-360,420,1.2},{-220,480,1.15},{120,480,1.1},{250,420,1.25},
	{360,330,1.2},{440,250,1.15},{570,160,1.3},{580,-120,1.1},{-300,-300,1.2},
	{-250,-230,1.1},{300,-250,1.25},{350,-190,1.15},{-170,310,1.1},{180,280,1.15}
}
for _,data in ipairs(treePositions) do
	if not inSettlementArea(data[1],data[2]) then makeTree(data[1],data[2],data[3]) end
end
for i=1,105 do
	local angle=rng:NextNumber(0,math.pi*2)
	local radius=rng:NextNumber(250,610)
	local x,z=math.cos(angle)*radius,math.sin(angle)*radius
	local inSettlement=inSettlementArea(x,z)
	local inLake=math.abs(x-315)<105 and math.abs(z+300)<105
	if not inSettlement and not inLake and math.sqrt(x*x+z*z)<coastRadius(angle)-28 then
		makeTree(x,z,rng:NextNumber(0.72,1.18))
	end
end

for i=1,190 do
	local angle=rng:NextNumber(0,math.pi*2)
	local radius=rng:NextNumber(120,650)
	local x,z=math.cos(angle)*radius,math.sin(angle)*radius
	local inSettlement=inSettlementArea(x,z)
	if not inSettlement and not (math.abs(x-315)<105 and math.abs(z+300)<105) and math.sqrt(x*x+z*z)<coastRadius(angle)-18 then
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
local ruinBase=Vector3.new(220,secondaryGroundHeight(220,815)+2.5,815)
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

-- ARQUITETURA ETAPA 2: assentamentos, edifícios distintos e interiores utilizáveis.
local buildings = folder("Construcoes")
local architecture = folder("Arquitetura")
local function groundBase(x,z)
	return groundHeight(x,z)+1.1
end
local function trimBlock(parent,name,pos,size,color)
	return block(parent,name,pos,size,color or Color3.fromRGB(190,163,119),Enum.Material.Wood)
end
local function addWindow(model,x,y,z,face,trim)
	local glass
	if face=="front" then
		glass=block(model,"Janela envidraçada",Vector3.new(x,y,z),Vector3.new(5.5,4.5,0.35),Color3.fromRGB(123,183,196),Enum.Material.Glass,nil,{transparency=0.22,canCollide=false})
		for _,dx in ipairs({-3.1,3.1}) do trimBlock(model,"Moldura da janela",Vector3.new(x+dx,y,z-0.22),Vector3.new(0.55,5.1,0.65),trim) end
		trimBlock(model,"Travessa da janela",Vector3.new(x,y,z-0.25),Vector3.new(5.8,0.5,0.65),trim)
	else
		glass=block(model,"Janela envidraçada",Vector3.new(x,y,z),Vector3.new(0.35,4.5,5.5),Color3.fromRGB(123,183,196),Enum.Material.Glass,nil,{transparency=0.22,canCollide=false})
		for _,dz in ipairs({-3.1,3.1}) do trimBlock(model,"Moldura da janela",Vector3.new(x-0.22,y,z+dz),Vector3.new(0.65,5.1,0.55),trim) end
		trimBlock(model,"Travessa da janela",Vector3.new(x-0.25,y,z),Vector3.new(0.65,0.5,5.8),trim)
	end
	return glass
end
local function addStool(model,pos,wood)
	block(model,"Assento",pos+Vector3.new(0,1.8,0),Vector3.new(3.2,0.6,3.2),wood,Enum.Material.Wood)
	for _,dx in ipairs({-1,1}) do for _,dz in ipairs({-1,1}) do
		block(model,"Perna do banco",pos+Vector3.new(dx*1.1,0.9,dz*1.1),Vector3.new(0.45,1.8,0.45),wood,Enum.Material.Wood)
	end end
end
local function addTable(model,pos,wood)
	block(model,"Tampo da mesa",pos+Vector3.new(0,3.2,0),Vector3.new(8,0.8,5.5),wood,Enum.Material.WoodPlanks)
	for _,dx in ipairs({-3,3}) do for _,dz in ipairs({-1.8,1.8}) do
		block(model,"Pé da mesa",pos+Vector3.new(dx,1.6,dz),Vector3.new(0.65,3.2,0.65),wood,Enum.Material.Wood)
	end end
end
local function addCrate(model,pos,scale,color)
	local s=scale or 1
	block(model,"Caixote",pos+Vector3.new(0,2*s,0),Vector3.new(4*s,4*s,4*s),color or Color3.fromRGB(133,91,54),Enum.Material.WoodPlanks)
	for _,side in ipairs({-1,1}) do
		block(model,"Travessa do caixote",pos+Vector3.new(side*2.05*s,2*s,0),Vector3.new(0.35*s,4.2*s,4.2*s),Color3.fromRGB(177,133,83),Enum.Material.Wood)
	end
end
local function buildBuilding(cfg)
	local name,cx,cz=cfg.name,cfg.x,cfg.z
	local width,depth,height=cfg.w,cfg.d,cfg.h
	local y=groundBase(cx,cz)
	local model=folder(name,buildings)
	model:SetAttribute("BuildingType",cfg.kind or "residential")
	model:SetAttribute("InteriorAccessible",true)
	model:SetAttribute("ArchitecturalStyle",cfg.roof or "gable")
	local wall=cfg.wall or Color3.fromRGB(157,128,91)
	local roof=cfg.roofColor or Color3.fromRGB(75,67,58)
	local wood=cfg.wood or Color3.fromRGB(105,73,49)
	local trim=cfg.trim or Color3.fromRGB(222,198,151)
	local halfW,halfD=width/2,depth/2
	-- Fundação elevada e piso contínuo.
	block(model,"Fundação de pedra",Vector3.new(cx,y-0.7,cz),Vector3.new(width+4,1.6,depth+4),Color3.fromRGB(92,91,82),Enum.Material.Cobblestone)
	block(model,"Piso interno",Vector3.new(cx,y+0.18,cz),Vector3.new(width,0.45,depth),cfg.floorColor or Color3.fromRGB(143,108,73),Enum.Material.WoodPlanks)
	-- Fachada frontal dividida para preservar uma entrada real.
	local doorW=cfg.doorW or 6
	local sideW=(width-doorW)/2
	block(model,"Parede frontal esquerda",Vector3.new(cx-(doorW/2+sideW/2),y+height/2,cz+halfD),Vector3.new(sideW,height,1.8),wall,Enum.Material.WoodPlanks)
	block(model,"Parede frontal direita",Vector3.new(cx+(doorW/2+sideW/2),y+height/2,cz+halfD),Vector3.new(sideW,height,1.8),wall,Enum.Material.WoodPlanks)
	block(model,"Verga da entrada",Vector3.new(cx,y+height-1.1,cz+halfD),Vector3.new(doorW+1.5,2.2,1.8),wall,Enum.Material.Wood)
	block(model,"Parede traseira",Vector3.new(cx,y+height/2,cz-halfD),Vector3.new(width,height,1.8),wall,Enum.Material.WoodPlanks)
	block(model,"Parede lateral esquerda",Vector3.new(cx-halfW,y+height/2,cz),Vector3.new(1.8,height,depth),wall,Enum.Material.WoodPlanks)
	block(model,"Parede lateral direita",Vector3.new(cx+halfW,y+height/2,cz),Vector3.new(1.8,height,depth),wall,Enum.Material.WoodPlanks)
	-- Montantes aparentes e vigas estruturais.
	for _,sx in ipairs({-1,1}) do
		for _,sz in ipairs({-1,1}) do
			block(model,"Pilar estrutural",Vector3.new(cx+sx*(halfW-1.5),y+height/2,cz+sz*(halfD-1.5)),Vector3.new(1.5,height+0.5,1.5),wood,Enum.Material.Wood)
		end
	end
	block(model,"Viga frontal",Vector3.new(cx,y+height-0.8,cz+halfD+0.15),Vector3.new(width+1,1.2,1.2),wood,Enum.Material.Wood)
	-- Porta articulável visualmente separada, com maçaneta e degraus.
	local door=block(model,"Porta de entrada",Vector3.new(cx,y+height*0.34,cz+halfD+0.35),Vector3.new(doorW-0.6,height*0.68,0.65),cfg.doorColor or wood,Enum.Material.WoodPlanks,nil,{canCollide=false})
	door:SetAttribute("BuildingDoor",true)
	ball(model,"Maçaneta",Vector3.new(cx+doorW*0.32,y+height*0.34,cz+halfD+0.78),Vector3.new(0.55,0.55,0.55),Color3.fromRGB(190,157,83),Enum.Material.Metal)
	block(model,"Degrau da entrada",Vector3.new(cx,y+0.35,cz+halfD+2.4),Vector3.new(doorW+1,0.7,3.5),Color3.fromRGB(124,116,99),Enum.Material.Slate)
	-- Janelas frontais e laterais com moldura, peitoril e venezianas.
	for _,sx in ipairs({-1,1}) do
		local wx=cx+sx*(halfW-5)
		addWindow(model,wx,y+height*0.59,cz+halfD+0.96,"front",trim)
		block(model,"Veneziana",Vector3.new(wx-sx*3.5,y+height*0.59,cz+halfD+1.08),Vector3.new(1.2,5.1,0.45),cfg.shutter or wood,Enum.Material.Wood)
		local wz=cz+depth*0.12
		addWindow(model,cx+sx*(halfW+0.96),y+height*0.58,wz,"side",trim)
	end
	-- Beirais.
	block(model,"Beiral frontal",Vector3.new(cx,y+height+0.4,cz+halfD+2),Vector3.new(width+5,0.8,3),wood,Enum.Material.Wood)
	block(model,"Beiral traseiro",Vector3.new(cx,y+height+0.4,cz-halfD-2),Vector3.new(width+5,0.8,3),wood,Enum.Material.Wood)
	-- Telhados distintos por tipologia.
	local roofY=y+height+width*0.16
	if cfg.roof=="hip" then
		part(model,"Água frontal do telhado",Vector3.new(width+7,2.4,depth*0.58),CFrame.new(cx,y+height+width*0.10,cz+depth*0.22)*CFrame.Angles(math.rad(28),0,0),roof,Enum.Material.WoodPlanks)
		part(model,"Água traseira do telhado",Vector3.new(width+7,2.4,depth*0.58),CFrame.new(cx,y+height+width*0.10,cz-depth*0.22)*CFrame.Angles(-math.rad(28),0,0),roof,Enum.Material.WoodPlanks)
		part(model,"Água esquerda do telhado",Vector3.new(depth+7,2.4,width*0.58),CFrame.new(cx-width*0.22,y+height+width*0.10,cz)*CFrame.Angles(0,0,math.rad(28))*CFrame.Angles(0,math.rad(90),0),roof,Enum.Material.WoodPlanks)
		part(model,"Água direita do telhado",Vector3.new(depth+7,2.4,width*0.58),CFrame.new(cx+width*0.22,y+height+width*0.10,cz)*CFrame.Angles(0,0,-math.rad(28))*CFrame.Angles(0,math.rad(90),0),roof,Enum.Material.WoodPlanks)
	elseif cfg.roof=="shed" then
		part(model,"Telhado de uma água",Vector3.new(width+7,2.5,depth+7),CFrame.new(cx,y+height+2,cz)*CFrame.Angles(math.rad(12),0,0),roof,Enum.Material.WoodPlanks)
	elseif cfg.roof=="flat" then
		block(model,"Platibanda",Vector3.new(cx,y+height+1.5,cz),Vector3.new(width+4,2.5,depth+4),roof,Enum.Material.Concrete)
		block(model,"Cobertura plana",Vector3.new(cx,y+height+2.8,cz),Vector3.new(width+2,0.8,depth+2),Color3.fromRGB(112,105,91),Enum.Material.Slate)
	else
		local angle=math.rad(cfg.roofAngle or 30)
		local panelLength=math.sqrt((width/2+3)^2+(width*0.28)^2)
		part(model,"Água esquerda do telhado",Vector3.new(panelLength,2.8,depth+7),CFrame.new(cx-width*0.235,roofY,cz)*CFrame.Angles(0,0,-angle),roof,Enum.Material.WoodPlanks)
		part(model,"Água direita do telhado",Vector3.new(panelLength,2.8,depth+7),CFrame.new(cx+width*0.235,roofY,cz)*CFrame.Angles(0,0,angle),roof,Enum.Material.WoodPlanks)
		block(model,"Cumeeira",Vector3.new(cx,y+height+width*0.29,cz),Vector3.new(2.2,2.2,depth+9),trim,Enum.Material.Wood)
		for _,sx in ipairs({-1,1}) do
			block(model,"Frontão triangular estilizado",Vector3.new(cx+sx*width*0.24,y+height+width*0.12,cz+halfD-0.2),Vector3.new(width*0.48,4,1.2),cfg.gableColor or wall,Enum.Material.WoodPlanks)
		end
	end
	if cfg.kind=="tavern" then
		block(model,"Chaminé de tijolos",Vector3.new(cx+width*0.29,y+height+8,cz-depth*0.27),Vector3.new(4.5,16,4.5),Color3.fromRGB(105,82,67),Enum.Material.Brick)
		block(model,"Coroamento da chaminé",Vector3.new(cx+width*0.29,y+height+16.2,cz-depth*0.27),Vector3.new(6,1.2,6),Color3.fromRGB(76,69,62),Enum.Material.Slate)
	end
	-- Interior: divisórias baixas, iluminação, tapete e mobiliário próprio por função.
	block(model,"Tapete central",Vector3.new(cx,y+0.48,cz-2),Vector3.new(width*0.42,0.12,depth*0.32),cfg.rug or Color3.fromRGB(126,76,58),Enum.Material.Fabric)
	local lamp=part(model,"Luminária interna",Vector3.new(1.2,1.2,1.2),CFrame.new(cx,y+height-1.8,cz),Color3.fromRGB(255,207,133),Enum.Material.Neon,{canCollide=false})
	addLight(lamp,Color3.fromRGB(255,197,126),0.8,17)
	if cfg.kind=="tavern" or cfg.kind=="inn" then
		addTable(model,Vector3.new(cx-width*0.22,y+0.5,cz-depth*0.18),wood)
		addTable(model,Vector3.new(cx+width*0.22,y+0.5,cz-depth*0.18),wood)
		for _,p in ipairs({Vector3.new(cx-width*0.22,y,cz-depth*0.18-5),Vector3.new(cx-width*0.22,y,cz-depth*0.18+5),Vector3.new(cx+width*0.22,y,cz-depth*0.18-5),Vector3.new(cx+width*0.22,y,cz-depth*0.18+5)}) do addStool(model,p,wood) end
		block(model,"Balcão de atendimento",Vector3.new(cx,y+2.3,cz+depth*0.23),Vector3.new(width*0.72,4.6,3.5),wood,Enum.Material.WoodPlanks)
		for i=1,4 do block(model,"Prateleira de bebidas",Vector3.new(cx-width*0.34+(i-1)*width*0.22,y+height*0.62,cz+depth*0.42),Vector3.new(3,1,3),trim,Enum.Material.Wood) end
		block(model,"Lareira",Vector3.new(cx-width*0.32,y+3.8,cz-depth*0.38),Vector3.new(5,7.5,3),Color3.fromRGB(72,67,60),Enum.Material.Brick)
		local fire=ball(model,"Brasa da lareira",Vector3.new(cx-width*0.32,y+2.5,cz-depth*0.38+1.8),Vector3.new(2,2,0.7),Color3.fromRGB(255,126,54),Enum.Material.Neon)
		addLight(fire,Color3.fromRGB(255,123,55),1.2,13)
	elseif cfg.kind=="smith" then
		block(model,"Bigorna",Vector3.new(cx-width*0.22,y+2,cz-depth*0.12),Vector3.new(5,2.5,4),Color3.fromRGB(75,79,82),Enum.Material.Metal)
		block(model,"Forja",Vector3.new(cx+width*0.24,y+2.5,cz-depth*0.3),Vector3.new(7,5,7),Color3.fromRGB(71,67,62),Enum.Material.Brick)
		local coal=ball(model,"Carvão aceso",Vector3.new(cx+width*0.24,y+5,cz-depth*0.3),Vector3.new(3,1.5,3),Color3.fromRGB(255,105,47),Enum.Material.Neon)
		addLight(coal,Color3.fromRGB(255,111,52),1.7,19)
		for i=1,3 do block(model,"Barra de metal",Vector3.new(cx-width*0.25+i*3,y+3.6,cz+depth*0.25),Vector3.new(5,0.55,0.8),Color3.fromRGB(120,127,128),Enum.Material.Metal) end
	elseif cfg.kind=="cartographer" then
		addTable(model,Vector3.new(cx,y+0.5,cz+depth*0.08),wood)
		block(model,"Mapa aberto",Vector3.new(cx,y+3.7,cz+depth*0.08),Vector3.new(6,0.18,4),Color3.fromRGB(207,185,137),Enum.Material.Fabric)
		for i=1,3 do block(model,"Estante de mapas",Vector3.new(cx-width*0.36+(i-1)*5,y+height*0.43,cz-depth*0.4),Vector3.new(4,7,2),wood,Enum.Material.WoodPlanks) end
		for i=1,4 do cylinder(model,"Rolo de pergaminho",Vector3.new(cx-width*0.3+i*3,y+4.3,cz+depth*0.1),0.8,4,Color3.fromRGB(216,197,153),Enum.Material.Fabric) end
	elseif cfg.kind=="fisher" then
		block(model,"Bancada de limpeza",Vector3.new(cx,y+2,cz-depth*0.24),Vector3.new(width*0.58,3,5),wood,Enum.Material.WoodPlanks)
		for i=1,4 do
			local fish=ball(model,"Cesta de pesca",Vector3.new(cx-width*0.32+(i-1)*width*0.2,y+1.1,cz+depth*0.22),Vector3.new(3,2,3),Color3.fromRGB(146,119,83),Enum.Material.Wood)
			fish.Shape=Enum.PartType.Ball
		end
		block(model,"Rede pendurada",Vector3.new(cx,y+height*0.62,cz+depth*0.43),Vector3.new(width*0.55,4,0.3),Color3.fromRGB(175,157,119),Enum.Material.Fabric)
	elseif cfg.kind=="warehouse" or cfg.kind=="barn" then
		for i=1,6 do addCrate(model,Vector3.new(cx-width*0.34+(i%3)*width*0.3,y+0.5,cz-depth*0.22+math.floor((i-1)/3)*7),i%2==0 and 0.85 or 1) end
		block(model,"Prateleira de estoque",Vector3.new(cx,y+height*0.48,cz-depth*0.4),Vector3.new(width*0.72,1,2),wood,Enum.Material.Wood)
	elseif cfg.kind=="dojo" then
		block(model,"Tatame principal",Vector3.new(cx,y+0.55,cz),Vector3.new(width*0.72,0.25,depth*0.65),Color3.fromRGB(164,145,105),Enum.Material.Fabric)
		for i=1,3 do block(model,"Arma de treino",Vector3.new(cx-width*0.35+i*5,y+3,cz-depth*0.38),Vector3.new(0.6,0.6,9),Color3.fromRGB(126,86,52),Enum.Material.Wood) end
		for _,sx in ipairs({-1,1}) do block(model,"Suporte de treino",Vector3.new(cx+sx*width*0.34,y+4,cz+depth*0.32),Vector3.new(3,8,3),wood,Enum.Material.Wood) end
	elseif cfg.kind=="farmhouse" then
		block(model,"Fogão a lenha",Vector3.new(cx+width*0.28,y+2,cz-depth*0.28),Vector3.new(5,4,5),Color3.fromRGB(83,79,72),Enum.Material.Brick)
		addTable(model,Vector3.new(cx-width*0.2,y+0.5,cz-depth*0.12),wood)
		block(model,"Cama",Vector3.new(cx+width*0.22,y+1.3,cz+depth*0.2),Vector3.new(9,1.5,5),Color3.fromRGB(119,139,137),Enum.Material.Fabric)
	else
		addTable(model,Vector3.new(cx-width*0.18,y+0.5,cz-depth*0.15),wood)
		block(model,"Cama ou banco",Vector3.new(cx+width*0.2,y+1.1,cz+depth*0.18),Vector3.new(8,1.2,4),cfg.fabric or Color3.fromRGB(91,119,133),Enum.Material.Fabric)
		for i=1,3 do addCrate(model,Vector3.new(cx-width*0.34+(i-1)*5,y+0.5,cz-depth*0.35),0.65) end
	end
	-- Varanda, guarda-corpo e placa identificadora.
	if cfg.porch~=false then
		block(model,"Varanda",Vector3.new(cx,y+0.05,cz+halfD+4),Vector3.new(width*0.72,0.65,7),wood,Enum.Material.WoodPlanks)
		for _,sx in ipairs({-1,1}) do
			block(model,"Pilar da varanda",Vector3.new(cx+sx*(width*0.34),y+height*0.34,cz+halfD+6),Vector3.new(1.2,height*0.68,1.2),wood,Enum.Material.Wood)
		end
	end
	local plaque=block(model,"Placa externa",Vector3.new(cx,y+height+3,cz+halfD+1.4),Vector3.new(math.min(width*0.75,22),2.2,0.5),trim,Enum.Material.Wood)
	local surface=Instance.new("SurfaceGui")
	surface.Face=Enum.NormalId.Front
	surface.CanvasSize=Vector2.new(500,100)
	surface.Parent=plaque
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Text=cfg.sign or name
	label.TextColor3=Color3.fromRGB(57,48,38)
	label.TextScaled=true
	label.Font=Enum.Font.GothamBold
	label.Parent=surface
	return model,y
end

-- Vila central: edifícios públicos, comércio e residências com plantas e fachadas próprias.
buildBuilding({name="Taverna da Baleia Azul",x=78,z=118,w=36,d=30,h=18,kind="tavern",roof="hip",wall=Color3.fromRGB(150,104,70),roofColor=Color3.fromRGB(58,58,54),wood=Color3.fromRGB(91,61,42),rug=Color3.fromRGB(128,62,48),sign="BALEIA AZUL"})
buildBuilding({name="Oficina do Ferreiro",x=-82,z=105,w=31,d=27,h=16,kind="smith",roof="shed",wall=Color3.fromRGB(111,91,74),roofColor=Color3.fromRGB(58,58,56),wood=Color3.fromRGB(75,61,49),porch=false,sign="FERREIRO"})
buildBuilding({name="Casa do Cartógrafo",x=-72,z=-52,w=27,d=24,h=15,kind="cartographer",roof="gable",wall=Color3.fromRGB(190,157,109),roofColor=Color3.fromRGB(91,69,57),wood=Color3.fromRGB(105,75,52),sign="CARTOGRAFIA"})
buildBuilding({name="Casa do Pescador",x=83,z=-75,w=26,d=23,h=14,kind="fisher",roof="shed",wall=Color3.fromRGB(169,151,119),roofColor=Color3.fromRGB(75,91,83),wood=Color3.fromRGB(112,83,56),sign="PESCADOR"})
buildBuilding({name="Armazém do Porto",x=-120,z=225,w=39,d=31,h=19,kind="warehouse",roof="gable",wall=Color3.fromRGB(133,103,75),roofColor=Color3.fromRGB(72,65,55),wood=Color3.fromRGB(94,66,45),porch=false,doorW=11,sign="ARMAZÉM"})
buildBuilding({name="Posto dos Vigias",x=235,z=85,w=25,d=24,h=18,kind="watch",roof="hip",wall=Color3.fromRGB(117,130,119),roofColor=Color3.fromRGB(63,74,69),wood=Color3.fromRGB(76,86,76),sign="VIGIAS"})
buildBuilding({name="Cabana da Floresta",x=-265,z=-205,w=24,d=22,h=14,kind="cabin",roof="gable",wall=Color3.fromRGB(111,91,68),roofColor=Color3.fromRGB(54,72,56),wood=Color3.fromRGB(77,62,45),sign="CABANA"})
buildBuilding({name="Casa do Conselho",x=0,z=178,w=34,d=29,h=20,kind="public",roof="hip",wall=Color3.fromRGB(183,166,132),roofColor=Color3.fromRGB(75,73,66),wood=Color3.fromRGB(111,86,59),sign="CONSELHO"})
buildBuilding({name="Dojo da Maré Serena",x=174,z=190,w=42,d=34,h=17,kind="dojo",roof="hip",wall=Color3.fromRGB(183,164,125),roofColor=Color3.fromRGB(65,72,65),wood=Color3.fromRGB(104,78,51),floorColor=Color3.fromRGB(132,105,76),sign="DOJO"})
buildBuilding({name="Mercado das Velas",x=112,z=245,w=31,d=24,h=14,kind="shop",roof="shed",wall=Color3.fromRGB(196,171,123),roofColor=Color3.fromRGB(111,72,56),wood=Color3.fromRGB(115,78,48),sign="MERCADO"})
buildBuilding({name="Casa dos Navegantes",x=-175,z=20,w=25,d=22,h=14,kind="residential",roof="gable",wall=Color3.fromRGB(151,166,153),roofColor=Color3.fromRGB(72,79,69),wood=Color3.fromRGB(87,76,59),sign="RESIDÊNCIA"})
buildBuilding({name="Residência da Praça",x=175,z=25,w=27,d=23,h=15,kind="residential",roof="hip",wall=Color3.fromRGB(192,166,125),roofColor=Color3.fromRGB(92,68,57),wood=Color3.fromRGB(109,76,51),sign="RESIDÊNCIA"})

-- Porto comercial: armazéns, mercado de peixe, administração e estaleiro.
buildBuilding({name="Casa da Capitania",x=-72,z=360,w=31,d=25,h=18,kind="public",roof="hip",wall=Color3.fromRGB(173,158,129),roofColor=Color3.fromRGB(64,72,75),wood=Color3.fromRGB(83,72,61),sign="CAPITANIA"})
buildBuilding({name="Mercado de Peixe",x=83,z=355,w=29,d=22,h=13,kind="fisher",roof="shed",wall=Color3.fromRGB(177,169,139),roofColor=Color3.fromRGB(76,91,87),wood=Color3.fromRGB(110,83,57),sign="PEIXE FRESCO"})
buildBuilding({name="Armazém das Cordas",x=-125,z=475,w=36,d=28,h=17,kind="warehouse",roof="gable",wall=Color3.fromRGB(126,100,75),roofColor=Color3.fromRGB(68,62,54),wood=Color3.fromRGB(89,64,45),porch=false,doorW=10,sign="CORDAS E VELAS"})
buildBuilding({name="Estaleiro do Porto",x=120,z=475,w=38,d=30,h=16,kind="warehouse",roof="shed",wall=Color3.fromRGB(142,111,79),roofColor=Color3.fromRGB(73,67,58),wood=Color3.fromRGB(93,65,44),porch=false,doorW=12,sign="ESTALEIRO"})

-- Povoado pesqueiro do sudoeste, com casas compactas e galpão de redes.
buildBuilding({name="Casa da Rede Azul",x=-390,z=245,w=23,d=21,h=13,kind="fisher",roof="shed",wall=Color3.fromRGB(172,157,124),roofColor=Color3.fromRGB(73,91,87),wood=Color3.fromRGB(105,79,54),sign="REDE AZUL"})
buildBuilding({name="Casa da Praia",x=-440,z=315,w=25,d=22,h=14,kind="residential",roof="gable",wall=Color3.fromRGB(198,177,139),roofColor=Color3.fromRGB(125,91,65),wood=Color3.fromRGB(125,87,55),sign="CASA DA PRAIA"})
buildBuilding({name="Galpão dos Pescadores",x=-325,z=330,w=32,d=24,h=14,kind="warehouse",roof="shed",wall=Color3.fromRGB(133,121,97),roofColor=Color3.fromRGB(67,76,69),wood=Color3.fromRGB(94,70,49),porch=false,sign="REDES E BARCOS"})

-- Núcleo rural ao norte: casa de fazenda, celeiro e moinho.
buildBuilding({name="Fazenda dos Ventos",x=-75,z=-455,w=34,d=29,h=17,kind="farmhouse",roof="gable",wall=Color3.fromRGB(175,143,102),roofColor=Color3.fromRGB(91,64,52),wood=Color3.fromRGB(103,72,47),sign="FAZENDA"})
buildBuilding({name="Celeiro do Campo Alto",x=55,z=-495,w=40,d=31,h=19,kind="barn",roof="gable",wall=Color3.fromRGB(132,83,65),roofColor=Color3.fromRGB(62,57,52),wood=Color3.fromRGB(91,58,44),porch=false,doorW=13,sign="CELEIRO"})
local mill=folder("Moinho do Campo Alto",architecture)
local mx,mz=175,-445
local my=groundBase(mx,mz)
cylinder(mill,"Base de pedra do moinho",Vector3.new(mx,my+5,mz),25,10,Color3.fromRGB(134,124,101),Enum.Material.Limestone)
cylinder(mill,"Corpo do moinho",Vector3.new(mx,my+18,mz),17,20,Color3.fromRGB(190,164,120),Enum.Material.WoodPlanks)
local millRoof=part(mill,"Telhado cônico",Vector3.new(22,12,22),CFrame.new(mx,my+34,mz),Color3.fromRGB(73,62,51),Enum.Material.WoodPlanks,{className="Part"})
millRoof.Shape=Enum.PartType.Cylinder
for i=1,4 do
	local a=(i-1)*math.pi/2
	local blade=beamBetween(mill,"Pá do moinho",Vector3.new(mx+math.cos(a)*2,my+22+math.sin(a)*2,mz),Vector3.new(mx+math.cos(a)*27,my+22+math.sin(a)*27,mz),2.2,Color3.fromRGB(218,207,176),Enum.Material.Wood)
	blade.CFrame*=CFrame.Angles(0,0,a)
end
cylinder(mill,"Eixo do moinho",Vector3.new(mx,my+22,mz+2),3,7,Color3.fromRGB(93,72,50),Enum.Material.Wood)

-- Praça central com fonte e bancos de pedra.
local plaza=folder("Praça Central",architecture)
cylinder(plaza,"Pavimento circular",Vector3.new(0,groundBase(0,75)+0.1,75),76,1.2,Color3.fromRGB(174,166,143),Enum.Material.Cobblestone)
cylinder(plaza,"Borda da fonte",Vector3.new(0,groundBase(0,75)+2,75),20,3,Color3.fromRGB(118,132,132),Enum.Material.Slate)
cylinder(plaza,"Água da fonte",Vector3.new(0,groundBase(0,75)+3.6,75),15,0.5,Color3.fromRGB(87,170,190),Enum.Material.Glass)
cylinder(plaza,"Coluna da fonte",Vector3.new(0,groundBase(0,75)+7,75),3,7,Color3.fromRGB(180,174,151),Enum.Material.Marble)
ball(plaza,"Orbe da fonte",Vector3.new(0,groundBase(0,75)+11.5,75),Vector3.new(5,5,5),Color3.fromRGB(120,205,220),Enum.Material.Neon)
addLight(plaza:FindFirstChild("Orbe da fonte"),Color3.fromRGB(108,205,235),1.4,18)
for i=1,6 do
	local a=(i-1)*math.pi/3
	local x,z=math.cos(a)*31,75+math.sin(a)*31
	block(plaza,"Banco de pedra",Vector3.new(x,groundBase(x,z)+1.2,z),Vector3.new(10,1.2,2.5),Color3.fromRGB(131,128,112),Enum.Material.Slate,CFrame.Angles(0,-a,0))
end

-- Cais ampliado, com píer principal, fingers, defensas, amarração e guindaste.
local dock=folder("Porto e Cais",architecture)
local dockY=10
for i=0,23 do
	block(dock,"Tablado do cais",Vector3.new(0,dockY+17,480+i*12),Vector3.new(38,2,11.5),Color3.fromRGB(126,88,57),Enum.Material.WoodPlanks)
end
for x=-17,17,17 do
	for z=490,750,25 do
		cylinder(dock,"Estaca de sustentação",Vector3.new(x,dockY+1,z),2.7,34,Color3.fromRGB(83,61,45),Enum.Material.Wood)
		block(dock,"Cabeça da estaca",Vector3.new(x,dockY+35,z),Vector3.new(3.5,1.4,3.5),Color3.fromRGB(143,103,69),Enum.Material.Wood)
	end
end
for _,side in ipairs({-1,1}) do
	for z=500,740,28 do
		block(dock,"Mourão de amarração",Vector3.new(side*19,dockY+23,z),Vector3.new(2.6,8,2.6),Color3.fromRGB(93,65,45),Enum.Material.Wood)
		cylinder(dock,"Cabeço de amarração",Vector3.new(side*19,dockY+27,z),3.2,1.5,Color3.fromRGB(178,143,95),Enum.Material.Wood)
	end
end
for _,z0 in ipairs({455,535,615}) do
	for x=-1,1,2 do
		for j=0,4 do block(dock,"Passarela lateral",Vector3.new(x*(20+j*5),dockY+17,z0+j*9),Vector3.new(9,1.8,8.5),Color3.fromRGB(132,94,61),Enum.Material.WoodPlanks) end
	end
end
beamBetween(dock,"Cabo de amarração",Vector3.new(-19,dockY+28,500),Vector3.new(-19,dockY+28,735),0.45,Color3.fromRGB(194,177,135),Enum.Material.Fabric)
beamBetween(dock,"Cabo de amarração",Vector3.new(19,dockY+28,500),Vector3.new(19,dockY+28,735),0.45,Color3.fromRGB(194,177,135),Enum.Material.Fabric)
block(dock,"Guindaste vertical",Vector3.new(-31,dockY+40,455),Vector3.new(3.5,30,3.5),Color3.fromRGB(95,66,45),Enum.Material.Wood)
beamBetween(dock,"Braço do guindaste",Vector3.new(-31,dockY+55,455),Vector3.new(0,dockY+55,455),2.8,Color3.fromRGB(95,66,45),Enum.Material.Wood)
beamBetween(dock,"Corda do guindaste",Vector3.new(0,dockY+54,455),Vector3.new(0,dockY+35,455),0.35,Color3.fromRGB(198,178,136),Enum.Material.Fabric)
block(dock,"Caixa suspensa",Vector3.new(0,dockY+32,455),Vector3.new(7,5,7),Color3.fromRGB(135,92,54),Enum.Material.WoodPlanks)
-- Barco de pesca atracado.
local boat=folder("Barco de pesca atracado",dock)
block(boat,"Casco",Vector3.new(49,8,555),Vector3.new(18,5,42),Color3.fromRGB(105,67,48),Enum.Material.Wood)
block(boat,"Convés",Vector3.new(49,11,555),Vector3.new(16,1,36),Color3.fromRGB(153,112,72),Enum.Material.WoodPlanks)
block(boat,"Cabine",Vector3.new(49,16,548),Vector3.new(10,9,12),Color3.fromRGB(184,160,118),Enum.Material.WoodPlanks)
block(boat,"Mastro",Vector3.new(49,29,565),Vector3.new(1.4,30,1.4),Color3.fromRGB(96,68,45),Enum.Material.Wood)
block(boat,"Vela",Vector3.new(49,31,565),Vector3.new(13,16,0.5),Color3.fromRGB(226,219,187),Enum.Material.Fabric)
for i=1,12 do
	local x=rng:NextNumber(-25,25)
	local z=rng:NextNumber(430,630)
	ball(dock,"Boia de sinalização",Vector3.new(x,28,z),Vector3.new(2.7,2.7,2.7),i%2==0 and Color3.fromRGB(208,89,65) or Color3.fromRGB(232,220,174),Enum.Material.SmoothPlastic)
end

-- Farol de alvenaria no promontório leste, com escadaria, galeria e lanterna.
local lighthouse=folder("Farol do Horizonte",architecture)
local lx,lz=500,-30
local ly=groundBase(lx,lz)
cylinder(lighthouse,"Base octogonal de pedra",Vector3.new(lx,ly+13,lz),34,26,Color3.fromRGB(203,196,170),Enum.Material.Limestone)
cylinder(lighthouse,"Torre principal",Vector3.new(lx,ly+49,lz),21,52,Color3.fromRGB(224,215,187),Enum.Material.Concrete)
for yoff=28,68,20 do cylinder(lighthouse,"Faixa vermelha",Vector3.new(lx,ly+yoff,lz),21.4,5,Color3.fromRGB(166,77,61),Enum.Material.SmoothPlastic) end
cylinder(lighthouse,"Galeria de observação",Vector3.new(lx,ly+78,lz),29,4,Color3.fromRGB(72,76,74),Enum.Material.Metal)
cylinder(lighthouse,"Lanterna envidraçada",Vector3.new(lx,ly+88,lz),19,15,Color3.fromRGB(94,150,161),Enum.Material.Glass)
cylinder(lighthouse,"Cobertura metálica",Vector3.new(lx,ly+97,lz),24,4,Color3.fromRGB(65,73,68),Enum.Material.Metal)
local beacon=ball(lighthouse,"Luz do farol",Vector3.new(lx,ly+88,lz),Vector3.new(5,5,5),Color3.fromRGB(255,239,174),Enum.Material.Neon)
addLight(beacon,Color3.fromRGB(255,229,165),4,90)
for i=1,8 do
	local a=(i-1)*math.pi/4
	local wx,wz=lx+math.cos(a)*10.5,lz+math.sin(a)*10.5
	block(lighthouse,"Janela da lanterna",Vector3.new(wx,ly+88,wz),Vector3.new(0.5,8,5),Color3.fromRGB(155,211,220),Enum.Material.Glass,CFrame.Angles(0,-a,0),{transparency=0.2,canCollide=false})
end
for i=0,31 do
	local a=i*math.pi*2/32
	local y=ly+2+i*2.8
	local x,z=lx+math.cos(a)*15,lz+math.sin(a)*15
	block(lighthouse,"Degrau helicoidal",Vector3.new(x,y,z),Vector3.new(7,1.2,4),Color3.fromRGB(131,123,105),Enum.Material.Concrete,CFrame.Angles(0,-a,0))
end
local keeper=folder("Anexo do faroleiro",lighthouse)
buildBuilding({name="Casa do Faroleiro",x=555,z=35,w=22,d=20,h=13,kind="residential",roof="hip",wall=Color3.fromRGB(187,174,143),roofColor=Color3.fromRGB(71,75,69),wood=Color3.fromRGB(101,80,59),sign="FAROLEIRO"})

-- Ruínas do Eclipse: pátio, colunata, arco e portal de quatro marcas.
local ruins=folder("Ruínas do Eclipse",architecture)
local rx,rz=0,-315
local ry=groundBase(rx,rz)
cylinder(ruins,"Plataforma ancestral",Vector3.new(rx,ry+1.5,rz),104,3,Color3.fromRGB(108,112,103),Enum.Material.Slate)
for i=1,12 do
	local a=i*math.pi*2/12
	local x,z=rx+math.cos(a)*41,rz+math.sin(a)*41
	cylinder(ruins,"Coluna antiga",Vector3.new(x,ry+17,z),5,31,Color3.fromRGB(137,139,125),Enum.Material.Limestone)
	cylinder(ruins,"Capitel",Vector3.new(x,ry+33,z),8,3,Color3.fromRGB(157,154,133),Enum.Material.Slate)
end
for side=-1,1,2 do block(ruins,"Pilar do arco",Vector3.new(rx+side*13,ry+17,rz-4),Vector3.new(4,32,5),Color3.fromRGB(128,137,126),Enum.Material.Slate) end
block(ruins,"Lintel do arco",Vector3.new(rx,ry+34,rz-4),Vector3.new(30,5,5),Color3.fromRGB(128,137,126),Enum.Material.Slate)
local portal=part(ruins,"Portal adormecido",Vector3.new(18,25,1),CFrame.new(rx,ry+19,rz-6),Color3.fromRGB(91,179,201),Enum.Material.Neon,{transparency=0.34,canCollide=false})
addLight(portal,Color3.fromRGB(87,190,224),1.5,28)
local portalPrompt=addPrompt(portal,"Examinar","Portal dos Mundos",14,0.7)
portalPrompt.Triggered:Connect(function(player)
	if player:GetAttribute("ProfileReady") ~= true then return end
	local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if event then event:FireClient(player,"O portal ainda está adormecido. Há marcas de quatro mundos diferentes ao redor do arco...","SEGREDO DESCOBERTO","As quatro marcas aguardam seus respectivos mundos.") end
end)
for i,c in ipairs({Color3.fromRGB(83,184,220),Color3.fromRGB(190,105,220),Color3.fromRGB(221,161,75),Color3.fromRGB(103,197,128)}) do
	local a=(i-1)*math.pi/2
	local rune=ball(ruins,"Runa de mundo",Vector3.new(rx+math.cos(a)*25,ry+5,rz+math.sin(a)*25),Vector3.new(3,1.5,3),c,Enum.Material.Neon)
	addLight(rune,c,0.6,9)
end

-- Gruta da Maré: entrada em arco, túnel interno, cristais e tesouro.
local cave=folder("Gruta da Maré",architecture)
local cx,cz=-315,-265
local cy=groundBase(cx,cz)
ball(cave,"Rocha esquerda da gruta",Vector3.new(cx-34,cy+17,cz),Vector3.new(35,55,85),Color3.fromRGB(78,87,80),Enum.Material.Rock)
ball(cave,"Rocha direita da gruta",Vector3.new(cx+34,cy+17,cz),Vector3.new(35,55,85),Color3.fromRGB(78,87,80),Enum.Material.Rock)
ball(cave,"Teto rochoso da gruta",Vector3.new(cx,cy+37,cz),Vector3.new(48,20,85),Color3.fromRGB(78,87,80),Enum.Material.Rock)
ball(cave,"Fundo rochoso da gruta",Vector3.new(cx,cy+17,cz-31),Vector3.new(58,55,24),Color3.fromRGB(78,87,80),Enum.Material.Rock)
block(cave,"Entrada escura",Vector3.new(cx,cy+5,cz+37),Vector3.new(34,25,4),Color3.fromRGB(19,28,29),Enum.Material.Slate,nil,{canCollide=false})
block(cave,"Piso do túnel",Vector3.new(cx,cy+0.5,cz+58),Vector3.new(55,2,70),Color3.fromRGB(74,78,73),Enum.Material.Slate)
for side=-1,1,2 do block(cave,"Parede interna",Vector3.new(cx+side*27,cy+11,cz+60),Vector3.new(4,24,70),Color3.fromRGB(63,73,72),Enum.Material.Rock) end
block(cave,"Teto interno",Vector3.new(cx,cy+24,cz+60),Vector3.new(55,4,70),Color3.fromRGB(64,74,72),Enum.Material.Rock)
for i=1,7 do
	local x=cx+rng:NextNumber(-19,19)
	local z=cz+rng:NextNumber(42,84)
	local crystal=part(cave,"Cristal azul",Vector3.new(rng:NextNumber(2,4),rng:NextNumber(8,15),rng:NextNumber(2,4)),CFrame.new(x,cy+7,z)*CFrame.Angles(0,0,rng:NextNumber(-0.2,0.2)),Color3.fromRGB(91,209,226),Enum.Material.Neon)
	addLight(crystal,Color3.fromRGB(76,194,231),1.1,18)
end
local secretChest=block(cave,"Baú esquecido",Vector3.new(cx,cy+3,cz+91),Vector3.new(8,5,6),Color3.fromRGB(117,75,43),Enum.Material.WoodPlanks)
block(cave,"Tampa do baú",Vector3.new(cx,cy+6,cz+91),Vector3.new(8.5,1.5,6.5),Color3.fromRGB(166,119,61),Enum.Material.Wood)
local chestPrompt=addPrompt(secretChest,"Abrir","Baú da Maré Antiga",10,1)
chestPrompt.Triggered:Connect(function(player)
	if player:GetAttribute("ProfileReady") ~= true then return end
	if player:GetAttribute("IslandClaim_CaveChest") then
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"O baú está vazio. Você já encontrou o tesouro.","BAÚ ANTIGO","") end
		return
	end
	player:SetAttribute("IslandClaim_CaveChest",true)
	player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+125)
	local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if event then event:FireClient(player,"Você encontrou 125 moedas antigas escondidas na gruta!","TESOURO SECRETO","+125 moedas") end
end)
local waterfall=part(cave,"Cortina d'água da gruta",Vector3.new(31,39,2),CFrame.new(cx,cy+19,cz+28),Color3.fromRGB(100,198,218),Enum.Material.Glass,{transparency=0.3,canCollide=false})
addLight(waterfall,Color3.fromRGB(88,193,220),0.45,22)
cylinder(cave,"Lagoa da cachoeira",Vector3.new(cx,cy+1,cz+22),55,2,Color3.fromRGB(68,151,173),Enum.Material.Glass)

-- Mirante e passarela elevada na encosta.
local lookout=folder("Mirante da Floresta",architecture)
for i=0,8 do
	local z=-165-i*16
	local y=groundBase(-205,z)+8+math.sin(i/8*math.pi)*5
	block(lookout,"Passarela elevada",Vector3.new(-205,y,z),Vector3.new(16,1.2,15),Color3.fromRGB(126,92,61),Enum.Material.WoodPlanks)
	for side=-1,1,2 do
		block(lookout,"Guarda-corpo",Vector3.new(-205+side*7,y+3,z),Vector3.new(0.8,5,15),Color3.fromRGB(103,76,53),Enum.Material.Wood)
		block(lookout,"Pilar da passarela",Vector3.new(-205+side*7,y-4,z),Vector3.new(1,9,1),Color3.fromRGB(90,66,47),Enum.Material.Wood)
	end
end
local lookoutY=groundBase(-205,-300)+10
block(lookout,"Plataforma do mirante",Vector3.new(-205,lookoutY,-300),Vector3.new(32,2,28),Color3.fromRGB(131,99,66),Enum.Material.WoodPlanks)
local telescope=cylinder(lookout,"Telescópio",Vector3.new(-205,lookoutY+6,-300),3,13,Color3.fromRGB(65,77,83),Enum.Material.Metal)
telescope.CFrame*=CFrame.Angles(math.rad(65),0,math.rad(25))

-- Placas de orientação distribuídas nas entradas dos bairros.
local function sign(pos,title,subtitle)
	local model=folder("Placa_"..title,props)
	block(model,"Poste",pos+Vector3.new(0,4,0),Vector3.new(1.2,8,1.2),Color3.fromRGB(94,67,46),Enum.Material.Wood)
	local board=block(model,"Placa",pos+Vector3.new(0,8,0),Vector3.new(18,6,1),Color3.fromRGB(112,77,49),Enum.Material.WoodPlanks)
	local gui=Instance.new("SurfaceGui")
	gui.Face=Enum.NormalId.Front
	gui.CanvasSize=Vector2.new(600,220)
	gui.Parent=board
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Text=title.."\n"..subtitle
	label.TextColor3=Color3.fromRGB(255,232,190)
	label.TextScaled=true
	label.Font=Enum.Font.GothamBold
	label.Parent=gui
end
sign(Vector3.new(0,groundBase(0,255),255),"PORTO","Vila e cais")
sign(Vector3.new(0,groundBase(0,-250),-250),"RUÍNAS","Siga as pedras antigas")
sign(Vector3.new(500,groundBase(500,-30),-30),"FAROL","Leste da ilha")
sign(Vector3.new(-220,groundBase(-220,-180),-180),"FLORESTA","Trilha da cachoeira")
sign(Vector3.new(-390,groundBase(-390,245),245),"PESCA","Povoado pesqueiro")
sign(Vector3.new(-75,groundBase(-75,-455),-455),"FAZENDA","Campo Alto")

-- ETAPA 3: sociedade viva, autonomia dos habitantes, facções, rotinas e fauna.
local npcFolder=folder("Habitantes")
local socialFolder=folder("VidaSocial")
local function point(x,z,offset)
	return Vector3.new(x,groundHeight(x,z)+(offset or 0),z)
end

local function setNpcPath(record)
	if not record or not record.root or not record.root.Parent or not record.goal then return end
	record.pathWaypoints=nil
	record.pathIndex=nil
	record.pathBlocked=true
	local pathObject=PathfindingService:CreatePath({AgentRadius=2,AgentHeight=8,AgentCanJump=false,WaypointSpacing=7})
	local ok=pcall(function() pathObject:ComputeAsync(record.root.Position,record.goal) end)
	if ok and pathObject.Status==Enum.PathStatus.Success then
		local waypoints=pathObject:GetWaypoints()
		if #waypoints>1 then
			record.pathWaypoints=waypoints
			record.pathIndex=2
			record.pathBlocked=false
		end
	end
end
local function insideShift(hour,first,last)
	if first==last then return true end
	if first<last then return hour>=first and hour<last end
	return hour>=first or hour<last
end
local function npcSpeech(record,message,duration)
	if not record or not record.bubble then return end
	record.bubble.Text=message
	record.bubble.Visible=true
	record.bubbleToken=(record.bubbleToken or 0)+1
	local token=record.bubbleToken
	task.delay(duration or 3.5,function()
		if record.bubble and record.bubble.Parent and record.bubbleToken==token then
			record.bubble.Visible=false
		end
	end)
end
local npcDefinitions={
	{name="Capitã Mara",role="Capitã do Porto",kind="captain",faction="Conselho do Porto",personality="firme",coat=Color3.fromRGB(54,83,104),skin=Color3.fromRGB(224,181,145),hair=Color3.fromRGB(72,47,37),pos=point(0,350),home=point(-28,330),work=point(0,375),social=point(0,75),workStart=6,workEnd=19,walkSpeed=4.2,quest="Maré de Problemas",dialog="Os corsários da névoa estão rondando a costa. A vila precisa de ajuda.",rumors={"O vigia do leste viu velas sem bandeira depois do anoitecer.","O estaleiro está atrasado. Há madeira faltando nos armazéns."}},
	{name="Nilo",role="Cartógrafo",kind="map",faction="Guilda dos Cartógrafos",personality="curioso",coat=Color3.fromRGB(76,119,121),skin=Color3.fromRGB(190,143,105),hair=Color3.fromRGB(49,54,50),pos=point(-72,-52),home=point(-95,-32),work=point(-85,-70),social=point(0,75),workStart=8,workEnd=18,walkSpeed=3.4,quest="Pedaços do Mapa",dialog="Meu mapa se partiu durante a tempestade. Encontre os cinco fragmentos perdidos.",rumors={"Há marcas nas pedras da floresta que não aparecem em mapa algum.","Um pescador encontrou madeira entalhada perto da ilha menor."}},
	{name="Dona Bruma",role="Guardiã do Farol",kind="light",faction="Vigias da Costa",personality="reservada",coat=Color3.fromRGB(125,112,83),skin=Color3.fromRGB(211,177,145),hair=Color3.fromRGB(184,185,177),pos=point(550,10),home=point(555,48),work=point(500,-30),social=point(525,45),workStart=17,workEnd=7,walkSpeed=2.8,quest="Luz para os Navegantes",dialog="Três cristais da gruta podem reacender o farol. Traga-os até mim.",rumors={"A luz do farol falha sempre que a maré muda. Não é coincidência."}},
	{name="Tav",role="Ferreiro",kind="smith",faction="Ofício dos Ferreiros",personality="impaciente",coat=Color3.fromRGB(93,87,78),skin=Color3.fromRGB(176,126,91),hair=Color3.fromRGB(54,48,42),pos=point(-82,105),home=point(-103,125),work=point(-82,91),social=point(0,75),workStart=7,workEnd=18,walkSpeed=3.1,dialog="O metal daqui guarda histórias. Um dia vou forjar algo digno de outro mundo.",rumors={"A ferraria precisa de minério melhor. As pedras da encosta leste parecem promissoras."}},
	{name="Luma",role="Pescadora",kind="fisher",faction="Comunidade dos Pescadores",personality="desconfiada",coat=Color3.fromRGB(91,125,136),skin=Color3.fromRGB(224,183,145),hair=Color3.fromRGB(135,83,52),pos=point(83,-75),home=point(105,-95),work=point(95,-55),social=point(83,-75),workStart=4,workEnd=13,walkSpeed=3.8,dialog="Dizem que há uma estrela caída no fundo da lagoa. Eu acredito.",rumors={"Os peixes sumiram da enseada por três manhãs seguidas.","As gaivotas estão evitando o lado norte do porto."}},
	{name="Vigia Orin",role="Sentinela das Ruínas",kind="guard",faction="Vigias da Costa",personality="vigilante",coat=Color3.fromRGB(84,99,87),skin=Color3.fromRGB(173,132,101),hair=Color3.fromRGB(63,57,47),pos=point(50,-315,4.1),home=point(85,-285),work=point(50,-315,4.1),social=point(0,75),workStart=18,workEnd=7,walkSpeed=4.5,dialog="As ruínas não são antigas. Elas são anteriores ao próprio mapa.",rumors={"Não toque nas runas quando estiverem brilhando. Já vi o que acontece."}},
	{name="Iara",role="Comerciante",kind="merchant",faction="Liga dos Mercadores",personality="persuasiva",coat=Color3.fromRGB(146,91,65),skin=Color3.fromRGB(203,155,119),hair=Color3.fromRGB(67,44,36),pos=point(112,265),home=point(145,285),work=point(112,252),social=point(0,75),workStart=8,workEnd=20,walkSpeed=3.5,dialog="Mercadoria boa não espera. Se procura algo raro, pergunte antes que o navio parta.",rumors={"Um capitão está pagando caro por mapas da costa leste."}},
	{name="Bento",role="Taverneiro",kind="innkeeper",faction="Moradores da Vila",personality="sociável",coat=Color3.fromRGB(123,83,58),skin=Color3.fromRGB(211,171,137),hair=Color3.fromRGB(89,62,43),pos=point(78,145),home=point(105,130),work=point(78,137),social=point(0,75),workStart=11,workEnd=2,walkSpeed=3.0,dialog="Sente-se um pouco. Sempre aparece alguém com uma história que vale uma caneca.",rumors={"Ouvi marinheiros discutindo sobre uma embarcação que não aparece no horizonte."}},
	{name="Ciro",role="Mestre Carpinteiro",kind="carpenter",faction="Construtores do Porto",personality="metódico",coat=Color3.fromRGB(118,87,58),skin=Color3.fromRGB(186,137,97),hair=Color3.fromRGB(74,57,43),pos=point(120,475),home=point(150,450),work=point(120,495),social=point(-105,400),workStart=6,workEnd=17,walkSpeed=3.6,dialog="Madeira verde empena. Madeira seca custa tempo. Construir direito é saber esperar.",rumors={"O velho cais range porque algumas estacas foram colocadas antes da última tempestade."}},
	{name="Ada",role="Agricultora",kind="farmer",faction="Comunidade Rural",personality="paciente",coat=Color3.fromRGB(113,135,82),skin=Color3.fromRGB(218,174,136),hair=Color3.fromRGB(158,108,62),pos=point(-75,-455),home=point(-95,-430),work=point(-55,-480),social=point(-75,-455),workStart=5,workEnd=17,walkSpeed=3.0,dialog="A terra não dá nada de graça. Primeiro se prepara o solo, depois se planta.",rumors={"A água do lago está mais fria nesta estação. As hortas sentem a mudança."}},
	{name="Rui",role="Moleiro",kind="miller",faction="Comunidade Rural",personality="bem-humorado",coat=Color3.fromRGB(148,113,76),skin=Color3.fromRGB(190,143,106),hair=Color3.fromRGB(102,78,53),pos=point(175,-445),home=point(205,-420),work=point(175,-465),social=point(175,-445),workStart=6,workEnd=16,walkSpeed=3.2,dialog="O vento trabalha comigo. Quando ele para, eu também paro.",rumors={"O moinho está produzindo menos. Talvez as pás precisem de reparo."}},
	{name="Teca",role="Pescadora do Sul",kind="fisher",faction="Comunidade dos Pescadores",personality="direta",coat=Color3.fromRGB(92,122,133),skin=Color3.fromRGB(173,125,91),hair=Color3.fromRGB(48,42,37),pos=point(-390,245),home=point(-420,285),work=point(-365,220),social=point(-365,260),workStart=4,workEnd=14,walkSpeed=3.8,dialog="O mar muda de humor depressa. Aprendi a não discutir com ele.",rumors={"Há uma corrente forte perto das pedras do sudoeste."}},
	{name="Tomás",role="Estivador",kind="dockworker",faction="Construtores do Porto",personality="falante",coat=Color3.fromRGB(157,112,70),skin=Color3.fromRGB(195,146,103),hair=Color3.fromRGB(62,48,38),pos=point(-110,400),home=point(-140,375),work=point(-105,430),social=point(-110,400),workStart=6,workEnd=18,walkSpeed=4.1,dialog="Caixa pesada, corda molhada e capitão apressado. Todo dia é igual, mas nunca é fácil.",rumors={"Um caixote chegou sem selo. Ninguém no porto admite que seja seu."}},
	{name="Ema",role="Herbalista",kind="herbalist",faction="Erveiros da Floresta",personality="atenta",coat=Color3.fromRGB(88,119,84),skin=Color3.fromRGB(219,181,147),hair=Color3.fromRGB(91,67,51),pos=point(-265,-205),home=point(-290,-180),work=point(-240,-225),social=point(-265,-205),workStart=7,workEnd=17,walkSpeed=2.7,dialog="Folhas diferentes servem para coisas diferentes. Não colha o que não conhece.",rumors={"Vi pegadas pequenas perto da gruta. Não eram de gente."}},
	{name="Soren",role="Instrutor do Dojo",kind="dojo",faction="Escola da Maré Serena",personality="disciplinado",coat=Color3.fromRGB(76,92,79),skin=Color3.fromRGB(202,157,119),hair=Color3.fromRGB(48,43,39),pos=point(174,190),home=point(205,215),work=point(174,215),social=point(0,75),workStart=6,workEnd=19,walkSpeed=3.3,dialog="Força sem controle é apenas ruído. Treine primeiro a atenção.",rumors={"Os guardiões das ruínas usam uma postura que não pertence a nenhuma escola conhecida."}},
	{name="Lia",role="Mensageira",kind="courier",faction="Moradores da Vila",personality="curiosa",coat=Color3.fromRGB(171,119,82),skin=Color3.fromRGB(229,188,151),hair=Color3.fromRGB(120,78,53),pos=point(12,190),home=point(35,215),work=point(-25,145),social=point(0,75),workStart=7,workEnd=20,walkSpeed=5.2,dialog="Levo recados entre os bairros. Às vezes a mensagem muda antes de chegar.",rumors={"A Capitania recebeu uma carta sem remetente ontem à noite."}},
	{name="Davi",role="Tratador de Animais",kind="rancher",faction="Comunidade Rural",personality="cuidadoso",coat=Color3.fromRGB(127,111,77),skin=Color3.fromRGB(194,146,108),hair=Color3.fromRGB(85,65,46),pos=point(45,-470),home=point(20,-440),work=point(70,-500),social=point(45,-470),workStart=5,workEnd=18,walkSpeed=3.1,dialog="Animal não é ferramenta. Se aprende a observar, ele mostra do que precisa.",rumors={"As ovelhas ficam inquietas quando os corsários se aproximam."}},
	{name="Mina",role="Aprendiz da Ferraria",kind="apprentice",faction="Ofício dos Ferreiros",personality="ambiciosa",coat=Color3.fromRGB(139,104,76),skin=Color3.fromRGB(222,177,141),hair=Color3.fromRGB(93,56,43),pos=point(-105,78),home=point(-125,95),work=point(-65,95),social=point(0,75),workStart=8,workEnd=18,walkSpeed=3.4,dialog="Tav diz que tenho pressa demais. Um dia vou provar que consigo forjar minha própria lâmina.",rumors={"O ferreiro guarda um molde antigo que não deixa ninguém tocar."}},
	{name="Baltasar",role="Vigia do Porto",kind="guard",faction="Vigias da Costa",personality="observador",coat=Color3.fromRGB(75,91,87),skin=Color3.fromRGB(184,139,104),hair=Color3.fromRGB(70,57,45),pos=point(235,85),home=point(255,110),work=point(205,105),social=point(0,75),workStart=14,workEnd=2,walkSpeed=4.0,dialog="Não existe porto seguro sem alguém prestando atenção.",rumors={"Dois barcos saíram sem registrar destino. Isso não é normal."}},
	{name="Noa",role="Coletora de Conchas",kind="shellkeeper",faction="Comunidade dos Pescadores",personality="tímida",coat=Color3.fromRGB(139,151,145),skin=Color3.fromRGB(224,185,149),hair=Color3.fromRGB(91,65,53),pos=point(-440,315),home=point(-460,330),work=point(-425,350),social=point(-365,260),workStart=7,workEnd=16,walkSpeed=2.9,dialog="Cada concha guarda o desenho de uma maré. Algumas vêm de lugares que ninguém conhece.",rumors={"Encontrei uma concha negra na praia. A água ao redor estava morna, mesmo de madrugada."}}
}
local npcRecords={}
local factionNames={"Conselho do Porto","Guilda dos Cartógrafos","Vigias da Costa","Ofício dos Ferreiros","Comunidade dos Pescadores","Liga dos Mercadores","Comunidade Rural","Construtores do Porto","Escola da Maré Serena","Erveiros da Floresta","Moradores da Vila"}
local function createVillager(def,index)
	local model=folder(def.name,npcFolder)
	model:SetAttribute("NPCName",def.name)
	model:SetAttribute("Role",def.role)
	model:SetAttribute("Faction",def.faction)
	model:SetAttribute("Personality",def.personality)
	model:SetAttribute("HomeRegion",def.homeRegion or def.faction)
	model:SetAttribute("Autonomous",true)
	model:SetAttribute("KnowledgeScope","Local")
	local x,y,z=def.pos.X,def.pos.Y,def.pos.Z
	local root=block(model,"HumanoidRootPart",Vector3.new(x,y+4,z),Vector3.new(2,2,1),Color3.new(1,1,1),Enum.Material.SmoothPlastic,nil,{transparency=1,canCollide=false,canTouch=false,canQuery=false})
	model.PrimaryPart=root
	for side=-1,1,2 do
		block(model,"Perna",Vector3.new(x+side*0.62,y+1.5,z),Vector3.new(0.95,3,1.15),Color3.fromRGB(63,69,70),Enum.Material.Fabric)
	end
	block(model,"Torso",Vector3.new(x,y+5,z),Vector3.new(3.2,4,1.7),def.coat,Enum.Material.Fabric)
	block(model,"Cabeca",Vector3.new(x,y+8,z),Vector3.new(2.5,2.5,2.3),def.skin,Enum.Material.SmoothPlastic)
	ball(model,"Cabelo",Vector3.new(x,y+9.15,z-0.12),Vector3.new(2.65,1.2,2.45),def.hair,Enum.Material.SmoothPlastic)
	for side=-1,1,2 do
		block(model,"Braco",Vector3.new(x+side*2.1,y+5,z),Vector3.new(1,3.8,1.1),def.coat,Enum.Material.Fabric,CFrame.Angles(0,0,math.rad(side*8)))
		ball(model,"Mao",Vector3.new(x+side*2.1,y+2.9,z),Vector3.new(0.9,0.9,0.9),def.skin,Enum.Material.SmoothPlastic)
	end
	block(model,"Cinto",Vector3.new(x,y+3.65,z+0.92),Vector3.new(2.8,0.45,0.25),Color3.fromRGB(86,61,42),Enum.Material.Leather)
	if def.kind=="captain" then
		block(model,"Chapeu",Vector3.new(x,y+10.1,z),Vector3.new(3.6,0.55,2.8),Color3.fromRGB(43,54,68),Enum.Material.Fabric)
		block(model,"Emblema",Vector3.new(x,y+10.42,z+0.2),Vector3.new(0.8,0.18,0.4),Color3.fromRGB(220,183,91),Enum.Material.Metal)
	elseif def.kind=="smith" or def.kind=="apprentice" then
		block(model,"Avental",Vector3.new(x,y+4.8,z+0.9),Vector3.new(2.2,3.2,0.25),Color3.fromRGB(68,65,59),Enum.Material.Fabric)
	elseif def.kind=="guard" then
		block(model,"Elmo",Vector3.new(x,y+9.5,z),Vector3.new(2.8,1.1,2.5),Color3.fromRGB(104,117,108),Enum.Material.Metal)
	elseif def.kind=="farmer" or def.kind=="rancher" then
		block(model,"Chapeu de campo",Vector3.new(x,y+10,z),Vector3.new(3.7,0.5,3.7),Color3.fromRGB(155,124,76),Enum.Material.Fabric)
	elseif def.kind=="fisher" then
		block(model,"Touca de pescador",Vector3.new(x,y+9.8,z),Vector3.new(3.1,0.65,2.8),Color3.fromRGB(75,105,115),Enum.Material.Fabric)
	elseif def.kind=="herbalist" then
		block(model,"Bolsa de ervas",Vector3.new(x+2,y+4,z),Vector3.new(1.3,2,1.3),Color3.fromRGB(86,112,70),Enum.Material.Fabric)
	elseif def.kind=="dojo" then
		block(model,"Faixa do dojo",Vector3.new(x,y+3.8,z+0.95),Vector3.new(3.3,0.45,0.3),Color3.fromRGB(196,183,143),Enum.Material.Fabric)
	elseif def.kind=="courier" then
		block(model,"Mochila de mensageiro",Vector3.new(x,y+5,z-1.1),Vector3.new(2.1,2.6,0.8),Color3.fromRGB(128,84,48),Enum.Material.Leather)
	end
	for _,piece in ipairs(model:GetDescendants()) do
		if piece:IsA("BasePart") then piece.CanCollide=false piece.CanTouch=false end
	end
	local billboard=Instance.new("BillboardGui")
	billboard.Name="Nome"
	billboard.Size=UDim2.fromOffset(190,58)
	billboard.StudsOffset=Vector3.new(0,11.5,0)
	billboard.AlwaysOnTop=true
	billboard.MaxDistance=85
	billboard.Parent=root
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Text=def.name.."\n"..def.role.."\nAguardando"
	label.TextColor3=Color3.fromRGB(255,241,208)
	label.TextStrokeTransparency=0.3
	label.TextScaled=true
	label.Font=Enum.Font.GothamBold
	label.Parent=billboard
	local bubbleGui=Instance.new("BillboardGui")
	bubbleGui.Name="FalaSocial"
	bubbleGui.Size=UDim2.fromOffset(220,54)
	bubbleGui.StudsOffset=Vector3.new(0,14,0)
	bubbleGui.MaxDistance=48
	bubbleGui.AlwaysOnTop=true
	bubbleGui.Enabled=true
	bubbleGui.Parent=root
	local bubble=Instance.new("TextLabel")
	bubble.Size=UDim2.fromScale(1,1)
	bubble.BackgroundColor3=Color3.fromRGB(30,40,39)
	bubble.BackgroundTransparency=0.12
	bubble.TextColor3=Color3.fromRGB(250,239,211)
	bubble.TextStrokeTransparency=1
	bubble.TextScaled=true
	bubble.Visible=false
	bubble.TextWrapped=true
	bubble.Font=Enum.Font.Gotham
	bubble.Parent=bubbleGui
	local bubbleCorner=Instance.new("UICorner")
	bubbleCorner.CornerRadius=UDim.new(0,9)
	bubbleCorner.Parent=bubble
	local prompt=addPrompt(root,"Conversar",def.name,13,0.15)
	local limbs={}
	for _,piece in ipairs(model:GetChildren()) do
		if piece:IsA("BasePart") and (piece.Name=="Braco" or piece.Name=="Perna") then
			table.insert(limbs,{part=piece,offset=root.CFrame:ToObjectSpace(piece.CFrame),phase=#limbs*math.pi})
		end
	end
	local record={model=model,root=root,def=def,label=label,bubble=bubbleGui and bubble,goal=def.pos+Vector3.new(0,4,0),state="idle",nextDecision=os.clock()+rng:NextNumber(2,8),bubbleToken=0,lastTalk={},lastSocial=0,limbs=limbs}
	npcRecords[#npcRecords+1]=record
	model:SetAttribute("DailyState","idle")
	model:SetAttribute("RelationshipSystem",true)
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("ProfileReady") ~= true then return end
		local now=os.clock()
		if now-(record.lastTalk[player.UserId] or 0)<5 then return end
		record.lastTalk[player.UserId]=now
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if not event then return end
		local relationKey="NPCRelation_"..tostring(index)
		local relation=math.clamp(player:GetAttribute(relationKey) or 0,0,100)
		player:SetAttribute(relationKey,math.min(100,relation+1))
		local qid=def.kind=="captain" and "captain" or (def.kind=="map" and "map" or (def.kind=="light" and "light" or nil))
		if qid then
			local state=player:GetAttribute("IslandQuest_"..qid.."_State") or "NONE"
			local progress=player:GetAttribute("IslandQuest_"..qid.."_Progress") or 0
			local goal=qid=="captain" and 3 or (qid=="map" and 5 or 3)
			if state=="NONE" then
				player:SetAttribute("IslandQuest_"..qid.."_State","ACTIVE")
				player:SetAttribute("IslandQuest_"..qid.."_Progress",0)
				npcSpeech(record,"Não posso cuidar disso sozinho.",4)
				event:FireClient(player,def.dialog,"MISSÃO: "..def.quest,"0 / "..goal)
			elseif state=="ACTIVE" and progress>=goal then
				local rewards={captain={gold=90,xp=55},map={gold=110,xp=65},light={gold=140,xp=85}}
				local reward=rewards[qid]
				player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+reward.gold)
				grantIslandXP(player,reward.xp)
				player:SetAttribute("IslandQuest_"..qid.."_State","DONE")
				player:SetAttribute("FactionRep_"..string.gsub(def.faction," ","_"),(player:GetAttribute("FactionRep_"..string.gsub(def.faction," ","_")) or 0)+5)
				event:FireClient(player,"Missão concluída. A ilha ficou um pouco mais segura graças a você.","MISSÃO CONCLUÍDA","+"..reward.gold.." moedas  |  +"..reward.xp.." XP")
			elseif state=="ACTIVE" then
				event:FireClient(player,def.dialog,"MISSÃO: "..def.quest,tostring(progress).." / "..goal)
			else
				event:FireClient(player,"Você já ajudou nesta tarefa. Há outros habitantes precisando de ajuda.",def.quest,"Concluída")
			end
		else
			local hour=Lighting.ClockTime
			local response
			if hour<6 or hour>=22 then
				response=def.name..": " .. (def.personality=="vigilante" and "A noite exige atenção. Fale baixo." or "Amanhã conversamos melhor. Preciso descansar.")
			elseif relation>=8 then
				response=({["sociável"]="É bom ver um rosto conhecido por aqui.",["reservada"]="Acho que já posso confiar um pouco mais em você.",["impaciente"]="Tenho trabalho, mas vou ouvir. O que aconteceu?",["curioso"]="Encontrei outra coisa interessante desde nossa última conversa."})[def.personality] or "Você tem sido uma presença constante por aqui."
			elseif def.rumors and #def.rumors>0 then
				response=def.rumors[rng:NextInteger(1,#def.rumors)]
			else
				response=def.dialog
			end
			npcSpeech(record,response,5)
			event:FireClient(player,response,def.role,def.faction.."  |  Relação: "..tostring(math.min(100,relation+1)))
		end
	end)
	return record
end
for i,def in ipairs(npcDefinitions) do createVillager(def,i) end

-- Rotinas diárias: trabalho, convívio, descanso e deslocamentos locais independentes.
local function chooseNpcGoal(record,hour)
	local def=record.def
	local work=insideShift(hour,def.workStart or 8,def.workEnd or 18)
	local state
	local points
	if work then
		state="working"
		points=def.workPoints or {def.work}
	elseif hour>=18 and hour<22 then
		state="socializing"
		points=def.socialPoints or {def.social}
	else
		state="resting"
		points=def.homePoints or {def.home}
	end
	if def.kind=="guard" and insideShift(hour,def.workStart,def.workEnd) then state="patrolling" end
	local target=points[rng:NextInteger(1,#points)] or def.pos
	local wander=Vector3.new(rng:NextNumber(-7,7),0,rng:NextNumber(-7,7))
	record.goal=target+wander+Vector3.new(0,4,0)
	setNpcPath(record)
	record.state=state
	record.model:SetAttribute("DailyState",state)
	record.model:SetAttribute("CurrentTask",state=="working" and def.role or (state=="resting" and "Descansando" or (state=="patrolling" and "Patrulhando" or "Convivendo")))
	if record.label then record.label.Text=def.name.."\n"..def.role.."\n"..record.model:GetAttribute("CurrentTask") end
	record.nextDecision=os.clock()+rng:NextNumber(28,58)
end
local function nearestIslandThreat(position,maxDistance)
	local enemies=island:FindFirstChild("Inimigos")
	if not enemies then return nil,nil end
	local nearest,distance
	for _,enemy in ipairs(enemies:GetChildren()) do
		local humanoid=enemy:FindFirstChildOfClass("Humanoid")
		local root=enemy:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health>0 and root then
			local d=(root.Position-position).Magnitude
			if d<maxDistance and (not distance or d<distance) then nearest,distance=enemy,d end
		end
	end
	return nearest,distance
end
local routineClock=0
task.spawn(function()
	while island.Parent do
		local now=os.clock()
		local hour=Lighting.ClockTime
		for _,record in ipairs(npcRecords) do
			if record.model.Parent and record.root.Parent then
				if now>=(record.nextThreatCheck or 0) then
					record.nextThreatCheck=now+3.5
					local threat,distance=nearestIslandThreat(record.root.Position,record.def.kind=="guard" and 78 or 48)
					if threat and now-(record.lastThreat or 0)>18 then
						record.lastThreat=now
						local threatRoot=threat:FindFirstChild("HumanoidRootPart")
						if record.def.kind=="guard" and threatRoot then
							local away=record.root.Position-threatRoot.Position
							if away.Magnitude<0.1 then away=Vector3.new(1,0,0) end
							local intercept=threatRoot.Position+away.Unit*16
							record.goal=Vector3.new(intercept.X,groundHeight(intercept.X,intercept.Z)+4,intercept.Z)
							setNpcPath(record)
							record.state="responding"
							record.model:SetAttribute("DailyState","responding")
							record.model:SetAttribute("CurrentTask","Respondendo a uma ameaça")
							if record.label then record.label.Text=record.def.name.."\\n"..record.def.role.."\\nRespondendo a uma ameaça" end
							npcSpeech(record,"Corsários! Fiquem alertas!",4)
						else
							local shelter=record.def.home
							record.goal=shelter+Vector3.new(0,4,0)
							setNpcPath(record)
							record.state="seeking_shelter"
							record.model:SetAttribute("DailyState","seeking_shelter")
							record.model:SetAttribute("CurrentTask","Procurando abrigo")
							if record.label then record.label.Text=record.def.name.."\\n"..record.def.role.."\\nProcurando abrigo" end
							npcSpeech(record,"Há perigo por perto. Vou me abrigar!",3)
						end
						record.nextDecision=now+14
					end
				end
				if now>=record.nextDecision then chooseNpcGoal(record,hour) end
				local current=record.root.Position
				local target=record.pathBlocked and current or record.goal
				if not record.pathBlocked and record.pathWaypoints and record.pathIndex then
					local waypoint=record.pathWaypoints[record.pathIndex]
					if waypoint then
						target=waypoint.Position+Vector3.new(0,4,0)
						if (target-current).Magnitude<3 then
							record.pathIndex+=1
							waypoint=record.pathWaypoints[record.pathIndex]
							target=waypoint and (waypoint.Position+Vector3.new(0,4,0)) or record.goal
						end
					end
				end
				local delta=target-current
				local distance=delta.Magnitude
				if distance>1.5 then
					local step=math.min(distance,(record.def.walkSpeed or 3.2)*0.25)
					local nextPosition=current+delta.Unit*step
					local yaw=math.atan2(delta.X,delta.Z)
					record.model:PivotTo(CFrame.new(nextPosition)*CFrame.Angles(0,yaw,0))
					record.model:SetAttribute("Moving",true)
				else
					record.model:SetAttribute("Moving",false)
				end
				local gait=distance>1.5 and math.sin(now*7) or 0
				for _,limb in ipairs(record.limbs) do
					local swing=gait~=0 and math.sin(now*7+limb.phase)*0.38 or 0
					limb.part.CFrame=record.root.CFrame*limb.offset*CFrame.Angles(swing,0,0)
				end
				if record.state=="socializing" and now-record.lastSocial>24 and rng:NextNumber()<0.025 then
					record.lastSocial=now
					local phrase=({ "O mercado está movimentado hoje.","Você ouviu as notícias do porto?","A maré vai virar antes do anoitecer."})[rng:NextInteger(1,3)]
					npcSpeech(record,phrase,3)
				end
			end
		end
		if now-routineClock>8 then
			routineClock=now
			for i=1,#npcRecords do
				for j=i+1,#npcRecords do
					local a,b=npcRecords[i],npcRecords[j]
					if a.state=="socializing" and b.state=="socializing" and (a.root.Position-b.root.Position).Magnitude<15 and now-math.max(a.lastSocial,b.lastSocial)>30 then
						a.lastSocial,b.lastSocial=now,now
						npcSpeech(a,"Você viu quem chegou à ilha?",3)
						npcSpeech(b,"Vi. A vila sempre tem novidades.",3)
					end
				end
			end
		end
		task.wait(0.25)
	end
end)

-- Ciclo de 24 horas do mundo: um dia completo dura 48 minutos reais.
local dayStart=os.clock()
local initialHour=Lighting.ClockTime
task.spawn(function()
	while island.Parent do
		local elapsed=(os.clock()-dayStart)/120
		local hour=(initialHour+elapsed)%24
		Lighting.ClockTime=hour
		Lighting.Brightness=1.25+1.05*math.max(0,math.sin((hour-6)/12*math.pi))
		Lighting.Ambient=(hour<6 or hour>=19) and Color3.fromRGB(68,79,94) or Color3.fromRGB(112,128,139)
		Lighting.OutdoorAmbient=(hour<6 or hour>=19) and Color3.fromRGB(91,104,119) or Color3.fromRGB(145,164,174)
		task.wait(5)
	end
end)

-- Relações sociais e facções: reputação individual por jogador e vínculos por habitante.
for _,faction in ipairs(factionNames) do
	local key="FactionRep_"..string.gsub(faction," ","_")
	for _,player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute(key)==nil then player:SetAttribute(key,0) end
	end
	Players.PlayerAdded:Connect(function(player) if player:GetAttribute(key)==nil then player:SetAttribute(key,0) end end)
end

-- Fauna regional: animais com habitats, rotinas de busca de alimento, descanso e fuga.
local faunaFolder=folder("Fauna")
local animalRecords={}
local function animalPiece(model,name,pos,size,color,material,shape)
	if shape=="ball" then return ball(model,name,pos,size,color,material,{canCollide=false,canTouch=false,canQuery=false}) end
	return block(model,name,pos,size,color,material,nil,{canCollide=false,canTouch=false,canQuery=false})
end
local function setAnimalPath(animal)
	if animal.behavior=="fly" or animal.behavior=="swim" then animal.pathWaypoints=nil animal.pathIndex=nil animal.pathBlocked=false return end
	animal.pathBlocked=true
	local pathObject=PathfindingService:CreatePath({AgentRadius=1.5,AgentHeight=5,AgentCanJump=false,WaypointSpacing=5})
	local ok=pcall(function() pathObject:ComputeAsync(animal.root.Position,animal.goal) end)
	if ok and pathObject.Status==Enum.PathStatus.Success then
		local waypoints=pathObject:GetWaypoints()
		if #waypoints>1 then animal.pathWaypoints=waypoints animal.pathIndex=2 animal.pathBlocked=false return end
	end
	animal.pathWaypoints=nil
	animal.pathIndex=nil
end

local function createAnimal(species,x,z,scale,habitat,behavior)
	scale=scale or 1
	local y=habitat and habitat.y or groundHeight(x,z)
	local rootPosition=Vector3.new(x,y+3*scale,z)
	local model=folder(species.."_"..tostring(#animalRecords+1),faunaFolder)
	model:SetAttribute("Species",species)
	model:SetAttribute("Wildlife",true)
	model:SetAttribute("Behavior",behavior or "wander")
	local root=block(model,"AnimalRoot",rootPosition,Vector3.new(1,1,1),Color3.new(1,1,1),Enum.Material.SmoothPlastic,nil,{transparency=1,canCollide=false,canTouch=false,canQuery=false})
	model.PrimaryPart=root
	local fur=Color3.fromRGB(151,126,91)
	if species=="Galinha" then
		fur=Color3.fromRGB(190,155,105)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(3.4,2.5,3.1)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,1.7,-1.4)*scale,Vector3.new(1.45,1.45,1.45)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Crista",rootPosition+Vector3.new(0,2.55,-1.45)*scale,Vector3.new(0.65,0.8,0.65)*scale,Color3.fromRGB(174,55,47),Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Bico",rootPosition+Vector3.new(0,1.55,-2.2)*scale,Vector3.new(0.55,0.45,0.8)*scale,Color3.fromRGB(225,175,67),Enum.Material.SmoothPlastic)
		for side=-1,1,2 do animalPiece(model,"Perna",rootPosition+Vector3.new(side*0.65,-1.35,0.2)*scale,Vector3.new(0.35,2.5,0.35)*scale,Color3.fromRGB(202,145,67),Enum.Material.SmoothPlastic) end
	elseif species=="Ovelha" then
		fur=Color3.fromRGB(220,211,185)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(5,3.5,4.5)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		for i=1,5 do animalPiece(model,"Lã",rootPosition+Vector3.new((i-3)*0.7,1.2,0.4)*scale,Vector3.new(2,2,2)*scale,Color3.fromRGB(237,228,204),Enum.Material.SmoothPlastic,"ball") end
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,0.7,-2.5)*scale,Vector3.new(2,2,2)*scale,Color3.fromRGB(105,87,74),Enum.Material.SmoothPlastic,"ball")
		for side=-1,1,2 do animalPiece(model,"Perna",rootPosition+Vector3.new(side*1.35,-1.8,1.2)*scale,Vector3.new(0.6,2.5,0.6)*scale,Color3.fromRGB(104,85,72),Enum.Material.SmoothPlastic) end
	elseif species=="Cervo" then
		fur=Color3.fromRGB(139,96,61)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(5,3,7)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Pescoço",rootPosition+Vector3.new(0,2,-2.5)*scale,Vector3.new(2,3.8,2)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,3.6,-3.3)*scale,Vector3.new(2,2,2.3)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		for side=-1,1,2 do
			animalPiece(model,"Galho da galhada",rootPosition+Vector3.new(side*0.9,5,-3.2)*scale,Vector3.new(0.35,2.7,0.35)*scale,Color3.fromRGB(100,75,51),Enum.Material.Wood)
			animalPiece(model,"Perna",rootPosition+Vector3.new(side*1.3,-1.8,1.5)*scale,Vector3.new(0.65,3.3,0.65)*scale,fur,Enum.Material.SmoothPlastic)
		end
	elseif species=="Coelho" then
		fur=Color3.fromRGB(157,145,129)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(2.8,2.1,3.5)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,1.1,-1.4)*scale,Vector3.new(1.9,1.8,1.8)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		for side=-1,1,2 do
			animalPiece(model,"Orelha",rootPosition+Vector3.new(side*0.55,2.6,-1.5)*scale,Vector3.new(0.55,2.5,0.5)*scale,fur,Enum.Material.SmoothPlastic,"ball")
			animalPiece(model,"Perna",rootPosition+Vector3.new(side*0.75,-1.25,0.8)*scale,Vector3.new(0.45,2,0.45)*scale,fur,Enum.Material.SmoothPlastic)
		end
	elseif species=="Cachorro" or species=="Gato" then
		fur=species=="Cachorro" and Color3.fromRGB(151,113,77) or Color3.fromRGB(105,103,99)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(3.2,2.3,5)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,1.2,-2.1)*scale,Vector3.new(2.1,2,2)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cauda",rootPosition+Vector3.new(0,1,2.8)*scale,Vector3.new(0.8,2.4,0.8)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		for side=-1,1,2 do for _,zoff in ipairs({-1.3,1.5}) do animalPiece(model,"Perna",rootPosition+Vector3.new(side*1,-1.3,zoff)*scale,Vector3.new(0.55,2.2,0.55)*scale,fur,Enum.Material.SmoothPlastic) end end
	elseif species=="Gaivota" then
		fur=Color3.fromRGB(225,225,212)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(2.2,1.4,3.4)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cabeça",rootPosition+Vector3.new(0,0.5,-1.6)*scale,Vector3.new(1.25,1.2,1.2)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Asa esquerda",rootPosition+Vector3.new(-2.1,0.2,0)*scale,Vector3.new(3.6,0.35,1.8)*scale,fur,Enum.Material.SmoothPlastic)
		animalPiece(model,"Asa direita",rootPosition+Vector3.new(2.1,0.2,0)*scale,Vector3.new(3.6,0.35,1.8)*scale,fur,Enum.Material.SmoothPlastic)
	elseif species=="Peixe" then
		fur=Color3.fromRGB(91,158,173)
		animalPiece(model,"Corpo",rootPosition,Vector3.new(3.8,1.8,1.7)*scale,fur,Enum.Material.SmoothPlastic,"ball")
		animalPiece(model,"Cauda",rootPosition+Vector3.new(0,0,1.9)*scale,Vector3.new(1.7,0.25,1.8)*scale,Color3.fromRGB(210,167,93),Enum.Material.SmoothPlastic)
	end
	local movableParts={}
	for _,piece in ipairs(model:GetChildren()) do
		if piece:IsA("BasePart") and (piece.Name=="Perna" or piece.Name=="Asa esquerda" or piece.Name=="Asa direita" or piece.Name=="Cauda") then
			table.insert(movableParts,{part=piece,offset=root.CFrame:ToObjectSpace(piece.CFrame),name=piece.Name,phase=#movableParts*math.pi})
		end
	end
	local record={model=model,root=root,species=species,scale=scale,habitat=habitat or {x=x,z=z,radius=35},behavior=behavior or "wander",goal=rootPosition,lastDecision=os.clock()+rng:NextNumber(1,8),speed=species=="Cervo" and 7 or (species=="Gaivota" and 5 or 2.2),movableParts=movableParts}
	animalRecords[#animalRecords+1]=record
	return record
end

-- Fazenda e pastagens.
for i=1,8 do
	createAnimal("Galinha",-35+(i%4)*13,-490+math.floor((i-1)/4)*17,rng:NextNumber(0.8,1.05),{x=-35,z=-490,radius=44},"graze")
end
for i=1,4 do createAnimal("Ovelha",20+(i%2)*15,-520+math.floor(i/3)*20,1,{x=35,z=-515,radius=42},"graze") end
-- Floresta e clareiras.
for i=1,3 do createAnimal("Cervo",-350+i*35,-255+i*28,1,{x=-300,z=-250,radius=105},"flee") end
for i=1,5 do createAnimal("Coelho",-250+(i%3)*22,-300+math.floor(i/3)*25,0.8,{x=-250,z=-285,radius=65},"flee") end
-- Animais domésticos da vila e do povoado pesqueiro.
createAnimal("Cachorro",35,105,1,{x=25,z=125,radius=65},"friendly")
createAnimal("Cachorro",-405,275,0.95,{x=-400,z=260,radius=50},"friendly")
createAnimal("Gato",105,130,0.85,{x=90,z=125,radius=45},"wander")
createAnimal("Gato",-95,125,0.85,{x=-85,z=115,radius=42},"wander")
-- Gaivotas costeiras e cardumes no lago.
for i=1,5 do createAnimal("Gaivota",-70+i*28,535+i*13,0.9,{x=0,z=555,y=35,radius=150},"fly") end
for i=1,6 do createAnimal("Peixe",285+(i%3)*17,-300+math.floor(i/3)*18,0.8,{x=315,z=-300,y=groundHeight(315,-300)+22,radius=45},"swim") end

local function nearestPlayer(position,maxDistance)
	local nearest,distance
	for _,player in ipairs(Players:GetPlayers()) do
		local character=player.Character
		local humanoid=character and character:FindFirstChildOfClass("Humanoid")
		local root=character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health>0 then
			local d=(root.Position-position).Magnitude
			if d<maxDistance and (not distance or d<distance) then nearest,distance=player,d end
		end
	end
	return nearest,distance
end
task.spawn(function()
	while island.Parent do
		local now=os.clock()
		for _,animal in ipairs(animalRecords) do
			if animal.model.Parent and animal.root.Parent then
				if now>=animal.lastDecision then
					local current=animal.root.Position
					local player,distance=nearestPlayer(current,animal.behavior=="friendly" and 22 or 17)
					if player and distance and (animal.behavior=="flee" or animal.species=="Galinha" or animal.species=="Ovelha") then
						local away=current-player.Character.HumanoidRootPart.Position
						if away.Magnitude<0.1 then away=Vector3.new(1,0,0) end
						local target=current+away.Unit*rng:NextNumber(12,24)
						local h=animal.behavior=="fly" and animal.habitat.y or groundHeight(target.X,target.Z)
						animal.goal=Vector3.new(target.X,h+3*animal.scale,target.Z)
						setAnimalPath(animal)
						animal.model:SetAttribute("Behavior","flee")
						animal.lastDecision=now+2
					elseif player and animal.behavior=="friendly" then
						local target=player.Character.HumanoidRootPart.Position
						local h=groundHeight(target.X,target.Z)
						animal.goal=Vector3.new(target.X+rng:NextNumber(-4,4),h+3*animal.scale,target.Z+rng:NextNumber(-4,4))
						setAnimalPath(animal)
						animal.model:SetAttribute("Behavior","approach")
						animal.lastDecision=now+5
					else
						local angle=rng:NextNumber(0,math.pi*2)
						local radius=math.sqrt(rng:NextNumber(0,1))*animal.habitat.radius
						local tx=animal.habitat.x+math.cos(angle)*radius
						local tz=animal.habitat.z+math.sin(angle)*radius
						local ty=animal.habitat.y or groundHeight(tx,tz)
						if animal.behavior=="fly" then ty=animal.habitat.y+rng:NextNumber(-7,8)
						elseif animal.behavior=="swim" then ty=animal.habitat.y+rng:NextNumber(-5,5)
						else ty=groundHeight(tx,tz) end
						animal.goal=Vector3.new(tx,ty+3*animal.scale,tz)
						setAnimalPath(animal)
						animal.model:SetAttribute("Behavior",animal.behavior=="graze" and "grazing" or animal.behavior)
						animal.lastDecision=now+rng:NextNumber(5,13)
					end
				end
				local current=animal.root.Position
				local target=animal.pathBlocked and current or animal.goal
				if not animal.pathBlocked and animal.pathWaypoints and animal.pathIndex then
					local waypoint=animal.pathWaypoints[animal.pathIndex]
					if waypoint then
						target=waypoint.Position+Vector3.new(0,3*animal.scale,0)
						if (target-current).Magnitude<2.5 then
							animal.pathIndex+=1
							waypoint=animal.pathWaypoints[animal.pathIndex]
							target=waypoint and (waypoint.Position+Vector3.new(0,3*animal.scale,0)) or animal.goal
						end
					end
				end
				local delta=target-current
				if delta.Magnitude>1 then
					local step=math.min(delta.Magnitude,animal.speed*0.25)
					local nextPosition=current+delta.Unit*step
					local yaw=math.atan2(delta.X,delta.Z)
					animal.model:PivotTo(CFrame.new(nextPosition)*CFrame.Angles(0,yaw,0))
				end
				local moving=delta.Magnitude>1
				for _,joint in ipairs(animal.movableParts) do
					local phase=now*9+joint.phase
					local rotation
					if joint.name=="Asa esquerda" then rotation=CFrame.Angles(0,0,math.sin(phase)*0.65)
					elseif joint.name=="Asa direita" then rotation=CFrame.Angles(0,0,-math.sin(phase)*0.65)
					elseif joint.name=="Cauda" then rotation=CFrame.Angles(0,math.sin(phase)*0.28,0)
					else rotation=CFrame.Angles(moving and math.sin(phase)*0.42 or 0,0,0) end
					joint.part.CFrame=animal.root.CFrame*joint.offset*rotation
				end
			end
		end
		task.wait(0.25)
	end
end)

-- Fragmentos de mapa espalhados em locais de exploração.
local fragments = folder("FragmentosDoMapa")
local fragmentPositions = {
	Vector3.new(-220,groundHeight(-220,-120)+1,-120),
	Vector3.new(210,groundHeight(210,245)+1,245),
	Vector3.new(-350,groundHeight(-350,75)+1,75),
	Vector3.new(250,groundHeight(250,-260)+1,-260),
	Vector3.new(0,groundHeight(0,-365)+1,-365)
}
for i,pos in ipairs(fragmentPositions) do
	local fragment = ball(fragments,"Fragmento "..i,pos+Vector3.new(0,2,0),Vector3.new(2.4,0.6,3.4),Color3.fromRGB(232,205,135),Enum.Material.Neon)
	fragment.CFrame *= CFrame.Angles(math.rad(18),math.rad(i*27),math.rad(7))
	addLight(fragment,Color3.fromRGB(255,211,125),0.7,11)
	local prompt = addPrompt(fragment,"Recolher","Fragmento de mapa",10,0.25)
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("ProfileReady") ~= true then return end
		if (player:GetAttribute("IslandQuest_map_State") or "NONE")~="ACTIVE" then return end
		local count=player:GetAttribute("IslandQuest_map_Progress") or 0
		local fragmentClaim="IslandQuest_map_Fragment_"..i
		if player:GetAttribute(fragmentClaim) then return end
		player:SetAttribute(fragmentClaim,true)
		count += 1
		player:SetAttribute("IslandQuest_map_Progress",count)
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"Você encontrou um fragmento do mapa antigo.","PEDAÇOS DO MAPA",count.." / 5") end
	end)
end

-- Cristais da gruta necessários para reacender o farol.
local crystalQuestPositions = {
	Vector3.new(-330,cy+4.5,-215),
	Vector3.new(-300,cy+4.5,-205),
	Vector3.new(-315,cy+4.5,-185)
}
for i,pos in ipairs(crystalQuestPositions) do
	local crystal=ball(cave,"Cristal de energia "..i,pos,Vector3.new(3.2,5,3.2),Color3.fromRGB(112,223,236),Enum.Material.Neon)
	addLight(crystal,Color3.fromRGB(99,217,235),1,15)
	local prompt=addPrompt(crystal,"Absorver","Cristal da maré",9,0.4)
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("ProfileReady") ~= true then return end
		if (player:GetAttribute("IslandQuest_light_State") or "NONE")~="ACTIVE" then return end
		local crystalClaim="IslandQuest_light_Crystal_"..i
		if player:GetAttribute(crystalClaim) then return end
		player:SetAttribute(crystalClaim,true)
		local count=(player:GetAttribute("IslandQuest_light_Progress") or 0)+1
		player:SetAttribute("IslandQuest_light_Progress",count)
		local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
		if event then event:FireClient(player,"O cristal pulsa em sua mão e se apaga na gruta.","LUZ PARA OS NAVEGANTES",count.." / 3") end
	end)
end

-- Easter egg: patinho dourado escondido na chaminé da taverna.
local duck = ball(buildings,"Patinho dourado",Vector3.new(88,63,110),Vector3.new(2.4,2,2.7),Color3.fromRGB(255,203,56),Enum.Material.Metal)
ball(buildings,"Bico do patinho",Vector3.new(88,62.7,108.6),Vector3.new(1,0.65,0.9),Color3.fromRGB(255,126,48),Enum.Material.SmoothPlastic)
local duckPrompt=addPrompt(duck,"Investigar","Objeto estranho na chaminé",8,0.5)
duckPrompt.Triggered:Connect(function(player)
	if player:GetAttribute("ProfileReady") ~= true then return end
	local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
	if player:GetAttribute("IslandClaim_Duck") then
		if event then event:FireClient(player,"O patinho continua observando tudo em silêncio.","SEGREDO","Quack.") end
		return
	end
	player:SetAttribute("IslandClaim_Duck",true)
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
local contracts={} -- preenchido pelo quadro da etapa 4 antes dos combates serem creditados.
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
		task.delay(10,function()
			if enemiesFolder.Parent then spawnEnemy(def,index) end
		end)
		return
	end
	local model=modelOrError
	def.pos=Vector3.new(def.pos.X,groundHeight(def.pos.X,def.pos.Z)+3,def.pos.Z)
	model.Name=def.name.."_"..index
	model:SetAttribute("IslandEnemy",true)
	model:SetAttribute("EnemyKind",def.name)
	model:SetAttribute("CombatKillRewarded",false)
	model.Parent=enemiesFolder
	local humanoid=model:FindFirstChildOfClass("Humanoid")
	local root=model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		model:Destroy()
		task.delay(10,function()
			if enemiesFolder.Parent then spawnEnemy(def,index) end
		end)
		return
	end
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
		for _,contract in ipairs(contracts) do
			if player and contract.enemy==def.name and (player:GetAttribute("IslandContract_"..contract.id.."_State") or "NONE")=="ACTIVE" then
				local attr="IslandContract_"..contract.id.."_Progress"
				local progress=player:GetAttribute(attr) or 0
				if progress<contract.goal then
					progress+=1
					player:SetAttribute(attr,progress)
					local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
					if event then event:FireClient(player,"Alvo do contrato derrotado.","CONTRATO EM ANDAMENTO",progress.." / "..contract.goal) end
				end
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
	if player:GetAttribute("Gold")==nil then player:SetAttribute("Gold",0) end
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


-- ETAPA 4: diário de exploração, recursos, tesouros e contratos.
local exploration=folder("Exploracao")
local function explorationMessage(player,body,title,detail)
 local event=ReplicatedStorage:FindFirstChild("IslandMessageEvent")
 if event then event:FireClient(player,body,title,detail or "") end
end
local function firstClaim(player,key)
 local attribute="IslandClaim_"..key
 if player:GetAttribute(attribute) then return false end
 player:SetAttribute(attribute,true)
 return true
end
local discoveries={
 {"Farol da Ponta Leste","Costa Leste",500,-30,18,12,"A luz alcança os recifes que cercam a ponta leste."},
 {"Gruta da Maré","Costa Oeste",-315,-265,22,16,"A água esculpiu uma passagem por baixo da encosta."},
 {"Mirante da Floresta","Floresta",-205,-300,20,15,"Do alto, é possível acompanhar o rio até a costa."},
 {"Moinho do Campo Alto","Terras do Norte",175,-445,16,12,"O vento move as pás e alimenta a produção rural."},
 {"Ruínas do Eclipse","Ruínas",0,-315,28,22,"As colunas guardam marcas de uma civilização desconhecida."},
 {"Lago das Águas Frias","Nordeste",315,-300,20,16,"A água nasce nas alturas e alimenta o rio."},
 {"Povoado das Redes","Sudoeste",-390,245,15,11,"Barcos pequenos e redes secando contam a rotina dos pescadores."},
 {"Ilhota das Ruínas","Ilha Menor",220,815,35,28,"Uma construção isolada resiste ao vento e à maresia."}
}
for i,d in ipairs(discoveries) do
 local x,z=d[3],d[4]
 local markerY=groundHeight(x,z)+(i==8 and 14 or 5)
 local marker=part(exploration,"Marco de descoberta "..i,Vector3.new(3,5,3),CFrame.new(x,markerY,z),Color3.fromRGB(240,207,133),Enum.Material.Neon,{transparency=1,canCollide=false,canTouch=false,canQuery=false})
 local prompt=addPrompt(marker,"Registrar descoberta",d[1],13,0.45)
 prompt.Triggered:Connect(function(player)
  if player:GetAttribute("ProfileReady") ~= true then return end
  if not firstClaim(player,"Discovery_"..i) then explorationMessage(player,"Este lugar já consta no seu diário de campo.",d[1],"Descoberta registrada") return end
  local count=(player:GetAttribute("IslandDiscoveries") or 0)+1
  player:SetAttribute("IslandDiscoveries",count)
  player:SetAttribute("IslandRegion_"..string.gsub(d[2]," ","_"),true)
  player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+d[5])
  grantIslandXP(player,d[6])
  explorationMessage(player,d[7],"LOCAL DESCOBERTO: "..d[1],d[2].." | +"..d[5].." moedas | +"..d[6].." XP | "..count.." / 8")
 end)
end

-- Quatro esconderijos com recompensa individual.
local cacheFolder=folder("CachesEscondidos",exploration)
local caches={
 {"Caixa do Naufrágio",420,345,65,24},
 {"Esconderijo do Contrabandista",-470,330,80,30},
 {"Baú da Trilha Alta",365,-420,72,26},
 {"Relicário da Ilhota",220,815,110,42}
}
for i,c in ipairs(caches) do
 local pos=Vector3.new(c[2],groundHeight(c[2],c[3])+(i==4 and 12 or 3),c[3])
 local chest=block(cacheFolder,c[1],pos,Vector3.new(5,3.5,4),Color3.fromRGB(111,72,43),Enum.Material.WoodPlanks)
 block(cacheFolder,"Ferragens",pos+Vector3.new(0,1.3,0),Vector3.new(5.2,0.45,4.2),Color3.fromRGB(174,131,70),Enum.Material.Metal)
 addPrompt(chest,"Investigar",c[1],9,0.8).Triggered:Connect(function(player)
  if player:GetAttribute("ProfileReady") ~= true then return end
  if not firstClaim(player,"Cache_"..i) then explorationMessage(player,"O esconderijo já foi vasculhado.",c[1],"Nada mais foi encontrado") return end
  player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+c[4])
  grantIslandXP(player,c[5])
  explorationMessage(player,"Você encontrou moedas e provisões escondidas.","TESOURO: "..c[1],"+"..c[4].." moedas | +"..c[5].." XP")
 end)
end

-- Recursos de campo, contados separadamente no inventário da sessão.
local gatherFolder=folder("ColetaAmbiental",exploration)
local nodes={
 {"Herbs","Ervas medicinais",-250,-180},{"Herbs","Ervas medicinais",-285,-225},
 {"Herbs","Ervas medicinais",-195,-255},{"Herbs","Ervas medicinais",285,-250},
 {"Herbs","Ervas medicinais",335,-330},{"Salvage","Madeira à deriva",-425,260},
 {"Salvage","Madeira à deriva",-365,310},{"Salvage","Madeira à deriva",455,290},
 {"Salvage","Sucata de naufrágio",405,380},{"Salvage","Sucata de naufrágio",-510,-80}
}
for i,n in ipairs(nodes) do
 local herbs=n[1]=="Herbs"
 local pos=Vector3.new(n[3],groundHeight(n[3],n[4])+1.5,n[4])
 local visual=ball(gatherFolder,n[2].." "..i,pos,herbs and Vector3.new(2,2.4,2) or Vector3.new(3.5,1,1.5),herbs and Color3.fromRGB(91,151,83) or Color3.fromRGB(147,119,83),herbs and Enum.Material.Grass or Enum.Material.Wood)
 if herbs then for j=1,3 do ball(gatherFolder,"Folha",pos+Vector3.new(math.cos(j*2.1),0.6,math.sin(j*2.1)),Vector3.new(1.2,0.35,0.7),Color3.fromRGB(112,177,91),Enum.Material.Grass) end end
 addPrompt(visual,"Coletar",n[2],8,0.35).Triggered:Connect(function(player)
  if player:GetAttribute("ProfileReady") ~= true then return end
  if not firstClaim(player,"Gather_"..i) then explorationMessage(player,"Você já recolheu este recurso.",n[2],"") return end
  local attr=herbs and "IslandHerbs" or "IslandSalvage"
  local total=(player:GetAttribute(attr) or 0)+1
  player:SetAttribute(attr,total)
  grantIslandXP(player,2)
  explorationMessage(player,herbs and "Ervas úteis guardadas na sua bolsa." or "Peças aproveitáveis recolhidas entre os destroços.","RECURSO COLETADO",n[2].." | Total: "..total)
 end)
end

-- Contratos independentes para os dois grupos de inimigos já existentes.
local contractFolder=folder("QuadroDeContratos",exploration)
contracts={
 {id="corsairs",name="Limpeza da Costa",enemy="Corsário da Névoa",goal=3,gold=105,xp=60,x=18,z=370},
 {id="guardians",name="Vigília do Eclipse",enemy="Guardião das Ruínas",goal=2,gold=135,xp=80,x=18,z=-285}
}
for _,c in ipairs(contracts) do
 local pos=Vector3.new(c.x,groundHeight(c.x,c.z)+5,c.z)
 local board=block(contractFolder,"Quadro - "..c.name,pos,Vector3.new(8,7,1),Color3.fromRGB(105,72,46),Enum.Material.WoodPlanks)
 local gui=Instance.new("SurfaceGui") gui.Face=Enum.NormalId.Front gui.CanvasSize=Vector2.new(500,300) gui.Parent=board
 local label=Instance.new("TextLabel") label.Size=UDim2.fromScale(1,1) label.BackgroundTransparency=1 label.Text=c.name.."\n"..c.goal.." alvos" label.TextColor3=Color3.fromRGB(255,229,183) label.TextScaled=true label.Font=Enum.Font.GothamBold label.Parent=gui
 addPrompt(board,"Aceitar contrato",c.name,12,0.5).Triggered:Connect(function(player)
  if player:GetAttribute("ProfileReady") ~= true then return end
  local state=player:GetAttribute("IslandContract_"..c.id.."_State") or "NONE"
  local progress=player:GetAttribute("IslandContract_"..c.id.."_Progress") or 0
  if state=="NONE" then
   player:SetAttribute("IslandContract_"..c.id.."_State","ACTIVE")
   player:SetAttribute("IslandContract_"..c.id.."_Progress",0)
   explorationMessage(player,"Contrato aceito. Derrote os alvos e retorne ao quadro para receber o pagamento.","CONTRATO: "..c.name,"0 / "..c.goal)
  elseif state=="ACTIVE" and progress>=c.goal then
   player:SetAttribute("IslandContract_"..c.id.."_State","DONE")
   player:SetAttribute("Gold",(player:GetAttribute("Gold") or 0)+c.gold)
   grantIslandXP(player,c.xp)
   explorationMessage(player,"Contrato concluído. O pagamento foi entregue.","CONTRATO CONCLUÍDO","+"..c.gold.." moedas | +"..c.xp.." XP")
  elseif state=="ACTIVE" then
   explorationMessage(player,"O contrato continua ativo. Complete os alvos antes de voltar.","CONTRATO: "..c.name,progress.." / "..c.goal)
  else
   explorationMessage(player,"Este contrato já foi pago.","QUADRO DE CONTRATOS","Concluído")
  end
 end)
end

print("[Ilha do Horizonte] Etapas 1 a 4: mundo, sociedade, exploração, descobertas, coleta, tesouros e contratos gerados.")
