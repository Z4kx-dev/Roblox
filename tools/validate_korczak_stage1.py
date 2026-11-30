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
client=read("src/StarterPlayer/StarterPlayerScripts/KorczakLobby.client.lua")
server_tree=project["tree"]["ServerScriptService"]
client_tree=project["tree"]["StarterPlayer"]["StarterPlayerScripts"]
checks={
 "ReplicatedStorage mapeado":"ReplicatedStorage" in project["tree"],
 "somente scripts da etapa 1 no ServerScriptService":"KorczakCore.server.lua" in server_tree and "KorczakWorldProfileService.lua" in server_tree and "$path" not in server_tree,
 "somente lobby ativo no cliente":"KorczakLobby.client.lua" in client_tree and "$path" not in client_tree,
 "modo Lobby explícito":'RuntimeMode="Lobby"' in config,
 "DataStore exclusivo do mundo":"KorczakWorld_Profile_v1" in config and "GetDataStore(Config.WorldDataStore)" in profile,
 "bloqueio atômico de sessão":"UpdateAsync" in profile and "sessionLock" in profile,
 "renovação e liberação de bloqueio":"function Service:Renew" in profile and "function Service:Release" in profile,
 "autosave configurado":"AutosaveInterval" in config and "function Service:Save" in profile,
 "perfil contém XP, atributos e notas":"totalXP" in profile and "statPoints" in profile and "function Service:UpdateNotes" in profile,
 "distribuição de atributos validada no servidor":"function Service:AllocateStat" in profile and "allocateStat.OnServerEvent" in core,
 "avatar real R15 e imobilizado":"CharacterAutoLoads=false" in core and "root.Anchored=true" in core and "CharacterRigType" in core,
 "customização de roupa salva":"function Service:ApplyOutfit" in profile and "shirtAssetId" in profile and "pantsAssetId" in profile,
 "interface possui cinco áreas":all(x in client for x in ["Personagem","Inventário","Anotações","Objetivos","Missões"]),
 "câmera de apresentação":"CameraType.Scriptable" in client and "RenderStepped" in client,
 "layout responsivo":"ViewportSize" in client and "local function layout()" in client,
 "remotes de perfil":all(x in core for x in ["LobbyGetProfile","LobbySaveNotes","LobbyAllocateStat","LobbyApplyOutfit"]),
}
for name,ok in checks.items():
 if not ok: fail(name)
print(f"[korczak-stage1] OK: {len(checks)} verificações estruturais.")
