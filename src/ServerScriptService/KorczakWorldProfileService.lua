-- Perfil exclusivo do Korczak World. Não compartilha dados com outros mundos.
local Players=game:GetService("Players")
local DataStoreService=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
local Store=DataStoreService:GetDataStore(Config.WorldDataStore)
local OWNER=game.JobId~="" and game.JobId or HttpService:GenerateGUID(false)
local Service={Profiles=setmetatable({}, {__mode="k"})}

local function integer(value,min,max,default)
 local n=tonumber(value)
 if not n or n~=n or n==math.huge or n==-math.huge then return default end
 return math.clamp(math.floor(n),min,max)
end
local function xpRequired(level) return 5*level*level+10*level+20 end
local function levelFor(total)
 local level,remaining=1,math.max(0,math.floor(total or 0))
 while level<Config.MaxLevel do
  local required=xpRequired(level)
  if remaining<required then return level,remaining,required end
  remaining-=required
  level+=1
 end
 return level,0,0
end
local function defaults()
 local stats={}
 for _,def in ipairs(Config.StatDefinitions) do stats[def.key]=1 end
 return stats
end
local function normalize(data,userId)
 data=typeof(data)=="table" and data or {}
 local stats=defaults()
 if typeof(data.stats)=="table" then
  for _,def in ipairs(Config.StatDefinitions) do
   stats[def.key]=integer(data.stats[def.key],1,Config.MaxStatValue,1)
  end
 end
 local notes=typeof(data.notes)=="string" and string.sub(data.notes,1,Config.MaxNotesLength) or ""
 return {
  schemaVersion=Config.ProfileSchemaVersion,worldId=Config.GameId,userId=userId,
  totalXP=integer(data.totalXP,0,9007199254740000,0),
  statPoints=integer(data.statPoints,0,1000000,0),stats=stats,notes=notes,
  shirtAssetId=integer(data.shirtAssetId,0,2147483647,0),
  pantsAssetId=integer(data.pantsAssetId,0,2147483647,0),
  createdAt=integer(data.createdAt,0,9007199254740000,os.time()),
 }
end
local function applyAttributes(player,p)
 local level,current,required=levelFor(p.totalXP)
 player:SetAttribute("WorldId",Config.GameId)
 player:SetAttribute("Level",level)
 player:SetAttribute("TotalExperience",p.totalXP)
 player:SetAttribute("Experience",current)
 player:SetAttribute("ExperienceToNextLevel",required)
 player:SetAttribute("StatPoints",p.statPoints)
 for _,def in ipairs(Config.StatDefinitions) do
  player:SetAttribute("Stat_"..def.key,p.stats[def.key] or 1)
 end
end
local function snapshot(p)
 local level,current,required=levelFor(p.totalXP)
 local stats={}
 for _,def in ipairs(Config.StatDefinitions) do stats[def.key]=p.stats[def.key] or 1 end
 return {worldId=Config.GameId,level=level,totalXP=p.totalXP,experience=current,
  experienceToNextLevel=required,statPoints=p.statPoints,stats=stats,notes=p.notes,
  shirtAssetId=p.shirtAssetId,pantsAssetId=p.pantsAssetId}
end

function Service:IsLoaded(player)
 return self.Profiles[player]~=nil and player:GetAttribute("ProfileReady")==true
end
function Service:GetClientSnapshot(player)
 local p=self.Profiles[player]
 return p and snapshot(p) or nil
end
function Service:Load(player)
 player:SetAttribute("ProfileReady",false)
 player:SetAttribute("ProfileLoading",true)
 local key="u_"..player.UserId
 local data,lastError=nil,"perfil bloqueado por outra sessão"
 for attempt=1,5 do
  if not player.Parent then return false end
  local ok,result=pcall(function()
   return Store:UpdateAsync(key,function(previous)
    previous=typeof(previous)=="table" and previous or {}
    local lock=previous.sessionLock
    local expiry=typeof(lock)=="table" and tonumber(lock.expiresAt) or nil
    if typeof(lock)=="table" and expiry and expiry>os.time() and lock.jobId~=OWNER then return nil end
    previous.sessionLock={jobId=OWNER,expiresAt=os.time()+Config.SessionLockSeconds}
    return previous
   end)
  end)
  if ok and typeof(result)=="table" and typeof(result.sessionLock)=="table" and result.sessionLock.jobId==OWNER then
   data=result; break
  end
  lastError=ok and "perfil ativo em outro servidor" or tostring(result)
  task.wait(math.min(attempt*2,8))
 end
 if not data then
  player:SetAttribute("ProfileLoading",false)
  warn("[KorczakProfile] Falha ao carregar "..player.UserId..": "..lastError)
  return false
 end
 local p=normalize(data,player.UserId)
 self.Profiles[player]=p
 applyAttributes(player,p)
 player:SetAttribute("ProfileLoading",false)
 player:SetAttribute("ProfileReady",true)
 return true
