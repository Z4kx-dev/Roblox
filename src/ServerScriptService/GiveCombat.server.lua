-- Authoritative R15 combat, blocking, hit detection, and training opponent.
-- Animation timelines remain client-rendered from the original Prisma3D curves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TOOL_NAME = "Combate"
local ATTACK_EVENT_NAME = "CombatAttackRequest"
local DEFENSE_EVENT_NAME = "CombatDefenseRequest"
local NPC_TAG = "TrainingOpponent"
local VISION_RADIUS = 20
local ATTACK_RANGE = 4.6
local ATTACK_DAMAGE = { [1] = 12, [2] = 15 }
local ATTACK_DURATION = { [1] = 0.9, [2] = 0.6 }
local HIT_WINDOW = {
	[1] = { start = 0.30, finish = 0.60 },
	[2] = { start = 0.30, finish = 0.62 },
}
local COMBO_GAP = 0.12
local BLOCK_DAMAGE_MULTIPLIER = 0.20
local PLAYER_GUARD_DELAY = 1.5

-- LIFE CYCLE
local MAX_CHARACTER_HEALTH = 100
local PLAYER_RESPAWN_TIME = 5
local NPC_RESPAWN_COOLDOWN = 10

Players.RespawnTime = PLAYER_RESPAWN_TIME
Players.CharacterAutoLoads = true

local function getRemote(name)
	local remote = ReplicatedStorage:FindFirstChild(name)
	if remote and not remote:IsA("RemoteEvent") then
		remote:Destroy()
		remote = nil
	end
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = ReplicatedStorage
	end
	return remote
end

local attackEvent = getRemote(ATTACK_EVENT_NAME)
local defenseEvent = getRemote(DEFENSE_EVENT_NAME)

local nextAttackAt = setmetatable({}, { __mode = "k" })
local nextComboIndex = setmetatable({}, { __mode = "k" })
local activeAttacks = setmetatable({}, { __mode = "k" })
local trainingNPCs = {}
local lastNpcThink = 0

local function createCombatTool(parent)
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "Combate"
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Parent = parent
	return tool
end

local function hasCombatEquipped(character)
	local tool = character and character:FindFirstChild(TOOL_NAME)
	return tool ~= nil and tool:IsA("Tool")
end

