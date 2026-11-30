-- Authoritative R15 combat, blocking, hit detection, and training opponent.
-- Animation timelines remain client-rendered from the original Prisma3D curves.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TOOL_NAME = "Combate"
local ATTACK_EVENT_NAME = "CombatAttackRequest"
local DEFENSE_EVENT_NAME = "CombatDefenseRequest"
local DASH_ANIMATION_EVENT_NAME = "DashAnimationRequest"
local FEEDBACK_EVENT_NAME = "CombatFeedbackEvent"
local NPC_TAG = "TrainingOpponent"
local VISION_RADIUS = 20
local ATTACK_RANGE = 4.6
local ATTACK_DAMAGE = { [1] = 12, [2] = 15, [3] = 18 }
local ATTACK_DURATION = { [1] = 0.3, [2] = 0.3, [3] = 0.3 }
local HIT_WINDOW = {
	[1] = { start = 0.30, finish = 0.60 },
	[2] = { start = 0.30, finish = 0.62 },
	[3] = { start = 0.38, finish = 0.72 },
}
local COMBO_GAP = 0.05
local COMBO_END_COOLDOWN = 0.10
local BLOCK_DAMAGE_MULTIPLIER = 0.20
local PLAYER_GUARD_DELAY = 1.5

-- Progression: low-growth full quadratic XP cost per level.
local XP_DATASTORE_NAME = "CombatProgression_v1"
local XP_DAMAGE_RATE = 0.5
local XP_NPC_KILL_REWARD = 25
local MAX_LEVEL = 1000
local DAMAGE_BONUS_PER_LEVEL = 0.02
local MAX_DAMAGE_BONUS = 0.30
local progressionStore = DataStoreService:GetDataStore(XP_DATASTORE_NAME)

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
local dashAnimationEvent = getRemote(DASH_ANIMATION_EVENT_NAME)
local feedbackEvent = getRemote(FEEDBACK_EVENT_NAME)

local function xpForNextLevel(level)
	-- f(L) = 5L^2 + 10L + 20: a modest, fully quadratic progression.
	return 5 * level * level + 10 * level + 20
end

local function calculateProgress(totalXP)
	local level = 1
	local remaining = math.max(0, math.floor(totalXP or 0))
	while level < MAX_LEVEL do
		local required = xpForNextLevel(level)
		if remaining < required then
			return level, remaining, required
		end
		remaining -= required
		level += 1
	end
	return level, 0, 0
end

local function refreshProgressionAttributes(player, totalXP)
	local level, currentXP, requiredXP = calculateProgress(totalXP)
	player:SetAttribute("TotalExperience", math.max(0, math.floor(totalXP)))
	player:SetAttribute("Level", level)
	player:SetAttribute("Experience", currentXP)
	player:SetAttribute("ExperienceToNextLevel", requiredXP)
	player:SetAttribute("CombatDamageMultiplier", 1 + math.min((level - 1) * DAMAGE_BONUS_PER_LEVEL, MAX_DAMAGE_BONUS))
	return level
end

