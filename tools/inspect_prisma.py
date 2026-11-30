#!/usr/bin/env python3
"""Extract Prisma3D project payloads for animation conversion inspection."""
from pathlib import Path
from zipfile import ZipFile, BadZipFile
from io import BytesIO
import json

root = Path(".")
out = Path("prisma-inspection")
out.mkdir(exist_ok=True)
report = []

for source in sorted(root.glob("*.prisma")):
    raw = source.read_bytes()
    entry = {"source": source.name, "size": len(raw)}
    target = out / source.stem.replace(" ", "_")
    target.mkdir(exist_ok=True)
    # Prisma3D exports use a nonstandard first signature byte (0x60K)
    # while the remaining structure is a standard ZIP local-file header.
    if raw.startswith(b"\x60K\x03\x04"):
        raw = b"PK" + raw[1:]
        entry["header_repaired_for_reading"] = True
    try:
        with ZipFile(BytesIO(raw)) as archive:
            members = []
            for info in archive.infolist():
                members.append({"path": info.filename, "size": info.file_size})
                if info.is_dir():
                    continue
                dest = target / info.filename
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(archive.read(info))
            entry["archive"] = True
            entry["members"] = members
    except (BadZipFile, OSError, RuntimeError) as exc:
        entry["archive"] = False
        entry["error"] = str(exc)
        entry["signature"] = source.read_bytes()[:32].hex()
    report.append(entry)

(out / "manifest.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
