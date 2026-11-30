-- Sistemas fundamentais da Etapa 2. Recompensas e validações são exclusivamente server-side.
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local C=require(ReplicatedStorage:WaitForChild("KorczakItemCatalog"))
local G={}
local function owns(p,id) for _,v in ipairs(p.inventory) do if v.itemId==id and v.quantity>0 then return true end end return false end
function G.DeriveStats(p)
 local s=p.stats or {}; local r={Strength=s.Strength or 1,Defense=s.Defense or 1,Vitality=s.Vitality or 1,Agility=s.Agility or 1,Energy=s.Energy or 1}
 for _,id in pairs(p.equipment or {}) do local d=C.Items[id]; if d and d.stats then for k,v in pairs(d.stats) do r[k]=(r[k] or 0)+v end end end
 r.MaxHealth=100+r.Vitality*12+r.Defense*2
 r.MaxEnergy=100+r.Energy*15
 r.DamageMultiplier=1+r.Strength*.015
 r.DamageReduction=math.clamp(r.Defense*.003,0,.65)
 r.MoveSpeed=math.clamp(16+r.Agility*.08,16,24)
 r.EnergyRegeneration=2+r.Energy*.08
 return r
end
function G.ApplyStats(player,p)
 local r=G.DeriveStats(p); for k,v in pairs(r) do player:SetAttribute("Derived_"..k,v) end
 local h=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
 if h then local old=h.MaxHealth; h.MaxHealth=r.MaxHealth; h.Health=math.min(r.MaxHealth,h.Health+math.max(0,r.MaxHealth-old)) end
 return r
end
function G.CatalogSnapshot()
 local r={items={},skills={},missions={},achievements={},rarities=C.Rarities}
 for id,v in pairs(C.Items) do r.items[id]={name=v.name,category=v.category,slot=v.slot,rarity=v.rarity,level=v.level,price=v.price,stats=v.stats,description=v.description} end
 for id,v in pairs(C.Skills) do r.skills[id]={name=v.name,level=v.level,cost=v.cost,energy=v.energy,cooldown=v.cooldown,power=v.power,description=v.description} end
 for id,v in pairs(C.Missions) do r.missions[id]={title=v.title,description=v.description,target=v.target,reward=v.reward} end
 for id,v in pairs(C.Achievements) do r.achievements[id]={name=v.name,description=v.description} end
 return r
end
function G.Purchase(player,P,id)
 local p=P.Profiles[player]; local d=C.Items[id]
 if not p or not d or not d.price or (player:GetAttribute("Level") or 1)<d.level then return false,"Item indisponível para seu nível." end
 if owns(p,id) and d.category~="Consumable" and d.category~="Material" then return false,"Você já possui este item." end
 if not P:SpendCurrency(player,"Gold",d.price) then return false,"Ouro insuficiente." end
 if not P:AddItem(player,{itemId=id,name=d.name,category=d.category,rarity=d.rarity,quantity=1}) then P:AddCurrency(player,"Gold",d.price); return false,"Inventário cheio." end
 return true,"Compra realizada."
end
function G.Equip(player,P,id)
 local p=P.Profiles[player]; local d=C.Items[id]
 if not p or not d or not d.slot or not owns(p,id) then return false,"Item não equipável." end
 if (player:GetAttribute("Level") or 1)<d.level then return false,"Nível insuficiente." end
 if not P:EquipItem(player,id,d.slot) then return false,"Não foi possível equipar." end
 G.ApplyStats(player,p); return true,"Equipamento atualizado."
end
function G.Unequip(player,P,slot)
 local p=P.Profiles[player]; if not p or not P:UnequipItem(player,slot) then return false,"Espaço inválido." end
 G.ApplyStats(player,p); return true,"Equipamento removido."
end
function G.Use(player,P,id)
 local p=P.Profiles[player]; local d=C.Items[id]; local h=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
 if not p or not d or d.category~="Consumable" or not owns(p,id) then return false,"Consumível indisponível." end
 if not h or h.Health>=h.MaxHealth then return false,"Sua vida já está completa." end
 if not P:RemoveItem(player,id,1) then return false,"Item indisponível." end
 h.Health=math.min(h.MaxHealth,h.Health+d.heal); return true,"Poção utilizada."