local function setupCombatCharacter(character, isNPC)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	character:SetAttribute("CombatPoseActive", false)
	character:SetAttribute("CombatAttackActive", false)
	character:SetAttribute("CombatAttackIndex", 1)
	character:SetAttribute("CombatAttackStartTime", 0)
	character:SetAttribute("CombatAttackDuration", ATTACK_DURATION[1])
	character:SetAttribute("CombatPoseStartTime", 0)
	character:SetAttribute("CombatBlocking", false)
	character:SetAttribute("CombatBlockImpactAt", 0)

	-- Server-owned health and explicit life-state attributes.
	local owningPlayer = Players:GetPlayerFromCharacter(character)
	humanoid.MaxHealth = MAX_CHARACTER_HEALTH
	humanoid.Health = MAX_CHARACTER_HEALTH
	humanoid.BreakJointsOnDeath = true
	character:SetAttribute("MaxHealth", MAX_CHARACTER_HEALTH)
	character:SetAttribute("Health", MAX_CHARACTER_HEALTH)
	character:SetAttribute("LifeState", "ALIVE")
	character:SetAttribute("DiedAt", 0)
	character:SetAttribute("RespawnReadyAt", 0)
	if owningPlayer then
		owningPlayer:SetAttribute("MaxHealth", MAX_CHARACTER_HEALTH)
		owningPlayer:SetAttribute("Health", MAX_CHARACTER_HEALTH)
		owningPlayer:SetAttribute("LifeState", "ALIVE")
		owningPlayer:SetAttribute("DiedAt", 0)
		owningPlayer:SetAttribute("RespawnReadyAt", 0)
	end

	humanoid.HealthChanged:Connect(function(health)
		local currentHealth = math.clamp(health, 0, humanoid.MaxHealth)
		character:SetAttribute("Health", currentHealth)
		character:SetAttribute("MaxHealth", humanoid.MaxHealth)
		if owningPlayer then
			owningPlayer:SetAttribute("Health", currentHealth)
			owningPlayer:SetAttribute("MaxHealth", humanoid.MaxHealth)
		end
		if health <= 0 then
			character:SetAttribute("LifeState", "DEAD")
			if owningPlayer then
				owningPlayer:SetAttribute("LifeState", "DEAD")
			end
		elseif character:GetAttribute("LifeState") ~= "DEAD" then
			character:SetAttribute("LifeState", "ALIVE")
			if owningPlayer then
				owningPlayer:SetAttribute("LifeState", "ALIVE")
			end
		end
	end)

	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		character:SetAttribute("CombatPoseStatus", "RIG_NOT_R15")
		warn("[Combate] O personagem precisa estar configurado como R15.")
		return
	end

	character:SetAttribute("CombatPoseStatus", "READY")

	local function updateEquippedState()
		local equipped = hasCombatEquipped(character)
		local wasEquipped = character:GetAttribute("CombatPoseActive") == true
		if equipped and not wasEquipped then
			character:SetAttribute("CombatPoseStartTime", Workspace:GetServerTimeNow())
		end
		character:SetAttribute("CombatPoseActive", equipped)
		character:SetAttribute("CombatPoseStatus", equipped and "EQUIPPED" or "READY")
		if not equipped then
			character:SetAttribute("CombatAttackActive", false)
			character:SetAttribute("CombatAttackStartTime", 0)
			character:SetAttribute("CombatBlocking", false)
			character:SetAttribute("CombatPoseStartTime", 0)
			activeAttacks[character] = nil
		end
	end

	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child.Name == TOOL_NAME then
			updateEquippedState()
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") and child.Name == TOOL_NAME then
			updateEquippedState()
		end
	end)
	humanoid.Died:Connect(function()
		character:SetAttribute("LifeState", "DEAD")
		character:SetAttribute("Health", 0)
		local diedAt = Workspace:GetServerTimeNow()
		character:SetAttribute("DiedAt", diedAt)
		character:SetAttribute("RespawnReadyAt", diedAt + PLAYER_RESPAWN_TIME)
		if owningPlayer then
			owningPlayer:SetAttribute("LifeState", "DEAD")
			owningPlayer:SetAttribute("Health", 0)
			owningPlayer:SetAttribute("DiedAt", diedAt)
			owningPlayer:SetAttribute("RespawnReadyAt", diedAt + PLAYER_RESPAWN_TIME)
		end
		character:SetAttribute("CombatPoseActive", false)
		character:SetAttribute("CombatBlocking", false)
		character:SetAttribute("CombatAttackActive", false)
		character:SetAttribute("CombatAttackStartTime", 0)
		character:SetAttribute("CombatPoseStatus", "DEAD")
		activeAttacks[character] = nil
		nextAttackAt[character] = nil
		nextComboIndex[character] = nil
	end)
	updateEquippedState()

	if isNPC then
		character:SetAttribute("CombatPoseActive", true)
		character:SetAttribute("CombatPoseStatus", "EQUIPPED")
		character:SetAttribute("CombatPoseStartTime", Workspace:GetServerTimeNow())
	end
end

local function getRoot(model)
	return model and model:FindFirstChild("HumanoidRootPart")
end

local function findHumanoidModel(part)
	local current = part
	while current and current ~= Workspace do
		if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function isBlockingFromFront(target, attackerRoot)
	if target:GetAttribute("CombatBlocking") ~= true then
		return false
	end
	local targetRoot = getRoot(target)
	if not targetRoot or not attackerRoot then
		return false
	end
	local towardAttacker = attackerRoot.Position - targetRoot.Position
	if towardAttacker.Magnitude < 0.01 then
		return true
	end
	return targetRoot.CFrame.LookVector:Dot(towardAttacker.Unit) >= 0.15
end