-- Perfil persistente: XP, economia, missões, exploração, reputação e relações.
local PERSISTED_EXACT = {
	Gold = true,
	IslandDiscoveries = true,
	IslandHerbs = true,
	IslandSalvage = true,
}
local PERSISTED_PREFIXES = {
	"IslandQuest_",
	"IslandContract_",
	"IslandClaim_",
	"IslandRegion_",
	"FactionRep_",
	"NPCRelation_",
}
local function isPersistedAttribute(name)
	if PERSISTED_EXACT[name] then return true end
	for _, prefix in ipairs(PERSISTED_PREFIXES) do
		if string.sub(name, 1, #prefix) == prefix then return true end
	end
	return false
end

local SESSION_LOCK_SECONDS = 180
local SESSION_RENEW_INTERVAL = 60
local SESSION_OWNER = game.JobId ~= "" and game.JobId or ("server-" .. tostring(game.PlaceId))
local sessionActive = setmetatable({}, { __mode = "k" })

local function loadProgression(player)
	player:SetAttribute("ProgressionLoaded", false)
	player:SetAttribute("ProfileReady", false)
	local totalXP = 0
	local data
	local lastError = "perfil ocupado por outro servidor"
	local key = "u_" .. player.UserId

	-- A aquisição do bloqueio e a leitura do perfil acontecem na mesma operação
	-- atômica. Um servidor não carrega um perfil que outro servidor está usando.
	for attempt = 1, 5 do
		local ok, result = pcall(function()
			return progressionStore:UpdateAsync(key, function(previous)
				previous = typeof(previous) == "table" and previous or {}
				local lock = previous.sessionLock
				if typeof(lock) == "table"
					and tonumber(lock.expiresAt) ~= nil
					and tonumber(lock.expiresAt) > os.time()
					and lock.jobId ~= SESSION_OWNER then
					return nil
				end
				previous.sessionLock = {
					jobId = SESSION_OWNER,
					expiresAt = os.time() + SESSION_LOCK_SECONDS,
				}
				return previous
			end)
		end)
		if ok and typeof(result) == "table"
			and typeof(result.sessionLock) == "table"
			and result.sessionLock.jobId == SESSION_OWNER then
			data = result
			break
		end
		lastError = ok and "perfil já está aberto em outro servidor" or tostring(result)
		task.wait(math.min(attempt * 2, 8))
	end

	if not data then
		warn("[Perfil] Não foi possível adquirir o perfil de " .. player.UserId .. ": " .. lastError)
		return false
	end

	totalXP = math.max(0, math.floor(tonumber(data.totalXP) or 0))
	local savedAttributes = typeof(data.attributes) == "table" and data.attributes or {}
	for name, value in pairs(savedAttributes) do
		if typeof(name) == "string" and #name <= 100 and isPersistedAttribute(name) then
			local valueType = typeof(value)
			if valueType == "boolean" or valueType == "string" then
				if valueType ~= "string" or #value <= 1000 then
					player:SetAttribute(name, value)
				end
			elseif valueType == "number" and value == value and math.abs(value) < 1000000000000 then
				player:SetAttribute(name, value)
			end
		end
	end

	refreshProgressionAttributes(player, totalXP)
	player:SetAttribute("ProgressionLoaded", true)
	player:SetAttribute("ProfileReady", true)
	sessionActive[player] = true

	-- Renova o lease durante toda a sessão. Se perder o bloqueio, interrompe
	-- a sessão antes que ela possa sobrescrever o perfil de outro servidor.
	task.spawn(function()
		while player.Parent and sessionActive[player] do
			task.wait(SESSION_RENEW_INTERVAL)
			if not player.Parent or not sessionActive[player] then break end
			local ok, renewed = pcall(function()
				return progressionStore:UpdateAsync(key, function(previous)
					if typeof(previous) ~= "table"
						or typeof(previous.sessionLock) ~= "table"
						or previous.sessionLock.jobId ~= SESSION_OWNER then
						return nil
					end
					previous.sessionLock.expiresAt = os.time() + SESSION_LOCK_SECONDS
					return previous
				end)
			end)
			if not ok or typeof(renewed) ~= "table"
				or typeof(renewed.sessionLock) ~= "table"
				or renewed.sessionLock.jobId ~= SESSION_OWNER then
				sessionActive[player] = nil
				player:SetAttribute("ProgressionLoaded", false)
				player:SetAttribute("ProfileReady", false)
				warn("[Perfil] Bloqueio de sessão perdido para " .. player.UserId .. "; encerrando para proteger os dados.")
				if player.Parent then
					player:Kick("Não foi possível manter sua sessão de dados segura. Entre novamente em instantes.")
				end
				break
			end
		end
	end)
	return true
end

local saveInProgress = setmetatable({}, { __mode = "k" })
local saveQueued = setmetatable({}, { __mode = "k" })
local saveResult = setmetatable({}, { __mode = "k" })

local function saveProgression(player)
	if player:GetAttribute("ProgressionLoaded") ~= true or not sessionActive[player] then
		return false
	end
	if saveInProgress[player] then
		saveQueued[player] = true
		local deadline = os.clock() + 25
		while saveInProgress[player] and os.clock() < deadline do
			task.wait(0.05)
		end
		return saveInProgress[player] ~= true and saveResult[player] == true
	end

	saveInProgress[player] = true
	local allSaved = true
	repeat
		saveQueued[player] = nil
		local totalXP = math.max(0, math.floor(player:GetAttribute("TotalExperience") or 0))
		local snapshot = {}
		for name, value in pairs(player:GetAttributes()) do
			if isPersistedAttribute(name) then
				local valueType = typeof(value)
				if valueType == "boolean" then
					snapshot[name] = value
				elseif valueType == "number" and value == value and math.abs(value) < 1000000000000 then
					snapshot[name] = name == "Gold" and math.max(0, math.floor(value)) or value
				elseif valueType == "string" and #value <= 1000 then
					snapshot[name] = value
				end
			end
		end

		local saved = false
		local lastError
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return progressionStore:UpdateAsync("u_" .. player.UserId, function(previous)
					if typeof(previous) ~= "table"
						or typeof(previous.sessionLock) ~= "table"
						or previous.sessionLock.jobId ~= SESSION_OWNER then
						return nil
					end
					previous.totalXP = math.max(tonumber(previous.totalXP) or 0, totalXP)
					local attributes = typeof(previous.attributes) == "table" and previous.attributes or {}
					for name, value in pairs(snapshot) do
						attributes[name] = value
					end
					previous.attributes = attributes
					previous.updatedAt = os.time()
					previous.sessionLock.expiresAt = os.time() + SESSION_LOCK_SECONDS
					return previous
				end)
			end)
			if ok and typeof(result) == "table"
				and typeof(result.sessionLock) == "table"
				and result.sessionLock.jobId == SESSION_OWNER then
				saved = true
				break
			end
			lastError = ok and "bloqueio de sessão ausente ou pertencente a outro servidor" or tostring(result)
			task.wait(attempt * 1.5)
		end

		if not saved then
			warn("[Perfil] Falha ao salvar dados de " .. player.UserId .. ": " .. tostring(lastError))
			allSaved = false
			break
		end
	until not saveQueued[player]

	saveQueued[player] = nil
	saveInProgress[player] = nil
	saveResult[player] = allSaved
	return allSaved