end
function G.UnlockSkill(player,P,id)
 local p=P.Profiles[player]; local d=C.Skills[id]
 if not p or not d or (player:GetAttribute("Level") or 1)<d.level then return false,"Nível insuficiente." end
 if table.find(p.unlockedSkills,id) then return false,"Habilidade já desbloqueada." end
 if not P:SpendCurrency(player,"Gold",d.cost) then return false,"Ouro insuficiente." end
 P:UnlockSkill(player,id); return true,"Habilidade desbloqueada."
end
function G.AssignSkill(player,P,slot,id)
 local p=P.Profiles[player]; if not p or not C.Skills[id] or not table.find(p.unlockedSkills,id) then return false,"Habilidade indisponível." end
 if not P:SetActiveSkill(player,slot,id) then return false,"Espaço inválido." end
 return true,"Atalho atualizado."
end
function G.ClaimMission(player,P,id)
 local p=P.Profiles[player]; local d=C.Missions[id]; if not p or not d then return false,"Missão inválida." end
 local record; for _,v in ipairs(p.missions) do if v.id==id then record=v break end end
 if not record or record.status~="COMPLETED" or table.find(p.claimedMissions,id) then return false,"Missão não concluída ou já resgatada." end
 local r=d.reward
 if r.itemId and not owns(p,r.itemId) and #p.inventory>=(200) then return false,"Inventário cheio. Libere um espaço antes de resgatar." end
 if r.itemId and not C.Items[r.itemId] then return false,"A recompensa da missão está indisponível." end
 table.insert(p.claimedMissions,id)
 if r.Gold then P:AddCurrency(player,"Gold",r.Gold) end
 if r.Gems then P:AddCurrency(player,"Gems",r.Gems) end
 if r.XP then P:AddExperience(player,r.XP) end
 if r.itemId then local item=C.Items[r.itemId]; if item then P:AddItem(player,{itemId=r.itemId,name=item.name,category=item.category,rarity=item.rarity,quantity=r.itemQuantity or 1}) end end
 P:RecordActivity(player,"Missão","Resgatou "..d.title); return true,"Recompensa recebida."
end

function G.StartMission(player,P,id)
 local p=P.Profiles[player]; local d=C.Missions[id]
 if not p or not d then return false,"Missão indisponível." end
 for _,m in ipairs(p.missions) do if m.id==id then return false,"Esta missão já foi iniciada." end end
 local ok=P:SetMission(player,{id=id,title=d.title,description=d.description,progress=0,target=d.target,status="ACTIVE"})
 if not ok then return false,"Não foi possível iniciar a missão." end
 return true,"Missão iniciada."
end
function G.ProgressMission(player,P,id,amount)
 local p=P.Profiles[player]; if not p or typeof(id)~="string" or typeof(amount)~="number" or amount%1~=0 or amount<1 or amount>1000 then return false end
 for _,m in ipairs(p.missions) do
  if m.id==id and m.status=="ACTIVE" then
   local progress=math.min(m.target,m.progress+amount)
   return P:SetMission(player,{id=m.id,title=m.title,description=m.description,progress=progress,target=m.target,status=progress>=m.target and "COMPLETED" or "ACTIVE"})
  end
 end
 return false
end
function G.CheckAchievements(player,P)
 local p=P.Profiles[player]; if not p then return end
 local level=player:GetAttribute("Level") or 1
 if level>=2 then G.UnlockAchievement(player,P,"first_level") end
 if level>=10 then G.UnlockAchievement(player,P,"level_10") end
 if #p.inventory>=10 then G.UnlockAchievement(player,P,"collector") end
end

function G.RollDrop(tableId,rng) return C.RollDrop(tableId,rng) end
function G.GrantDrop(player,P,tableId,rng)
 local drop=C.RollDrop(tableId,rng); local d=drop and C.Items[drop.itemId]
 if not d then return false end
 return P:AddItem(player,{itemId=drop.itemId,name=d.name,category=d.category,rarity=d.rarity,quantity=drop.quantity})
end
function G.UnlockAchievement(player,P,id)
 local p=P.Profiles[player]; local d=C.Achievements[id]; if not p or not d then return false end
 local ok,added=P:AddAchievement(player,id)
 if ok and added and d.reward then P:AddCurrency(player,"Gold",d.reward) end
 return ok and added
end
return G
