#!/usr/bin/env python3
"""Structural and regression checks for the Ilha do Horizonte Rojo project."""
from pathlib import Path
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "default.project.json"

def fail(message: str) -> None:
    print(f"[validate] ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)

try:
    project = json.loads(PROJECT.read_text(encoding="utf-8"))
except Exception as exc:
    fail(f"default.project.json is invalid: {exc}")

for required in (
    "src/ServerScriptService/IslandWorld.server.lua",
    "src/ServerScriptService/GiveCombat.server.lua",
    "src/StarterPlayer/StarterPlayerScripts/IslandHUD.client.lua",
    "src/StarterPlayer/StarterPlayerScripts/Combat.client.lua",
    "src/StarterPlayer/StarterPlayerScripts/CombatHUD.client.lua",
    "src/StarterPlayer/StarterPlayerScripts/CombatFeedback.client.lua",
    "src/StarterPlayer/StarterPlayerScripts/Movement.client.lua",
    "src/StarterPlayer/StarterPlayerScripts/CombatAnimationData.lua",
):
    path = ROOT / required
    if not path.is_file():
        fail(f"required project file is missing: {required}")
    try:
        path.read_text(encoding="utf-8")
    except UnicodeDecodeError as exc:
        fail(f"invalid UTF-8 in {required}: {exc}")

world = (ROOT / "src/ServerScriptService/IslandWorld.server.lua").read_text(encoding="utf-8")
combat = (ROOT / "src/ServerScriptService/GiveCombat.server.lua").read_text(encoding="utf-8")
hud = (ROOT / "src/StarterPlayer/StarterPlayerScripts/IslandHUD.client.lua").read_text(encoding="utf-8")

readme = (ROOT / "README.md").read_text(encoding="utf-8")

fragment_block = re.search(
    r"local fragmentPositions\\s*=\\s*{(.*?)\\n}",
    world,
    flags=re.DOTALL,
)
river_block = re.search(
    r"local riverPoints\\s*=\\s*{(.*?)\\n}",
    world,
    flags=re.DOTALL,
)

checks = {
    "profile loading gate": 'GetAttribute("ProfileReady")' in world and 'SetAttribute("ProfileReady", true)' in combat,
    "persistent profile allowlist": "PERSISTED_PREFIXES" in combat and '"NPCRelation_"' in combat,
    "atomic per-session profile lock": "SESSION_LOCK_SECONDS" in combat and "UpdateAsync" in combat and "sessionLock" in combat,
    "profile lock renewal and release": "SESSION_RENEW_INTERVAL" in combat and "releaseSessionLock" in combat,
    "safe profile failure behavior": 'player:Kick("Não foi possível carregar seus dados com segurança.' in combat,
    "retrying profile writes": "for attempt = 1, 3 do" in combat and "task.wait(attempt * 1.5)" in combat,
    "persistent quest fragments": "IslandQuest_map_Fragment_" in world,
    "terrain-aware fragment placement": fragment_block is not None and "groundHeight(" in fragment_block.group(1) and "Vector3.new(-220,28,-120)" not in world,
    "persistent cave crystals": "IslandQuest_light_Crystal_" in world,
    "persistent unique treasure claims": "IslandClaim_CaveChest" in world and "IslandClaim_Duck" in world,
    "saved economy": "Gold = true" in combat and 'GetAttribute("Gold")==nil' in world,
    "lake basin and waterfall alignment": "local lakeGround=groundHeight(315,-300)" in world and "lakeGround+3" in world,
    "river reaches offshore": river_block is not None and "groundHeight(0,690)" in river_block.group(1),
    "secondary island terrain alignment": "secondaryGroundHeight" in world and "secondaryGroundHeight(220,815)+2.5" in world,
    "protected settlement vegetation": "inSettlementArea" in world and "not inSettlementArea(data[1],data[2])" in world,
    "NPC pathfinding": "PathfindingService:CreatePath" in world and "setNpcPath(record)" in world,
    "terrestrial animal pathfinding": "setAnimalPath(animal)" in world and "animal.pathWaypoints" in world,
    "mobile HUD layout": "updateResponsiveLayout" in hud and "ViewportSize" in hud,
    "exploration journal": "FieldJournal" in hud and "IslandDiscoveries" in hud,
    "documentation reflects persisted resources": "recursos, caches, fragmentos, cristais e contratos são registrados" in readme.lower(),
    "documentation discloses live-test limits": "não substitui testes de jogabilidade" in readme.lower(),
}
for label, passed in checks.items():
    if not passed:
        fail(f"integration check failed: {label}")

print(f"[validate] OK: project '{project.get('name', 'unnamed')}', {len(checks)} regression checks, required Luau files present.")