end

local function releaseSessionLock(player)
	if not sessionActive[player] then return false end
	sessionActive[player] = nil
	local ok, result = pcall(function()
		return progressionStore:UpdateAsync("u_" .. player.UserId, function(previous)
			if typeof(previous) ~= "table"
				or typeof(previous.sessionLock) ~= "table"
				or previous.sessionLock.jobId ~= SESSION_OWNER then
				return nil
			end
			previous.sessionLock = nil
			return previous
		end)
	end)
	return ok and typeof(result) == "table"
		and (typeof(result.sessionLock) ~= "table" or result.sessionLock.jobId ~= SESSION_OWNER)
end

local function awardExperience(player, amount, reason)
	if not player or amount <= 0 then return end
	local oldLevel = player:GetAttribute("Level") or 1
	local totalXP = math.max(0, math.floor(player:GetAttribute("TotalExperience") or 0)) + math.floor(amount)
	local newLevel = refreshProgressionAttributes(player, totalXP)
	player:SetAttribute("ExperienceGained", math.floor(amount))
	player:SetAttribute("ExperienceReason", reason or "COMBAT")
	player:SetAttribute("ExperienceAt", Workspace:GetServerTimeNow())
	if newLevel > oldLevel then
		player:SetAttribute("LevelUpFrom", oldLevel)
		player:SetAttribute("LevelUpTo", newLevel)
		player:SetAttribute("LevelUpAt", Workspace:GetServerTimeNow())
	end
end

