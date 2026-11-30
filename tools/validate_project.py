#!/usr/bin/env python3
"""Fast structural checks for the Ilha do Horizonte Rojo project."""
from pathlib import Path
import json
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

checks = {
    "profile loading gate": 'GetAttribute("ProfileReady")' in world and 'SetAttribute("ProfileReady", true)' in combat,
    "persistent profile allowlist": "PERSISTED_PREFIXES" in combat and '"NPCRelation_"' in combat,
    "persistent quest fragments": "IslandQuest_map_Fragment_" in world,
    "persistent cave crystals": "IslandQuest_light_Crystal_" in world,
    "persistent unique treasure claims": "IslandClaim_CaveChest" in world and "IslandClaim_Duck" in world,
    "saved economy": 'Gold = true' in combat and 'GetAttribute("Gold")==nil' in world,
    "mobile HUD layout": "updateResponsiveLayout" in hud and "ViewportSize" in hud,
    "exploration journal": "FieldJournal" in hud and "IslandDiscoveries" in hud,
}
for label, passed in checks.items():
    if not passed:
        fail(f"integration check failed: {label}")

print(f"[validate] OK: project '{project.get('name', 'unnamed')}', {len(checks)} integration checks, required Luau files present.")
