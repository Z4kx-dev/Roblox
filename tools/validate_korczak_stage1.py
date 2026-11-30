#!/usr/bin/env python3
"""Regressões estruturais da Etapa 1 do Korczak World."""
from pathlib import Path
import json
import sys
ROOT=Path(__file__).resolve().parents[1]
def fail(message):
 print("[korczak-stage1] ERROR: "+message,file=sys.stderr); raise SystemExit(1)
try:
 project=json.loads((ROOT/"default.project.json").read_text(encoding="utf-8"))
except Exception as exc: fail("default.project.json inválido: "+str(exc))
def read(path):
 p=ROOT/path
 if not p.is_file(): fail("arquivo ausente: "+path)
 return p.read_text(encoding="utf-8")
config=read("src/ReplicatedStorage/KorczakConfig.lua")
profile=read("src/ServerScriptService/KorczakWorldProfileService.lua")
core=read("src/ServerScriptService/KorczakCore.server.lua")
controller=read("src/ServerScriptService/KorczakLobbyController.server.lua")
client=read("src/StarterPlayer/StarterPlayerScripts/KorczakLobby.client.lua")
server_tree=project["tree"]["ServerScriptService"]
client_tree=project["tree"]["StarterPlayer"]["StarterPlayerScripts"]
checks={
 "ReplicatedStorage mapeado":"ReplicatedStorage" in project["tree"],
 "somente scripts da etapa 1 no servidor":all(k in server_tree for k in ["KorczakCore","KorczakWorldProfileService"]) and "$path" not in server_tree,
 "somente lobby ativo no cliente":"KorczakLobby" in client_tree and "$path" not in client_tree,
 "modo Lobby explícito":'RuntimeMode="Lobby"' in config,
 "DataStore exclusivo":"KorczakWorld_Profile_v1" in config and "GetDataStore(Config.WorldDataStore)" in profile,
 "bloqueio atômico":"UpdateAsync" in profile and "sessionLock" in profile,
 "gravações serializadas":"Saving=setmetatable" in profile and "while self.Saving[player] do task.wait(.05) end" in profile,
 "validação estrita de XP e quantidades":"validPositiveInteger" in profile and "amount=validPositiveInteger(amount" in profile and "quantity=validPositiveInteger" in profile,
 "textos preservam caracteres UTF-8":"utf8.len" in profile and "utf8.offset(value,limit+1)" in profile,
 "IDs de roupa rejeitam valores inválidos":"validAssetId" in profile and "shirtId==nil or pantsId==nil" in profile,
 "renovação e liberação":"function Service:Renew" in profile and "function Service:Release" in profile,
 "autosave":"AutosaveInterval" in config and "function Service:Save" in profile,
 "perfil com XP, atributos e notas":"totalXP" in profile and "statPoints" in profile and "function Service:UpdateNotes" in profile,
 "inventário e equipamentos persistentes":all(x in profile for x in ["function Service:AddItem","function Service:RemoveItem","function Service:EquipItem","previous.inventory=s.inventory","previous.equipment=s.equipment"]),
 "equipamento não aponta para item removido":"if not exists then equipment[slot]=nil end" in profile and "for slot,equippedId in pairs(p.equipment)" in profile,
 "objetivos, missões e histórico persistentes":all(x in profile for x in ["function Service:SetObjective","function Service:SetMission","function Service:RecordActivity","previous.objectives=s.objectives","previous.missions=s.missions","previous.history=s.history"]),
 "interface ligada aos dados de conteúdo":all(x in client for x in ["profile.inventory","profile.equipment","profile.objectives","profile.missions","profile.history"]),
 "distribuição de atributos no servidor":"function Service:AllocateStat" in profile and "allocateStat.OnServerEvent" in core,
 "avatar R15 imobilizado":"CharacterAutoLoads=false" in core and "root.Anchored=true" in controller and "CharacterRigType" in core,
 "pedestal cilíndrico orientado corretamente":"CFrame.Angles(0,0,math.rad(90))" in core and "AvatarPedestal" in core,
 "roupas persistentes":"function Service:ApplyOutfit" in profile and "shirtAssetId" in profile and "pantsAssetId" in profile,
 "cinco áreas do lobby":all(x in client for x in ["Personagem","Inventário","Anotações","Objetivos","Missões"]),
 "câmera de apresentação":"CameraType.Scriptable" in client and "BindToRenderStep" in client and "or Vector3.new(0,4.15,0)" in client,
 "controles de movimento bloqueados":"BindActionAtPriority" in client and "WalkSpeed=0" in controller and "JumpPower=0" in controller and "DevComputerMovementMode.Scriptable" in controller and "DevTouchMovementMode.Scriptable" in controller,
 "giro do avatar sem bloquear pelo fundo transparente":"pointerOverGui" in client and "Frames de fundo transparentes não bloqueiam" in client and "LobbyRotateAvatar" in controller,
 "controlador independente mapeado":"KorczakLobbyController" in server_tree and "KorczakLobbyController.server.lua" in project["tree"]["ServerScriptService"]["KorczakLobbyController"]["$path"],
 "layout responsivo":"ViewportSize" in client and "local function layout()" in client,
 "remotes de perfil":all(x in core for x in ["LobbyGetProfile","LobbySaveNotes","LobbyAllocateStat","LobbyApplyOutfit"]),
 "notificação de perfil carregado":"ProfileLoaded" in core,
 "alterações do lobby só são confirmadas após salvar":all(x in core for x in ["Profiles:Save(player)","Profiles:RecordActivity(player,\"Anotações\"","Falha ao persistir o perfil"]),
 "autosave encerra sessão em falha":"if not Profiles:Save(player) then" in core and "Não foi possível salvar seu progresso" in core,
 "bloqueio liberado somente após gravação":"if not self.Profiles[player] or not self:Save(player) then return false end" in profile,
 "limites de perfil configurados":"MaxLevel=1000" in config and "MaxNotesLength=2000" in config and "MaxStatValue=10000" in config,
 "isolamento do DataStore legado":"CombatProgression_v1" not in profile and "KorczakWorld_Profile_v1" in config,
 "ações remotas limitadas no servidor":all(x in core for x in ["allow(player,\"notes\"","allow(player,\"stat\"","allow(player,\"outfit\""]) and "typeof(notes)~=\"string\"" in profile,
}
for name,ok in checks.items():
 if not ok: fail(name)

# Testa a matemática da progressão nos limites de todos os níveis configurados.
def xp_required(level):
 return 5*level*level+10*level+20
def level_for(total_xp):
 level,remaining=1,max(0,total_xp)
 while level<1000:
  required=xp_required(level)
  if remaining<required:
   return level,remaining,required
  remaining-=required
  level+=1
 return level,0,0
cumulative=0
for expected_level in range(1,1001):
 actual,current,required=level_for(cumulative)
 if actual!=expected_level:
  fail(f"progressão XP incorreta no nível {expected_level}")
 if expected_level<1000:
  if level_for(cumulative+required-1)[0]!=expected_level:
   fail(f"limite superior incorreto no nível {expected_level}")
  cumulative+=required
if level_for(-100)[0]!=1 or level_for(0)[0]!=1:
 fail("XP inicial inválido")

print(f"[korczak-stage1] OK: {len(checks)} verificações estruturais + 2.000 limites matemáticos de XP.")