local nextAttackAt = setmetatable({}, { __mode = "k" })
local nextComboIndex = setmetatable({}, { __mode = "k" })
local activeAttacks = setmetatable({}, { __mode = "k" })
local lastDashAnimationAt = setmetatable({}, { __mode = "k" })
local nextDashMirrored = setmetatable({}, { __mode = "k" })
local trainingNPCs = {}
local lastNpcThink = 0

local function createCombatTool(parent)
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = ""
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.Parent = parent
	return tool
end

local function hasCombatEquipped(character)
	local tool = character and character:FindFirstChild(TOOL_NAME)
	return tool ~= nil and tool:IsA("Tool")
end


local function setCombatBlocking(character, enabled)
	if not character or not character.Parent then
		return
	end
	local previous = character:GetAttribute("CombatBlocking") == true
	if previous == enabled then
		return
	end
	local now = Workspace:GetServerTimeNow()
	character:SetAttribute("CombatBlocking", enabled)
	if enabled then
		character:SetAttribute("CombatBlockStartTime", now)
		character:SetAttribute("CombatBlockEndTime", 0)
	else
		character:SetAttribute("CombatBlockEndTime", now)
	end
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
	character:SetAttribute("CombatBlockStartTime", 0)
	character:SetAttribute("CombatBlockEndTime", 0)
	character:SetAttribute("DashAnimationStartTime", 0)
	character:SetAttribute("DashAnimationDirection", Vector3.new(0, 0, -1))
	character:SetAttribute("DashAnimationMirrored", false)
	character:SetAttribute("CombatBlockImpactAt", 0)

	-- Server-owned health and explicit life-state attributes.
	local owningPlayer = Players:GetPlayerFromCharacter(character)
	if owningPlayer then
		nextDashMirrored[owningPlayer] = false
	end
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
			setCombatBlocking(character, false)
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
		character:SetAttribute("DashAnimationStartTime", 0)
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
				local baseDamage = ATTACK_DAMAGE[attackIndex] or ATTACK_DAMAGE[1]
				local attackerPlayer = Players:GetPlayerFromCharacter(attacker)
				local multiplier = attackerPlayer and (attackerPlayer:GetAttribute("CombatDamageMultiplier") or 1) or 1
				local damage = math.floor(baseDamage * multiplier * 2 + 0.5) / 2
				local blocked = isBlockingFromFront(target, attackerRoot)
				if blocked then
					damage *= BLOCK_DAMAGE_MULTIPLIER
					target:SetAttribute("CombatBlockImpactAt", Workspace:GetServerTimeNow())
				end
				local healthBefore = targetHumanoid.Health
				targetHumanoid:TakeDamage(damage)
				local actualDamage = math.max(0, healthBefore - targetHumanoid.Health)
				if actualDamage > 0 then
					local now = Workspace:GetServerTimeNow()
					target:SetAttribute("CombatLastDamage", actualDamage)
					target:SetAttribute("CombatLastDamageAt", now)
					target:SetAttribute("CombatLastDamageBlocked", blocked)
					target:SetAttribute("CombatLastAttackerUserId", attackerPlayer and attackerPlayer.UserId or attacker:GetAttribute("OwnerUserId") or 0)
					local killed = targetHumanoid.Health <= 0
					feedbackEvent:FireAllClients(target, actualDamage, blocked, killed, attackerPlayer and attackerPlayer.UserId or 0)
					if attackerPlayer and CollectionService:HasTag(target, NPC_TAG) then
						local damageXP = math.max(1, math.floor(actualDamage * XP_DAMAGE_RATE))
						awardExperience(attackerPlayer, damageXP, "DAMAGE")
						if killed and target:GetAttribute("CombatKillRewarded") ~= true then
							target:SetAttribute("CombatKillRewarded", true)
							awardExperience(attackerPlayer, XP_NPC_KILL_REWARD, "NPC_DEFEATED")
						end
					end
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
	nextComboIndex[character] = index == 3 and 1 or index + 1
	-- 0.05s between combo hits; after the third hit, wait 0.10s
	-- before allowing a fresh sequence.
	nextAttackAt[character] = now + duration + (index == 3 and COMBO_END_COOLDOWN or COMBO_GAP)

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
	if player:GetAttribute("ProfileReady") ~= true then return end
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


