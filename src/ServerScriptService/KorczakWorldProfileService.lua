-- Perfil exclusivo do Korczak World. Não compartilha dados com outros mundos.
local Players=game:GetService("Players")
local DataStoreService=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local Config=require(ReplicatedStorage:WaitForChild("KorczakConfig"))
local Store=DataStoreService:GetDataStore(Config.WorldDataStore)
local OWNER=game.JobId~="" and game.JobId or HttpService:GenerateGUID(false)
local Service={Profiles=setmetatable({}, {__mode="k"}),Saving=setmetatable({}, {__mode="k"})}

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
local function safeText(value,limit,default)
 if typeof(value)~="string" then return default or "" end
 local ok,length=pcall(utf8.len,value)
 if not ok or not length then return string.sub(value,1,limit) end
 if length<=limit then return value end
 local nextByte=utf8.offset(value,limit+1)
 return nextByte and string.sub(value,1,nextByte-1) or value
end
local function sanitizeProgressList(data)
 local result={}
 if typeof(data)~="table" then return result end
 for _,entry in ipairs(data) do
  if #result>=100 then break end
  if typeof(entry)=="table" and typeof(entry.id)=="string" and #entry.id>0 then
   local status=entry.status
   if status~="ACTIVE" and status~="COMPLETED" and status~="FAILED" then status="ACTIVE" end
   table.insert(result,{
    id=safeText(entry.id,80),title=safeText(entry.title,120,"Sem título"),
    description=safeText(entry.description,300),progress=integer(entry.progress,0,1000000,0),
    target=integer(entry.target,1,1000000,1),status=status,
   })
  end
 end
 return result
end
local function sanitizeInventory(data)
 local result={}
 if typeof(data)~="table" then return result end
 for _,entry in ipairs(data) do
  if #result>=200 then break end
  if typeof(entry)=="table" and typeof(entry.itemId)=="string" and #entry.itemId>0 then
   table.insert(result,{
    itemId=safeText(entry.itemId,80),name=safeText(entry.name,100,"Item"),
    category=safeText(entry.category,40,"Misc"),rarity=safeText(entry.rarity,30,"Common"),
    quantity=integer(entry.quantity,1,9999,1),
   })
  end
 end
 return result
end
local function sanitizeEquipment(data)
 local result={}
 if typeof(data)~="table" then return result end
 for _,slot in ipairs({"Weapon","Armor","Accessory1","Accessory2"}) do
  if typeof(data[slot])=="string" then result[slot]=safeText(data[slot],80) end
 end
 return result
end
local function sanitizeHistory(data)
 local result={}
 if typeof(data)~="table" then return result end
 for _,entry in ipairs(data) do
  if #result>=40 then break end
  if typeof(entry)=="table" and typeof(entry.message)=="string" then
   table.insert(result,{at=integer(entry.at,0,9007199254740000,os.time()),
    category=safeText(entry.category,32,"Geral"),message=safeText(entry.message,140)})
  end
 end
 return result
end
local function cloneRecords(records)
 local result={}
 for _,entry in ipairs(records or {}) do table.insert(result,table.clone(entry)) end
 return result
end
local function validPositiveInteger(value,maximum)
 local n=tonumber(value)
 if not n or n~=n or n==math.huge or n==-math.huge or n<1 or n>maximum or n%1~=0 then return nil end
 return n