local function applyAttackHit(attacker, attackIndex)
	local attackerRoot = getRoot(attacker)
	local attackerHumanoid = attacker:FindFirstChildOfClass("Humanoid")
	if not attackerRoot or not attackerHumanoid or attackerHumanoid.Health <= 0 then
		return
	end

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { attacker }
	overlap.MaxParts = 80

	local hitboxCFrame = attackerRoot.CFrame * CFrame.new(0, 0, -2.65)
	local parts = Workspace:GetPartBoundsInBox(hitboxCFrame, Vector3.new(5.2, 4.4, 4.4), overlap)
	local hitModels = {}
	for _, part in ipairs(parts) do
		local target = findHumanoidModel(part)
		if target and target ~= attacker and not hitModels[target] then
			hitModels[target] = true
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			if targetHumanoid and targetHumanoid.Health > 0 then
				local damage = ATTACK_DAMAGE[attackIndex] or ATTACK_DAMAGE[1]
				local blocked = isBlockingFromFront(target, attackerRoot)
				if blocked then
					damage *= BLOCK_DAMAGE_MULTIPLIER
					target:SetAttribute("CombatBlockImpactAt", Workspace:GetServerTimeNow())
				end
				targetHumanoid:TakeDamage(damage)
				target:SetAttribute("CombatLastDamage", damage)
				target:SetAttribute("CombatLastDamageAt", Workspace:GetServerTimeNow())
				local attackerPlayer = Players:GetPlayerFromCharacter(attacker)
				if attackerPlayer then
					target:SetAttribute("CombatLastAttackerUserId", attackerPlayer.UserId)
				elseif attacker:GetAttribute("OwnerUserId") then
					target:SetAttribute("CombatLastAttackerUserId", attacker:GetAttribute("OwnerUserId"))
				end
			end
		end
	end
end

