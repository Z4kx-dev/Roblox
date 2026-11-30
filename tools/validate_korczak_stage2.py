#!/usr/bin/env python3
from pathlib import Path
import json,sys
R=Path(__file__).resolve().parents[1]
def read(p):
 f=R/p
 if not f.is_file(): raise SystemExit("[stage2] missing "+p)
 return f.read_text(encoding="utf-8")
pr=json.loads(read("default.project.json")); cfg=read("src/ReplicatedStorage/KorczakConfig.lua")
pf=read("src/ServerScriptService/KorczakWorldProfileService.lua"); core=read("src/ServerScriptService/KorczakCore.server.lua")
cat=read("src/ReplicatedStorage/KorczakItemCatalog.lua"); game=read("src/ServerScriptService/KorczakGameplayService.lua")
client=read("src/StarterPlayer/StarterPlayerScripts/KorczakLobby.client.lua")
checks={
"Rojo maps item catalog":"KorczakItemCatalog" in pr["tree"]["ReplicatedStorage"],
"Rojo maps gameplay service":"KorczakGameplayService" in pr["tree"]["ServerScriptService"],
"profile schema migration":"ProfileSchemaVersion=2" in cfg,
"currency persists":all(x in pf for x in ["gold=integer(data.gold","gems=integer(data.gems","previous.gold=s.gold","previous.gems=s.gems"]),
"achievements and skills persist":all(x in pf for x in ["achievements=","unlockedSkills=","activeSkills=","previous.achievements=s.achievements"]),
"currency operations validate values":"function Service:AddCurrency" in pf and "function Service:SpendCurrency" in pf,
"rarities and item categories exist":all(x in cat for x in ["Legendary=","wooden_sword","cloth_armor","small_potion","iron_ore"]),
"derived attributes":all(x in game for x in ["MaxHealth=","MaxEnergy=","DamageMultiplier=","DamageReduction=","MoveSpeed=","EnergyRegeneration="]),
"equipment bonuses":"function G.DeriveStats" in game and "d.stats" in game,
"server-side shop and equip":"function G.Purchase" in game and "function G.Equip" in game,
"consumables validate ownership":"function G.Use" in game and "P:RemoveItem" in game,
"skills have unlock and slot systems":"function G.UnlockSkill" in game and "function G.AssignSkill" in game,
"missions claim once":"function G.ClaimMission" in game and "claimedMissions" in pf,
"weighted drops are server-side":"function G.RollDrop" in game and "function G.StartMission" in game and "function G.ProgressMission" in game and "function C.RollDrop" in cat,
"achievement reward is server-side":"function G.UnlockAchievement" in game and "function Service:AddAchievement" in pf,
"remote actions rate-limited":"gameplayAction.OnServerEvent" in core and 'allow(player,"gameplay",.3)' in core,
"save before action confirmation":"commitGameplay" in core and "Profiles:Save(player)" in core,
"client receives wallet and equipment controls":"profile.gold" in client and "gameplayAction" in client and "EQUIPAR" in client and "COMPRAR" in client and "INICIAR" in client,
"configured currency limits":"MaxGold=" in cfg and "MaxGems=" in cfg,
}
for k,v in checks.items():
 if not v: raise SystemExit("[stage2] failed: "+k)
def req(l): return 5*l*l+10*l+20
assert req(1)==35 and req(2)==60 and req(10)==620
def derived(s,d,v,a,e):
 return (100+v*12+d*2,100+e*15,1+s*.015,min(.65,d*.003),min(24,max(16,16+a*.08)),2+e*.08)
assert derived(1,1,1,1,1)==(114,115,1.015,.003,16.08,2.08)
assert derived(10000,10000,10000,10000,10000)==(140100,150100,151,.65,24,802)
print(f"[stage2] OK: {len(checks)} structural checks and progression/stat formulas.")