end
local function validAssetId(value)
 local n=tonumber(value)
 if not n or n~=n or n==math.huge or n==-math.huge or n<0 or n>2147483647 or n%1~=0 then return nil end
 return n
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
 local notes=safeText(data.notes,Config.MaxNotesLength)
 local inventory=sanitizeInventory(data.inventory)
 local equipment=sanitizeEquipment(data.equipment)
 for slot,itemId in pairs(equipment) do
  local exists=false
  for _,item in ipairs(inventory) do if item.itemId==itemId then exists=true break end end
  if not exists then equipment[slot]=nil end
 end
 return {
  schemaVersion=Config.ProfileSchemaVersion,worldId=Config.GameId,userId=userId,
  totalXP=integer(data.totalXP,0,9007199254740000,0),
  statPoints=integer(data.statPoints,0,1000000,0),stats=stats,notes=notes,
  shirtAssetId=integer(data.shirtAssetId,0,2147483647,0),
  pantsAssetId=integer(data.pantsAssetId,0,2147483647,0),
  inventory=inventory,equipment=equipment,
  objectives=sanitizeProgressList(data.objectives),missions=sanitizeProgressList(data.missions),
  history=sanitizeHistory(data.history),
  gold=integer(data.gold,0,Config.MaxGold or 2000000000,0),gems=integer(data.gems,0,Config.MaxGems or 2000000000,0),
  achievements=(function() local r={} if typeof(data.achievements)=="table" then for _,v in ipairs(data.achievements) do if typeof(v)=="string" and #r<200 then table.insert(r,safeText(v,80)) end end end return r end)(),
  unlockedSkills=(function() local r={} if typeof(data.unlockedSkills)=="table" then for _,v in ipairs(data.unlockedSkills) do if typeof(v)=="string" and #r<100 then table.insert(r,safeText(v,80)) end end end if not table.find(r,"impact_basic") then table.insert(r,"impact_basic") end return r end)(),
  activeSkills=(function() local r={} if typeof(data.activeSkills)=="table" then for i=1,4 do local v=data.activeSkills[i] if typeof(v)=="string" then r[i]=safeText(v,80) end end end if not r[1] then r[1]="impact_basic" end return r end)(),
  claimedMissions=(function() local r={} if typeof(data.claimedMissions)=="table" then for _,v in ipairs(data.claimedMissions) do if typeof(v)=="string" and #r<100 then table.insert(r,safeText(v,80)) end end end return r end)(),
  processedReceipts=(function() local r={} if typeof(data.processedReceipts)=="table" then for _,v in ipairs(data.processedReceipts) do if typeof(v)=="string" and #r<1000 then table.insert(r,safeText(v,100)) end end end return r end)(),
  settings=(function() local d=typeof(data.settings)=="table" and data.settings or {}; return {Blur=d.Blur==true,HideHeader=d.HideHeader==true,ReducedEffects=d.ReducedEffects==true} end)(),
  worlds=(function()
   local ids={"OuterPirates","GrimoireKiller","KorczakWorld","KorczakSouls","SoulsHunter"}
   local result={}
   for _,id in ipairs(ids) do
    local source=typeof(data.worlds)=="table" and typeof(data.worlds[id])=="table" and data.worlds[id] or {}
    result[id]={
     inventory=sanitizeInventory(source.inventory),equipment=sanitizeEquipment(source.equipment),
     missions=sanitizeProgressList(source.missions),objectives=sanitizeProgressList(source.objectives),
     notes=safeText(source.notes,Config.MaxNotesLength),history=sanitizeHistory(source.history),
     achievements=(function() local r={} if typeof(source.achievements)=="table" then for _,v in ipairs(source.achievements) do if typeof(v)=="string" and #r<200 then table.insert(r,safeText(v,80)) end end end return r end)(),
     claimedMissions=(function() local r={} if typeof(source.claimedMissions)=="table" then for _,v in ipairs(source.claimedMissions) do if typeof(v)=="string" and #r<100 then table.insert(r,safeText(v,80)) end end end return r end)(),
    }
   end
   if typeof(data.worlds)~="table" then
    result.KorczakWorld={inventory=inventory,equipment=equipment,missions=sanitizeProgressList(data.missions),
     objectives=sanitizeProgressList(data.objectives),notes=notes,history=sanitizeHistory(data.history),
     achievements={},claimedMissions={}}
   end
   return result
  end)(),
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
  shirtAssetId=p.shirtAssetId,pantsAssetId=p.pantsAssetId,
  inventory=cloneRecords(p.inventory),equipment=table.clone(p.equipment),
  objectives=cloneRecords(p.objectives),missions=cloneRecords(p.missions),history=cloneRecords(p.history),
  gold=p.gold or 0,gems=p.gems or 0,achievements=table.clone(p.achievements or {}),
  unlockedSkills=table.clone(p.unlockedSkills or {"impact_basic"}),activeSkills=table.clone(p.activeSkills or {"impact_basic"}),
  claimedMissions=table.clone(p.claimedMissions or {}),settings=table.clone(p.settings or {}),worlds=(function() local w=table.clone(p.worlds or {}) local k=table.clone(w.KorczakWorld or {}) k.inventory=cloneRecords(p.inventory); k.equipment=table.clone(p.equipment); k.missions=cloneRecords(p.missions); k.objectives=cloneRecords(p.objectives); k.notes=p.notes; k.history=cloneRecords(p.history); k.achievements=table.clone(p.achievements or {}); k.claimedMissions=table.clone(p.claimedMissions or {}); w.KorczakWorld=k; return w end)()}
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
 while self.Saving[player] do task.wait(.05) end
 local p=self.Profiles[player]
 if not p then return false end
 self.Saving[player]=true
 p.worlds=p.worlds or {}
 p.worlds.KorczakWorld={inventory=p.inventory,equipment=p.equipment,missions=p.missions,objectives=p.objectives,notes=p.notes,history=p.history,achievements=p.achievements,claimedMissions=p.claimedMissions}
 local s=normalize(p,player.UserId)
 local saved=false
 for attempt=1,3 do
  local ok,result=pcall(function()
   return Store:UpdateAsync("u_"..player.UserId,function(previous)
    if typeof(previous)~="table" or typeof(previous.sessionLock)~="table" or previous.sessionLock.jobId~=OWNER then return nil end
    previous.schemaVersion=s.schemaVersion; previous.worldId=s.worldId; previous.userId=s.userId
    previous.totalXP=s.totalXP; previous.statPoints=s.statPoints; previous.stats=s.stats
    previous.notes=s.notes; previous.shirtAssetId=s.shirtAssetId; previous.pantsAssetId=s.pantsAssetId
    previous.inventory=s.inventory; previous.equipment=s.equipment
    previous.objectives=s.objectives; previous.missions=s.missions; previous.history=s.history
    previous.gold=s.gold; previous.gems=s.gems; previous.achievements=s.achievements
    previous.unlockedSkills=s.unlockedSkills; previous.activeSkills=s.activeSkills; previous.claimedMissions=s.claimedMissions
    previous.worlds=s.worlds; previous.processedReceipts=s.processedReceipts; previous.settings=s.settings
    previous.createdAt=tonumber(previous.createdAt) or s.createdAt
    previous.updatedAt=os.time()
    previous.sessionLock.expiresAt=os.time()+Config.SessionLockSeconds
    return previous
   end)
  end)
  if ok and typeof(result)=="table" and typeof(result.sessionLock)=="table" and result.sessionLock.jobId==OWNER then
   saved=true
   break
  end
  task.wait(attempt*1.5)
 end
 self.Saving[player]=nil
 return saved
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
 p.notes=safeText(string.gsub(notes,"\r",""),Config.MaxNotesLength)
 return true
end
function Service:UpdateWorldNotes(player,worldId,notes)
 local p=self.Profiles[player]
 local valid={OuterPirates=true,GrimoireKiller=true,KorczakSouls=true,SoulsHunter=true}
 if not p or not valid[worldId] or typeof(notes)~="string" then return false end
 p.worlds=p.worlds or {}
 p.worlds[worldId]=p.worlds[worldId] or {inventory={},equipment={},missions={},objectives={},notes="",history={},achievements={},claimedMissions={}}
 p.worlds[worldId].notes=safeText(string.gsub(notes,"\r",""),Config.MaxNotesLength)
 return true
end
function Service:UpdateSetting(player,key,value)
 local p=self.Profiles[player]
 local valid={Blur=true,HideHeader=true,ReducedEffects=true}
 if not p or not valid[key] or typeof(value)~="boolean" then return false end
 p.settings=p.settings or {Blur=false,HideHeader=false,ReducedEffects=false}
 p.settings[key]=value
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
 amount=validPositiveInteger(amount,1000000000)
 if not p or not amount then return false end
 local oldLevel=levelFor(p.totalXP)
 local maxTotal=0
 for level=1,Config.MaxLevel-1 do maxTotal+=xpRequired(level) end
 local oldTotal=p.totalXP
 p.totalXP=math.min(maxTotal,p.totalXP+amount)
 amount=p.totalXP-oldTotal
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
function Service:RecordActivity(player,category,message)
 local p=self.Profiles[player]
 if not p then return false end
 table.insert(p.history,1,{at=os.time(),category=safeText(category,32,"Geral"),message=safeText(message,140)})
 while #p.history>40 do table.remove(p.history) end
 return true
end
function Service:AddItem(player,item)
 local p=self.Profiles[player]
 if not p or typeof(item)~="table" or typeof(item.itemId)~="string" or #item.itemId<1 or #item.itemId>80 then return false end
 local quantity=validPositiveInteger(item.quantity or 1,9999)
 if not quantity then return false end
 for _,existing in ipairs(p.inventory) do
  if existing.itemId==item.itemId then
   existing.quantity=math.min(9999,existing.quantity+quantity)
   self:RecordActivity(player,"Inventário","Recebeu "..existing.name.." x"..quantity)
   return true
  end
 end
 if #p.inventory>=(Config.MaxInventorySlots or 200) then return false end
 table.insert(p.inventory,{itemId=item.itemId,name=safeText(item.name,100,"Item"),
  category=safeText(item.category,40,"Misc"),rarity=safeText(item.rarity,30,"Common"),quantity=quantity})
 self:RecordActivity(player,"Inventário","Recebeu "..safeText(item.name,100,"Item").." x"..quantity)
 return true
end
function Service:RemoveItem(player,itemId,quantity)
 local p=self.Profiles[player]
 if not p or typeof(itemId)~="string" then return false end
 quantity=validPositiveInteger(quantity or 1,9999)
 if not quantity then return false end
 for index,item in ipairs(p.inventory) do
  if item.itemId==itemId then
   if item.quantity<quantity then return false end
   item.quantity-=quantity
   if item.quantity<=0 then
    table.remove(p.inventory,index)
    for slot,equippedId in pairs(p.equipment) do if equippedId==itemId then p.equipment[slot]=nil end end
   end
   self:RecordActivity(player,"Inventário","Removeu "..item.name.." x"..quantity)
   return true
  end
 end
 return false
end
function Service:EquipItem(player,itemId,slot)
 local p=self.Profiles[player]
 local validSlot=slot=="Weapon" or slot=="Armor" or slot=="Accessory1" or slot=="Accessory2"
 if not p or not validSlot or typeof(itemId)~="string" then return false end
 local found=false
 for _,item in ipairs(p.inventory) do if item.itemId==itemId then found=true break end end
 if not found then return false end
 p.equipment[slot]=itemId
 self:RecordActivity(player,"Equipamento","Equipou um item no espaço "..slot)
 return true
end
function Service:UnequipItem(player,slot)
 local p=self.Profiles[player]
 if not p or (slot~="Weapon" and slot~="Armor" and slot~="Accessory1" and slot~="Accessory2") then return false end
 p.equipment[slot]=nil
 self:RecordActivity(player,"Equipamento","Removeu o equipamento "..slot)
 return true
end
local function upsertProgress(list,record)
 if typeof(record)~="table" or typeof(record.id)~="string" or #record.id<1 or #record.id>80 then return false end
 local status=record.status
 if status~="ACTIVE" and status~="COMPLETED" and status~="FAILED" then status="ACTIVE" end
 local normalized={id=record.id,title=safeText(record.title,120,"Sem título"),
  description=safeText(record.description,300),progress=integer(record.progress,0,1000000,0),
  target=integer(record.target,1,1000000,1),status=status}
 for index,entry in ipairs(list) do if entry.id==record.id then list[index]=normalized; return true end end
 if #list>=100 then return false end
 table.insert(list,normalized)
 return true
end
function Service:SetObjective(player,record)
 local p=self.Profiles[player]; if not p or not upsertProgress(p.objectives,record) then return false end
 self:RecordActivity(player,"Objetivo","Atualizou: "..safeText(record.title,100,"Objetivo"))
 return true
end
function Service:SetMission(player,record)
 local p=self.Profiles[player]; if not p or not upsertProgress(p.missions,record) then return false end
 self:RecordActivity(player,"Missão","Atualizou: "..safeText(record.title,100,"Missão"))
 return true
end

function Service:AddCurrency(player,currency,amount)
 local p=self.Profiles[player]; amount=validPositiveInteger(amount,1000000000)
 if not p or not amount or (currency~="Gold" and currency~="Gems") then return false end
 local key=currency=="Gold" and "gold" or "gems"
 local cap=currency=="Gold" and (Config.MaxGold or 2000000000) or (Config.MaxGems or 2000000000)
 p[key]=math.min(cap,(p[key] or 0)+amount)
 self:RecordActivity(player,"Economia","Recebeu "..amount.." "..currency)
 return true
end
function Service:SpendCurrency(player,currency,amount)
 local p=self.Profiles[player]; amount=validPositiveInteger(amount,1000000000)
 if not p or not amount or (currency~="Gold" and currency~="Gems") then return false end
 local key=currency=="Gold" and "gold" or "gems"
 if (p[key] or 0)<amount then return false end
 p[key]-=amount
 self:RecordActivity(player,"Economia","Gastou "..amount.." "..currency)
 return true
end
function Service:GrantGemProduct(player,amount,purchaseId)
 local p=self.Profiles[player]
 amount=validPositiveInteger(amount,1000000)
 if not p or not amount or typeof(purchaseId)~="string" or #purchaseId<1 or #purchaseId>100 then return false end
 p.processedReceipts=p.processedReceipts or {}
 if table.find(p.processedReceipts,purchaseId) then return true end
 p.gems=math.min(Config.MaxGems or 2000000000,(p.gems or 0)+amount)
 table.insert(p.processedReceipts,purchaseId)
 while #p.processedReceipts>1000 do table.remove(p.processedReceipts,1) end
 self:RecordActivity(player,"Loja","Recebeu "..amount.." gemas")
 return self:Save(player)
end
function Service:UnlockSkill(player,id)
 local p=self.Profiles[player]
 if not p or typeof(id)~="string" or #id>80 then return false end
 if table.find(p.unlockedSkills,id) then return true end
 table.insert(p.unlockedSkills,id); return true
end
function Service:SetActiveSkill(player,slot,id)
 local p=self.Profiles[player]
 if not p or typeof(slot)~="number" or slot%1~=0 or slot<1 or slot>4 or typeof(id)~="string" or not table.find(p.unlockedSkills,id) then return false end
 p.activeSkills[slot]=id; return true
end
function Service:AddAchievement(player,id)
 local p=self.Profiles[player]
 if not p or typeof(id)~="string" or #id>80 then return false,false end
 if table.find(p.achievements,id) then return true,false end
 if #p.achievements>=200 then return false,false end
 table.insert(p.achievements,id); self:RecordActivity(player,"Conquista","Desbloqueou "..id); return true,true
end

function Service:ApplyOutfit(player,shirtId,pantsId)
 local p=self.Profiles[player]
 if not p then return false,"Perfil indisponível." end
 shirtId=validAssetId(shirtId); pantsId=validAssetId(pantsId)
 if shirtId==nil or pantsId==nil then return false,"IDs numéricos inteiros não negativos são obrigatórios." end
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
