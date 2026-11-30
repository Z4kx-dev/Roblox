#!/usr/bin/env python3
"""Inspect Prisma3D archive headers and extract unencrypted project payloads."""
from pathlib import Path
from zipfile import ZipFile, BadZipFile
from io import BytesIO
import json

out = Path("prisma-inspection")
out.mkdir(exist_ok=True)
report = []
for source in sorted(Path(".").glob("*.prisma")):
    raw = source.read_bytes()
    entry = {"source": source.name, "size": len(raw), "signature": raw[:32].hex()}
    # Repair the nonstandard ZIP signature byte wherever a local/central
    # ZIP record appears. Do not alter compressed payload data.
    repaired = raw.replace(b"\x60K\x03\x04", b"PK\x03\x04").replace(b"\x60K\x01\x02", b"PK\x01\x02")
    entry["signature_repairs"] = (len(raw) - len(repaired)) * -1 if len(repaired) != len(raw) else 0
    target = out / source.stem.replace(" ", "_")
    target.mkdir(exist_ok=True)
    try:
        with ZipFile(BytesIO(repaired)) as archive:
            members = []
            for info in archive.infolist():
                members.append({"path": info.filename, "size": info.file_size,
                                "flags": info.flag_bits, "compress_type": info.compress_type,
                                "crc": info.CRC})
                if info.is_dir():
                    continue
                dest = target / info.filename
                dest.parent.mkdir(parents=True, exist_ok=True)
                try:
                    dest.write_bytes(archive.read(info))
                    members[-1]["extracted"] = True
                except Exception as exc:
                    members[-1]["extraction_error"] = str(exc)
            entry["archive"] = True
            entry["members"] = members
    except (BadZipFile, OSError, RuntimeError) as exc:
        entry["archive"] = False
        entry["error"] = str(exc)
    report.append(entry)
(out / "manifest.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps(report, indent=2))
