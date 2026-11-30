-- Catálogo autoritativo do Korczak World.
local C={}
C.Rarities={Common={label="Comum",weight=6000},Uncommon={label="Incomum",weight=2500},Rare={label="Raro",weight=1000},Epic={label="Épico",weight=400},Legendary={label="Lendário",weight=100}}
C.Items={
 wooden_sword={name="Espada de Madeira",category="Weapon",slot="Weapon",rarity="Common",level=1,price=100,stats={Strength=2},description="Arma inicial"},
 cloth_armor={name="Armadura de Tecido",category="Armor",slot="Armor",rarity="Common",level=1,price=120,stats={Defense=2,Vitality=1},description="Proteção leve"},
 copper_ring={name="Anel de Cobre",category="Accessory",slot="Accessory1",rarity="Uncommon",level=3,price=180,stats={Agility=1,Energy=1},description="Acessório equilibrado"},
 small_potion={name="Poção de Vida",category="Consumable",rarity="Common",level=1,price=35,heal=35,description="Recupera 35 de vida"},
 large_potion={name="Poção Grande",category="Consumable",rarity="Uncommon",level=8,price=100,heal=100,description="Recupera 100 de vida"},
 iron_ore={name="Minério de Ferro",category="Material",rarity="Common",level=1,description="Material de aprimoramento"},
 monster_core={name="Núcleo de Monstro",category="Material",rarity="Rare",level=5,description="Núcleo energético"},
}
C.Skills={
 impact_basic={name="Impacto Básico",level=1,cost=0,energy=8,cooldown=1.2,power=1,description="Golpe concentrado"},
 heavy_strike={name="Golpe Pesado",level=5,cost=250,energy=22,cooldown=5,power=1.8,description="Ataque de alto impacto"},
 arcane_burst={name="Explosão Arcana",level=12,cost=700,energy=35,cooldown=8,power=2.4,description="Descarga de energia"},
}
C.Missions={
 first_steps={title="Primeiros Passos",description="Prepare-se para a jornada",target=1,reward={Gold=50,XP=100}},
 field_training={title="Treinamento de Campo",description="Conclua cinco atividades de combate",target=5,reward={Gold=150,XP=300,itemId="small_potion",itemQuantity=2}},
}
C.Achievements={
 first_level={name="A Jornada Começa",description="Alcance o nível 2",reward=50},
 level_10={name="Em Ascensão",description="Alcance o nível 10",reward=250},
 collector={name="Colecionador",description="Obtenha 10 itens diferentes",reward=100},
}
C.DropTables={
 BasicEnemy={{itemId="small_potion",weight=35,min=1,max=1},{itemId="iron_ore",weight=55,min=1,max=2},{itemId="monster_core",weight=10,min=1,max=1}},
 EliteEnemy={{itemId="small_potion",weight=20,min=1,max=2},{itemId="iron_ore",weight=45,min=2,max=4},{itemId="monster_core",weight=35,min=1,max=2}},
}
function C.RollDrop(id,rng)
 local t=C.DropTables[id]; if not t then return nil end
 rng=rng or Random.new(); local total=0
 for _,v in ipairs(t) do total+=v.weight end
 local n=rng:NextInteger(1,total)
 for _,v in ipairs(t) do n-=v.weight if n<=0 then return {itemId=v.itemId,quantity=rng:NextInteger(v.min,v.max)} end end
end
return C