dashAnimationEvent.OnServerEvent:Connect(function(player, localDirection)
	if typeof(localDirection) ~= "Vector3" then
		return
	end
	localDirection = Vector3.new(localDirection.X, 0, localDirection.Z)
	if localDirection.Magnitude < 0.9 or localDirection.Magnitude > 1.1 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = Workspace:GetServerTimeNow()
	if now - (lastDashAnimationAt[player] or 0) < 0.45 then
		return
	end
	lastDashAnimationAt[player] = now
	local mirroredVariant = nextDashMirrored[player] == true
	character:SetAttribute("DashAnimationMirrored", mirroredVariant)
	nextDashMirrored[player] = not mirroredVariant
	character:SetAttribute("DashAnimationDirection", localDirection.Unit)
	character:SetAttribute("DashAnimationStartTime", now)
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
		-- Defense has absolute priority: interrupt the current attack immediately.
		character:SetAttribute("CombatAttackActive", false)
		character:SetAttribute("CombatAttackStartTime", 0)
		activeAttacks[character] = nil
		nextComboIndex[character] = 1
		nextAttackAt[character] = Workspace:GetServerTimeNow()
		setCombatBlocking(character, true)
	else
		setCombatBlocking(character, false)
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
	if previous and previous.model and previous.model.Parent then
		local previousHumanoid = previous.model:FindFirstChildOfClass("Humanoid")
		if previousHumanoid and previousHumanoid.Health > 0 and not previous.respawnAt then
			-- Keep the same opponent through player respawns. Its AI already
			-- follows player.Character dynamically, so replacing it here would
			-- incorrectly restore its health and reset its combat state.
			previous.ownerCharacter = character
			return
		end
		if previousHumanoid and previousHumanoid.Health <= 0 and not previous.respawnAt then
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
	npc:SetAttribute("CombatKillRewarded", false)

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

local initializedPlayers = setmetatable({}, { __mode = "k" })

local function setupPlayer(player)
	-- PlayerAdded and the initial GetPlayers() sweep can overlap during startup.
	-- Guard setup so tools, event listeners and training NPCs are never duplicated.
	if initializedPlayers[player] then
		return
	end
	initializedPlayers[player] = true

	player:SetAttribute("LifeState", "ALIVE")
	player:SetAttribute("ProfileReady", false)
	player:SetAttribute("MaxHealth", MAX_CHARACTER_HEALTH)
	player:SetAttribute("Health", MAX_CHARACTER_HEALTH)
	player:SetAttribute("DiedAt", 0)
	player:SetAttribute("RespawnReadyAt", 0)
	player:SetAttribute("TotalExperience", 0)
	player:SetAttribute("Level", 1)
	player:SetAttribute("Experience", 0)
	player:SetAttribute("ExperienceToNextLevel", xpForNextLevel(1))
	player:SetAttribute("CombatDamageMultiplier", 1)
	if not loadProgression(player) then
		player:Kick("Não foi possível carregar seus dados com segurança. Tente entrar novamente em instantes.")
		initializedPlayers[player] = nil
		return
	end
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
			setCombatBlocking(npc, false)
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
						setCombatBlocking(npc, true)
						task.delay(0.42, function()
							if npc.Parent then
								setCombatBlocking(npc, false)
							end
						end)
					end
					if not npc:GetAttribute("CombatAttackActive") and now >= (nextAttackAt[npc] or 0) then
						beginAttack(npc)
					end
				end
			else
				npcHumanoid:MoveTo(npcRoot.Position)
				setCombatBlocking(npc, false)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
		local saved = saveProgression(player)
		if saved then releaseSessionLock(player) end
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

task.spawn(function()
	while true do
		task.wait(60)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(saveProgression, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for _, player in ipairs(Players:GetPlayers()) do
		pending += 1
		task.spawn(function()
			local saved = saveProgression(player)
			if saved then releaseSessionLock(player) end
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)
