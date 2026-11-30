#!/usr/bin/env python3
"""Extract Prisma3D project payloads for animation conversion inspection."""
from pathlib import Path
from zipfile import ZipFile, BadZipFile
import json

root = Path(".")
out = Path("prisma-inspection")
out.mkdir(exist_ok=True)
report = []

for source in sorted(root.glob("*.prisma")):
    entry = {"source": source.name, "size": source.stat().st_size}
    target = out / source.stem.replace(" ", "_")
    target.mkdir(exist_ok=True)
    try:
        with ZipFile(source) as archive:
            members = []
            for info in archive.infolist():
                name = Path(info.filename).name
                members.append({"path": info.filename, "size": info.file_size})
                if info.is_dir():
                    continue
                # Preserve the project payload and small metadata/text assets.
                if name.lower().endswith((".proj", ".pclip", ".meta", ".json", ".xml", ".txt")):
                    dest = target / name
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(archive.read(info))
            entry["archive"] = True
            entry["members"] = members
    except BadZipFile:
        entry["archive"] = False
        entry["signature"] = source.read_bytes()[:32].hex()
    report.append(entry)

(out / "manifest.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
