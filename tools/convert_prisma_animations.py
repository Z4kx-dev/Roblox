#!/usr/bin/env python3
"""Convert original Prisma3D .prisma animation clips into Roblox R15 curves.

The .prisma container is a ZIP archive with a one-byte nonstandard signature.
Its .pclip/.pobject payloads are MessagePack with a four-byte Prisma header.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
from zipfile import ZipFile, BadZipFile
from io import BytesIO

import msgpack

ROOT = Path(".")
INSPECTION = ROOT / "prisma-inspection"
OUTPUT = ROOT / "src/StarterPlayer/StarterPlayerScripts/CombatAnimationData.lua"

# Timeline windows are the actual authored action segments inside the source
# projects. The punch/kick projects contain a preceding static setup at 1.5s.
CLIP_SPECS = {
    "jab": ("jab", 1.5, 2.4),
    "direto": ("direto", 1.5, 2.1),
    "chute": ("chute_(1)", 1.5, 2.0),
    "dash": ("Dash", 0.0, 1.0),
    # This extra project is the transition into the default combat stance.
    "combate": ("combate", 0.0, 1.5),
    "corrida": ("corrida", None, None),
    "andarcombate": ("andarcombate", None, None),
    "corrercombate": ("corrercombate_", None, None),
    "dashlado": ("Dashlado", None, None),
    "dashtras": ("dashtras", None, None),
}
BONE_NAMES = {
    "Root", "LowerTorso", "UpperTorso", "Head",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}
REQUIRED_ACTIONS = {
    "jab", "direto", "chute", "dash", "combate",
    "corrida", "andarcombate", "corrercombate", "dashlado", "dashtras",
}


def unpack_prisma(project_name: str):
    project_dir = INSPECTION / project_name
    object_files = list(project_dir.rglob("*.pobject"))
    if len(object_files) != 1:
        raise RuntimeError(f"{project_name}: expected one .pobject, found {len(object_files)}")
    object_root = msgpack.unpackb(object_files[0].read_bytes()[4:], raw=False, strict_map_key=False)
    id_to_name = {}
    object_properties = {}
    for item in object_root[1]:
        if not isinstance(item, list) or len(item) < 3:
            continue
        object_id, object_name, components = item[:3]
        id_to_name[object_id] = object_name
        if object_name not in BONE_NAMES:
            continue
        for component in components or []:
            if not isinstance(component, list) or len(component) < 2 or component[0] != "PTransform":
                continue
            for prop in component[1]:
                if isinstance(prop, list) and len(prop) > 1:
                    try:
                        object_properties.setdefault(object_name, {})[prop[0]] = json.loads(prop[1])
                    except (TypeError, ValueError):
                        pass
    return id_to_name, object_properties


def sample_curve(keys, time):
    if not keys:
        return 0.0, 0.0
    if time <= keys[0][0]:
        return keys[0][1], 0.0
    if time >= keys[-1][0]:
        return keys[-1][1], 0.0
    for left, right in zip(keys, keys[1:]):
        if left[0] <= time <= right[0]:
            span = right[0] - left[0]
            if span <= 0:
                return right[1], 0.0
            u = (time - left[0]) / span
            u2, u3 = u * u, u * u * u
            value = (
                (2*u3 - 3*u2 + 1) * left[1]
                + (u3 - 2*u2 + u) * span * left[3]
                + (-2*u3 + 3*u2) * right[1]
                + (u3 - u2) * span * right[2]
            )
            derivative = (
                ((6*u2 - 6*u) / span) * left[1]
                + (3*u2 - 4*u + 1) * left[3]
                + ((-6*u2 + 6*u) / span) * right[1]
                + (3*u2 - 2*u) * right[2]
            )
            return value, derivative
    return keys[-1][1], 0.0


def crop_curve(raw_keys, start, end):
    keys = sorted(raw_keys, key=lambda key: key[0])
    if not keys:
        return []

    def exact_key(time):
        return next((key for key in keys if abs(key[0] - time) < 1e-6), None)

    result = []
    first = exact_key(start)
    if first:
        result.append([0.0, first[1], first[2], first[3]])
    else:
        value, tangent = sample_curve(keys, start)
        result.append([0.0, value, tangent, tangent])

    for key in keys:
        if start + 1e-6 < key[0] < end - 1e-6:
            result.append([key[0] - start, key[1], key[2], key[3]])

    last = exact_key(end)
    if last:
        result.append([end - start, last[1], last[2], last[3]])
    else:
        value, tangent = sample_curve(keys, end)
        result.append([end - start, value, tangent, tangent])

    deduplicated = []
    for key in result:
        if deduplicated and abs(deduplicated[-1][0] - key[0]) < 1e-7:
            deduplicated[-1] = key
        else:
            deduplicated.append(key)
    return deduplicated


def lua_number(value):
    value = float(value)
    if abs(value) < 5e-10:
        value = 0.0
    return format(value, ".9g")


def to_lua(value, indent=0):
    prefix = "    " * indent
    if isinstance(value, dict):
        if not value:
            return "{}"
        entries = []
        for key, item in value.items():
            lua_key = key if key.isidentifier() else "[" + json.dumps(key, ensure_ascii=False) + "]"
            entries.append("    " * (indent + 1) + lua_key + " = " + to_lua(item, indent + 1))
        return "{\n" + ",\n".join(entries) + "\n" + prefix + "}"
    if isinstance(value, list):
        return "{}" if not value else "{" + ", ".join(to_lua(item, indent + 1) for item in value) + "}"
    if isinstance(value, float):
        return lua_number(value)
    if isinstance(value, int):
        return str(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    raise TypeError(f"Cannot serialize {type(value)} to Lua")


def main():
    generated = {}
    summary = {}

    for action, (project_name, start, end) in CLIP_SPECS.items():
        id_to_name, _ = unpack_prisma(project_name)
        clip_files = list((INSPECTION / project_name).rglob("*.pclip"))
        if len(clip_files) != 1:
            raise RuntimeError(f"{project_name}: expected one .pclip, found {len(clip_files)}")
        clip = msgpack.unpackb(clip_files[0].read_bytes()[4:], raw=False, strict_map_key=False)
        # Locomotion and directional dash projects use their complete authored
        # timeline. Determine its exact bounds from every keyed channel.
        if start is None or end is None:
            timeline = [
                key[0]
                for track in clip[2].values()
                for channel in track[0]
                if channel and channel[0]
                for key in channel[0]
                if key[0] > -100
            ]
            if not timeline:
                raise RuntimeError(f"{action}: no animation keyframes found")
            timeline = sorted(set(timeline))
            # The final authored key is an unwanted trailing hold in these two
            # clips. End playback at the preceding keyframe instead.
            if action in {"corrida", "dashtras"}:
                if len(timeline) < 2:
                    raise RuntimeError(f"{action}: not enough keyframes to trim the final frame")
                timeline = timeline[:-1]
            start, end = timeline[0], timeline[-1]
        if end <= start:
            raise RuntimeError(f"{action}: invalid animation range {start}..{end}")
        joints = {}

        for track_name, track in clip[2].items():
            object_id, property_name = track_name.split("/", 1)
            joint_name = id_to_name.get(object_id)
            if joint_name not in BONE_NAMES:
                continue
            property_key = {
                "transform.localEulerAnglesHint": "r",
                "transform.localPosition": "p",
            }.get(property_name)
            if property_key is None:
                continue

            channels = []
            for channel in track[0]:
                raw_keys = channel[0] if channel and channel[0] else []
                channels.append(crop_curve(raw_keys, start, end))
            if any(channels):
                joints.setdefault(joint_name, {})[property_key] = channels

        curve_count = sum(len(channels) for properties in joints.values() for channels in properties.values())
        key_count = sum(len(channel) for properties in joints.values()
                        for channels in properties.values() for channel in channels)
        if len(joints) < 10 or curve_count < 60 or key_count < 100:
            raise RuntimeError(
                f"{action}: suspiciously incomplete conversion "
                f"(joints={len(joints)}, curves={curve_count}, keys={key_count})"
            )
        generated[action] = {"duration": end - start, "joints": joints}
        summary[action] = {
            "source": project_name + ".prisma",
            "timeline_start": start,
            "timeline_end": end,
            "duration": end - start,
            "joints": len(joints),
            "curves": curve_count,
            "keys": key_count,
        }

    # Defender.prisma contains a saved static pose in its .pobject, not a
    # .pclip. Preserve those authored Euler rotations as the held block pose.
    _, defender_objects = unpack_prisma("Defender")
    defender_pose = {}
    for joint_name, properties in defender_objects.items():
        euler = properties.get("localEulerAnglesHint")
        if euler:
            defender_pose[joint_name] = [
                euler.get("x", 0.0), euler.get("y", 0.0), euler.get("z", 0.0)
            ]
    if len(defender_pose) < 15:
        raise RuntimeError(f"Defender: incomplete static pose ({len(defender_pose)} bones)")
    generated["defender"] = defender_pose
    summary["defender"] = {
        "source": "Defender.prisma",
        "kind": "static_pose",
        "bones": len(defender_pose),
    }

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    lua = (
        "-- Generated from the original Prisma3D .prisma projects. Do not hand-edit.\n"
        "-- Curves: {time, value, inTangent, outTangent}; rotations are degrees.\n"
        "return " + to_lua(generated) + "\n"
    )
    OUTPUT.write_text(lua, encoding="utf-8")
    (INSPECTION / "animation-summary.json").write_text(
        json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    print(f"Generated {OUTPUT} ({len(lua)} bytes)")


if __name__ == "__main__":
    main()