local function beginAttack(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not hasCombatEquipped(character) then
		return false
	end
	if character:GetAttribute("CombatBlocking") == true then
		return false
	end

	local now = Workspace:GetServerTimeNow()
	local readyAt = nextAttackAt[character] or 0
	if now < readyAt then
		return false
	end

	local index = nextComboIndex[character] or 1
	local duration = ATTACK_DURATION[index]
	nextComboIndex[character] = index == 1 and 2 or 1
	nextAttackAt[character] = now + duration + COMBO_GAP

	character:SetAttribute("CombatAttackIndex", index)
	character:SetAttribute("CombatAttackStartTime", now)
	character:SetAttribute("CombatAttackDuration", duration)
	character:SetAttribute("CombatAttackActive", true)
	activeAttacks[character] = {
		startTime = now,
		duration = duration,
		index = index,
		hitApplied = false,
	}
	task.delay(duration, function()
		if character.Parent and character:GetAttribute("CombatAttackStartTime") == now then
			character:SetAttribute("CombatAttackActive", false)
			activeAttacks[character] = nil
		end
	end)
	return true
end

attackEvent.OnServerEvent:Connect(function(player)
	local character = player.Character
	if not character or character:GetAttribute("CombatPoseActive") ~= true then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local equippedAt = character:GetAttribute("CombatPoseStartTime") or 0
	if not humanoid or humanoid.Health <= 0 or not hasCombatEquipped(character) then
		return
	end
	if equippedAt <= 0 or Workspace:GetServerTimeNow() - equippedAt < PLAYER_GUARD_DELAY then
		return
	end
	beginAttack(character)
end)

defenseEvent.OnServerEvent:Connect(function(player, isBlocking)
	if typeof(isBlocking) ~= "boolean" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or not hasCombatEquipped(character) then
		return
	end
	if isBlocking then
		if character:GetAttribute("CombatAttackActive") ~= true then
			character:SetAttribute("CombatBlocking", true)
		end
	else
		character:SetAttribute("CombatBlocking", false)
	end
end)

local function hasLineOfSight(npc, target)
	local npcRoot = getRoot(npc)
	local targetRoot = getRoot(target)
	if not npcRoot or not targetRoot then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { npc }
	local direction = targetRoot.Position - npcRoot.Position
	local result = Workspace:Raycast(npcRoot.Position, direction, params)
	return not result or result.Instance:IsDescendantOf(target)
end

local function spawnTrainingOpponent(player, character)
	local ownerHumanoid = character:WaitForChild("Humanoid", 10)
	local ownerRoot = character:WaitForChild("HumanoidRootPart", 10)
	if not ownerHumanoid or not ownerRoot or ownerHumanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end

	local previous = trainingNPCs[player]
	if previous and previous.model and not previous.respawnAt then
		local previousHumanoid = previous.model:FindFirstChildOfClass("Humanoid")
		if previousHumanoid and previousHumanoid.Health <= 0 then
			local diedAt = previous.model:GetAttribute("DiedAt") or Workspace:GetServerTimeNow()
			previous.respawnAt = diedAt + NPC_RESPAWN_COOLDOWN
		end
	end
	if previous and previous.respawnAt then
		local remaining = previous.respawnAt - Workspace:GetServerTimeNow()
		if remaining > 0 then
			previous.ownerCharacter = character
			if not previous.respawnScheduled then
				previous.respawnScheduled = true
				task.delay(remaining, function()
					if trainingNPCs[player] ~= previous then
						return
					end
					previous.respawnScheduled = false
					local currentCharacter = player.Character
					local currentHumanoid = currentCharacter and currentCharacter:FindFirstChildOfClass("Humanoid")
					if currentCharacter and currentHumanoid and currentHumanoid.Health > 0 then
						spawnTrainingOpponent(player, currentCharacter)
					end
				end)
			end
			return
		end
	end
	if previous and previous.model then
		previous.model:Destroy()
	end
	trainingNPCs[player] = nil

	local description
	local ok, result = pcall(function()
		return ownerHumanoid:GetAppliedDescription()
	end)
	if ok then
		description = result
	end
	if not description then
		warn("[Treinamento] Nao foi possivel obter a aparencia atual do jogador.")
		return
	end

	local npc
	local created, modelOrError = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	if not created or not modelOrError then
		warn("[Treinamento] Falha ao criar o oponente: " .. tostring(modelOrError))
		return
	end
	npc = modelOrError
	npc.Name = "TrainingOpponent_" .. player.UserId
	npc:SetAttribute("CombatNPC", true)
	npc:SetAttribute("OwnerUserId", player.UserId)
	npc:SetAttribute("VisionRadius", VISION_RADIUS)

	local folder = Workspace:FindFirstChild("TrainingOpponents")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TrainingOpponents"
		folder.Parent = Workspace
	end
	npc.Parent = folder
	local npcHumanoid = npc:FindFirstChildOfClass("Humanoid")
	local npcRoot = getRoot(npc)
	if not npcHumanoid or not npcRoot then
		npc:Destroy()
		return
	end

	npcHumanoid.DisplayName = "Oponente de Treino"
	npcHumanoid.MaxHealth = 100
	npcHumanoid.Health = 100
	npcHumanoid.WalkSpeed = 14
	npcHumanoid.UseJumpPower = true
	npcHumanoid.JumpPower = 0
	npcHumanoid.AutoRotate = true
	npc:PivotTo(ownerRoot.CFrame * CFrame.new(0, 0, -8))
	for _, descendant in ipairs(npc:GetDescendants()) do
		if descendant:IsA("BasePart") and not descendant.Anchored then
			pcall(function()
				descendant:SetNetworkOwner(nil)
			end)
		end
	end

	createCombatTool(npc)
	CollectionService:AddTag(npc, NPC_TAG)
	setupCombatCharacter(npc, true)
	trainingNPCs[player] = {
		model = npc,
		owner = player,
		lastMoveAt = 0,
		lastBlockAt = 0,
		respawnAt = nil,
		respawnScheduled = false,
	}
end

local function setupPlayer(player)
	player:SetAttribute("LifeState", "ALIVE")
	player:SetAttribute("MaxHealth", MAX_CHARACTER_HEALTH)
	player:SetAttribute("Health", MAX_CHARACTER_HEALTH)
	player:SetAttribute("DiedAt", 0)
	player:SetAttribute("RespawnReadyAt", 0)
	local starterGear = player:WaitForChild("StarterGear")
	local backpack = player:WaitForChild("Backpack")
	if not starterGear:FindFirstChild(TOOL_NAME) then
		createCombatTool(starterGear)
	end
	if not backpack:FindFirstChild(TOOL_NAME) then
		local source = starterGear:FindFirstChild(TOOL_NAME)
		if source then
			source:Clone().Parent = backpack
		else
			createCombatTool(backpack)
		end
	end

	player.CharacterAdded:Connect(function(character)
		player:SetAttribute("LifeState", "ALIVE")
		player:SetAttribute("Health", MAX_CHARACTER_HEALTH)
		player:SetAttribute("MaxHealth", MAX_CHARACTER_HEALTH)
		player:SetAttribute("DiedAt", 0)
		player:SetAttribute("RespawnReadyAt", 0)
		task.spawn(setupCombatCharacter, character, false)
		task.spawn(spawnTrainingOpponent, player, character)
	end)
	player.CharacterRemoving:Connect(function(character)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then
			player:SetAttribute("LifeState", "DEAD")
		end
	end)
	if player.Character then
		task.spawn(setupCombatCharacter, player.Character, false)
		task.spawn(spawnTrainingOpponent, player, player.Character)
	end
end

RunService.Heartbeat:Connect(function()
	local now = Workspace:GetServerTimeNow()

	for character, attack in pairs(activeAttacks) do
		if not character.Parent then
			activeAttacks[character] = nil
		else
			local elapsed = now - attack.startTime
			local window = HIT_WINDOW[attack.index]
			if not attack.hitApplied and elapsed >= attack.duration * window.start then
				attack.hitApplied = true
				applyAttackHit(character, attack.index)
			end
		end
	end

	if now - lastNpcThink < 0.16 then
		return
	end
	lastNpcThink = now
	for player, state in pairs(trainingNPCs) do
		local npc = state.model
		local ownerCharacter = player.Character
		local npcHumanoid = npc and npc:FindFirstChildOfClass("Humanoid")
		local npcRoot = getRoot(npc)
		local ownerHumanoid = ownerCharacter and ownerCharacter:FindFirstChildOfClass("Humanoid")
		local ownerRoot = getRoot(ownerCharacter)

		if not npc or not npc.Parent or not npcHumanoid or npcHumanoid.Health <= 0 then
			if not state.respawnAt then
				local diedAt = npc and npc:GetAttribute("DiedAt") or now
				state.respawnAt = diedAt + NPC_RESPAWN_COOLDOWN
				state.respawnScheduled = true
				if npc and npc.Parent then
					npc:SetAttribute("LifeState", "DEAD")
					npc:SetAttribute("RespawnReadyAt", state.respawnAt)
				end
				local remaining = math.max(0, state.respawnAt - now)
				task.delay(remaining, function()
					if trainingNPCs[player] ~= state then
						return
					end
					state.respawnScheduled = false
					local currentCharacter = player.Character
					local currentHumanoid = currentCharacter and currentCharacter:FindFirstChildOfClass("Humanoid")
					if currentCharacter and currentHumanoid and currentHumanoid.Health > 0 then
						spawnTrainingOpponent(player, currentCharacter)
					end
				end)
			end
		elseif not ownerHumanoid or ownerHumanoid.Health <= 0 or not ownerRoot then
			npcHumanoid:MoveTo(npcRoot.Position)
			npc:SetAttribute("CombatBlocking", false)
		else
			local offset = ownerRoot.Position - npcRoot.Position
			local distance = offset.Magnitude
			local canSee = distance <= VISION_RADIUS and hasLineOfSight(npc, ownerCharacter)
			if canSee then
				local flatTarget = Vector3.new(ownerRoot.Position.X, npcRoot.Position.Y, ownerRoot.Position.Z)
				if distance > 0.1 and distance <= ATTACK_RANGE + 0.5 then
					npcRoot.CFrame = CFrame.lookAt(npcRoot.Position, flatTarget)
				end

				if distance > ATTACK_RANGE - 0.45 then
					if now - state.lastMoveAt >= 0.42 then
						state.lastMoveAt = now
						npcHumanoid:MoveTo(ownerRoot.Position)
					end
				else
					npcHumanoid:MoveTo(npcRoot.Position)
					if ownerCharacter:GetAttribute("CombatAttackActive") == true
						and distance <= ATTACK_RANGE + 0.5
						and now - state.lastBlockAt > 1.1 then
						state.lastBlockAt = now
						npc:SetAttribute("CombatBlocking", true)
						task.delay(0.42, function()
							if npc.Parent then
								npc:SetAttribute("CombatBlocking", false)
							end
						end)
					end
					if not npc:GetAttribute("CombatAttackActive") and now >= (nextAttackAt[npc] or 0) then
						beginAttack(npc)
					end
				end
			else
				npcHumanoid:MoveTo(npcRoot.Position)
				npc:SetAttribute("CombatBlocking", false)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local state = trainingNPCs[player]
	if state and state.model then
		state.model:Destroy()
	end
	trainingNPCs[player] = nil
end)

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end