end
function Service:Save(player)
 local p=self.Profiles[player]
 if not p then return false end
 local s=normalize(p,player.UserId)
 for attempt=1,3 do
  local ok,result=pcall(function()
   return Store:UpdateAsync("u_"..player.UserId,function(previous)
    if typeof(previous)~="table" or typeof(previous.sessionLock)~="table" or previous.sessionLock.jobId~=OWNER then return nil end
    previous.schemaVersion=s.schemaVersion; previous.worldId=s.worldId; previous.userId=s.userId
    previous.totalXP=s.totalXP; previous.statPoints=s.statPoints; previous.stats=s.stats
    previous.notes=s.notes; previous.shirtAssetId=s.shirtAssetId; previous.pantsAssetId=s.pantsAssetId
    previous.createdAt=tonumber(previous.createdAt) or s.createdAt
    previous.updatedAt=os.time()
    previous.sessionLock.expiresAt=os.time()+Config.SessionLockSeconds
    return previous
   end)
  end)
  if ok and typeof(result)=="table" and typeof(result.sessionLock)=="table" and result.sessionLock.jobId==OWNER then return true end
  task.wait(attempt*1.5)
 end
 return false
end
function Service:Renew(player)
 if not self.Profiles[player] then return false end
 local ok,result=pcall(function()
  return Store:UpdateAsync("u_"..player.UserId,function(previous)
   if typeof(previous)~="table" or typeof(previous.sessionLock)~="table" or previous.sessionLock.jobId~=OWNER then return nil end
   previous.sessionLock.expiresAt=os.time()+Config.SessionLockSeconds
   return previous
  end)
 end)
 return ok and typeof(result)=="table" and typeof(result.sessionLock)=="table" and result.sessionLock.jobId==OWNER
end
function Service:Release(player)
 if not self.Profiles[player] or not self:Save(player) then return false end
 local ok,result=pcall(function()
  return Store:UpdateAsync("u_"..player.UserId,function(previous)
   if typeof(previous)~="table" or typeof(previous.sessionLock)~="table" or previous.sessionLock.jobId~=OWNER then return nil end
   previous.sessionLock=nil
   return previous
  end)
 end)
 if ok and typeof(result)=="table" and (typeof(result.sessionLock)~="table" or result.sessionLock.jobId~=OWNER) then
  self.Profiles[player]=nil
  player:SetAttribute("ProfileReady",false)
  return true
 end
 return false
end
function Service:UpdateNotes(player,notes)
 local p=self.Profiles[player]
 if not p or typeof(notes)~="string" then return false end
 p.notes=string.sub(string.gsub(notes,"\r",""),1,Config.MaxNotesLength)
 return true
end
function Service:AllocateStat(player,key)
 local p=self.Profiles[player]
 if not p or typeof(key)~="string" then return false,"Perfil indisponível." end
 local valid=false
 for _,def in ipairs(Config.StatDefinitions) do if def.key==key then valid=true break end end
 if not valid then return false,"Atributo inválido." end
 if p.statPoints<1 then return false,"Você não possui pontos disponíveis." end
 if (p.stats[key] or 1)>=Config.MaxStatValue then return false,"Limite do atributo atingido." end
 p.stats[key]=(p.stats[key] or 1)+1
 p.statPoints-=1
 applyAttributes(player,p)
 return true
end
function Service:AddExperience(player,amount)
 local p=self.Profiles[player]
 amount=integer(amount,1,1000000000,0)
 if not p or amount<=0 then return false end
 local oldLevel=levelFor(p.totalXP)
 p.totalXP+=amount
 local newLevel=levelFor(p.totalXP)
 if newLevel>oldLevel then
  p.statPoints+=(newLevel-oldLevel)*Config.StatPointsPerLevel
  player:SetAttribute("LevelUpFrom",oldLevel)
  player:SetAttribute("LevelUpTo",newLevel)
  player:SetAttribute("LevelUpAt",workspace:GetServerTimeNow())
 end
 player:SetAttribute("ExperienceGained",amount)
 player:SetAttribute("ExperienceAt",workspace:GetServerTimeNow())
 applyAttributes(player,p)
 return true
end
function Service:ApplyOutfit(player,shirtId,pantsId)
 local p=self.Profiles[player]
 if not p then return false,"Perfil indisponível." end
 shirtId=integer(shirtId,0,2147483647,-1); pantsId=integer(pantsId,0,2147483647,-1)
 if shirtId<0 or pantsId<0 then return false,"IDs numéricos inválidos." end
 local character=player.Character
 local humanoid=character and character:FindFirstChildOfClass("Humanoid")
 if not humanoid then return false,"Personagem indisponível." end
 local ok,err=pcall(function()
  local description=Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
  if shirtId>0 then description.Shirt=shirtId end
  if pantsId>0 then description.Pants=pantsId end
  humanoid:ApplyDescriptionAsync(description)
 end)
 if not ok then return false,"Não foi possível aplicar as roupas: "..tostring(err) end
 p.shirtAssetId=shirtId; p.pantsAssetId=pantsId
 return true
end
function Service:ApplySavedOutfit(player)
 local p=self.Profiles[player]
 if not p or (p.shirtAssetId==0 and p.pantsAssetId==0) then return true end
 return self:ApplyOutfit(player,p.shirtAssetId,p.pantsAssetId)
end
return Service
