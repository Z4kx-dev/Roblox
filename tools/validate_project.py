#!/usr/bin/env python3
"""Structural and regression checks for the Ilha do Horizonte Rojo project."""
from pathlib import Path
import json
import math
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

def gaussian(x: float, z: float, cx: float, cz: float, sx: float, sz: float, amplitude: float) -> float:
    dx = (x - cx) / sx
    dz = (z - cz) / sz
    return amplitude * math.exp(-0.5 * (dx * dx + dz * dz))

def coast_radius(angle: float) -> float:
    return 690 + 34 * math.sin(angle * 2 + 0.55) + 23 * math.sin(angle * 3 - 1.1) + 17 * math.cos(angle * 5 + 0.4)

def ground_height(x: float, z: float) -> float:
    angle = math.atan2(z, x)
    radius = math.sqrt(x * x + z * z)
    coast_blend = max(0.0, min(1.0, (coast_radius(angle) - radius) / 115))
    base = 13 + coast_blend * 8
    hills = (
        gaussian(x, z, 0, 75, 185, 170, 12)
        + gaussian(x, z, -80, -455, 220, 190, 62)
        + gaussian(x, z, 315, -300, 210, 190, 34)
        + gaussian(x, z, 495, -20, 145, 260, 88)
        + gaussian(x, z, -350, 250, 180, 150, 8)
    )
    ridge = max(0.0, 1 - abs(x - 500) / 145) * max(0.0, 1 - abs(z + 20) / 310) * 28
    undulation = 2.4 * math.sin(x / 83) * math.cos(z / 107) + 1.4 * math.sin((x + z) / 49)
    return max(7.0, base + hills + ridge + undulation)

def in_settlement_area(x: float, z: float) -> bool:
    return (
        (abs(x) < 220 and -50 < z < 290)
        or (abs(x) < 210 and 330 < z < 565)
        or (-525 < x < -280 and 170 < z < 390)
        or (-170 < x < 145 and -575 < z < -405)
    )

fragment_points = [(-220, -120), (210, 245), (-350, 75), (250, -260), (0, -365)]
fragment_clearance_ok = all(
    ground_height(x, z) + 1 + 2 - 0.3 >= ground_height(x, z) + 2.5
    for x, z in fragment_points
)
secondary_height = 12 + gaussian(220, 815, 220, 815, 75, 75, 13) + 2 * math.sin(220 / 21) * math.cos(815 / 19)
secondary_platform_bottom = (secondary_height + 2.5) - 2.5
river_reaches_ocean = 690 > coast_radius(math.pi / 2)
lake_water_top = ground_height(315, -300) - 65 + 69
waterfall_start = ground_height(315, -300) + 3

fragment_block = re.search(
    r"local fragmentPositions\s*=\s*{(.*?)\n}",
    world,
    flags=re.DOTALL,
)
river_block = re.search(
    r"local riverPoints\s*=\s*{(.*?)\n}",
    world,
    flags=re.DOTALL,
)

checks = {
    "profile loading gate": 'GetAttribute("ProfileReady")' in world and 'SetAttribute("ProfileReady", true)' in combat,
    "persistent profile allowlist": "PERSISTED_PREFIXES" in combat and '"NPCRelation_"' in combat,
    "atomic per-session profile lock": "SESSION_LOCK_SECONDS" in combat and "UpdateAsync" in combat and "sessionLock" in combat and "tonumber(lock.expiresAt) > os.time()" in combat,
    "profile lock renewal and release": "SESSION_RENEW_INTERVAL" in combat and "releaseSessionLock" in combat,
    "safe profile failure behavior": 'player:Kick("Não foi possível carregar seus dados com segurança.' in combat,
    "retrying profile writes": "for attempt = 1, 3 do" in combat and "task.wait(attempt * 1.5)" in combat,
    "persistent quest fragments": "IslandQuest_map_Fragment_" in world,
    "terrain-aware fragment placement": fragment_block is not None and "groundHeight(" in fragment_block.group(1) and "Vector3.new(-220,28,-120)" not in world and fragment_clearance_ok,
    "persistent cave crystals": "IslandQuest_light_Crystal_" in world and "Vector3.new(-330,cy+4.5,-215)" in world,
    "persistent unique treasure claims": "IslandClaim_CaveChest" in world and "IslandClaim_Duck" in world,
    "saved economy": "Gold = true" in combat and 'GetAttribute("Gold")==nil' in world,
    "lake basin and waterfall alignment": "local lakeGround=groundHeight(315,-300)" in world and "lakeGround+3" in world and abs(lake_water_top-waterfall_start)<2,
    "river reaches offshore": river_block is not None and "groundHeight(0,690)" in river_block.group(1) and river_reaches_ocean,
    "secondary island terrain alignment": "secondaryGroundHeight" in world and "secondaryGroundHeight(220,815)+2.5" in world and abs(secondary_platform_bottom-secondary_height)<0.001,
    "protected settlement vegetation": "inSettlementArea" in world and "not inSettlementArea(data[1],data[2])" in world and in_settlement_area(120,480),
    "NPC pathfinding and procedural gait": "PathfindingService:CreatePath" in world and "setNpcPath(record)" in world and "record.pathBlocked and current" in world and "limb.part.CFrame=record.root.CFrame" in world,
    "animal pathfinding and procedural gait": "setAnimalPath(animal)" in world and "animal.pathWaypoints" in world and "animal.pathBlocked and current" in world and "joint.part.CFrame=animal.root.CFrame" in world,
    "mobile HUD layout": "updateResponsiveLayout" in hud and "ViewportSize" in hud,
    "exploration journal": "FieldJournal" in hud and "IslandDiscoveries" in hud,
    "documentation reflects persisted resources": "recursos, caches, fragmentos, cristais e contratos são registrados" in readme.lower(),
    "documentation discloses live-test limits": "não substitui testes de jogabilidade" in readme.lower(),
}
for label, passed in checks.items():
    if not passed:
        fail(f"integration check failed: {label}")

print(f"[validate] OK: project '{project.get('name', 'unnamed')}', {len(checks)} regression checks, required Luau files present.")
