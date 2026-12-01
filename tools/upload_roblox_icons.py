#!/usr/bin/env python3
"""Upload PNG lobby icons through Roblox Open Cloud Assets API."""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ICON_DIR = ROOT / "assets" / "icons"
OUTPUT = ROOT / "src" / "ReplicatedStorage" / "KorczakIconAssets.lua"
UNIVERSE_ID = os.environ.get("ROBLOX_UNIVERSE_ID", "").strip()
CREATOR_USER_ID = 2892452075
API_KEY = os.environ.get("ROBLOX_API_KEY", "").strip()
ICONS = {
    "Perfil": "Perfil.png",
    "Inventario": "Inventario.png",
    "Missoes": "Missoes.png",
    "Objetivos": "Objetivos.png",
    "Anotacoes": "Anotacoes.png",
    "Config": "Config.png",
    "Esmeraldas": "Esmeraldas.png",
    "Comprar": "Comprar.png",
}

def http_json(url, method="GET", data=None, headers=None):
    req = urllib.request.Request(url, data=data, method=method, headers=headers or {})
    try:
        with urllib.request.urlopen(req, timeout=35) as response:
            raw = response.read()
            return json.loads(raw.decode("utf-8")) if raw else {}
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", "replace")
        raise RuntimeError(f"Roblox API HTTP {exc.code}: {detail}") from exc

def inspect_api_key():
    # Diagnóstico seguro: nunca imprime nem retorna o segredo da chave.
    result = http_json(
        "https://apis.roblox.com/api-keys/v1/introspect",
        method="POST",
        data=json.dumps({"apiKey": API_KEY}).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    scopes = result.get("scopes") or []
    asset_scope = next((scope for scope in scopes if scope.get("name") == "asset"), None)
    print("Diagnóstico da chave Roblox:")
    print(f"  authorizedUserId: {result.get('authorizedUserId', 'não informado')}")
    print(f"  enabled: {result.get('enabled', 'não informado')}")
    print(f"  expired: {result.get('expired', 'não informado')}")
    if asset_scope:
        print(f"  asset operations: {asset_scope.get('operations', [])}")
        print(f"  asset userIds: {asset_scope.get('userIds', [])}")
        print(f"  asset groupIds: {asset_scope.get('groupIds', [])}")
    else:
        print("  asset scope: AUSENTE")
    return result

def get_creator():
    # ID informado pelo proprietário do projeto; evita depender do endpoint
    # público de jogos, que pode omitir os dados do criador.
    return {"userId": CREATOR_USER_ID}

def existing_ids():
    if not OUTPUT.exists():
        return {}
    source = OUTPUT.read_text(encoding="utf-8")
    return {key: value for key, value in re.findall(r'([A-Za-z]+)\s*=\s*"([0-9]+)"', source)}

def upload_one(key, filename, creator):
    path = ICON_DIR / filename
    if not path.is_file():
        raise RuntimeError(f"PNG ausente: {path}")
    boundary = "----RobloxAssetUploadBoundary7MA4YWxkTrZu0gW"
    metadata = {
        "assetType": "Image",
        "displayName": f"Korczak World - {key}",
        "description": f"Ícone da interface do lobby Korczak World ({key}).",
        "creationContext": {"creator": creator},
    }
    file_bytes = path.read_bytes()
    body = bytearray()
    body.extend((f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n").encode())
    body.extend(json.dumps(metadata, ensure_ascii=False).encode("utf-8"))
    body.extend((f"\r\n--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{filename}\"\r\nContent-Type: image/png\r\n\r\n").encode())
    body.extend(file_bytes)
    body.extend((f"\r\n--{boundary}--\r\n").encode())
    result = http_json(
        "https://apis.roblox.com/assets/v1/assets",
        method="POST",
        data=bytes(body),
        headers={"x-api-key": API_KEY, "Content-Type": f"multipart/form-data; boundary={boundary}"},
    )
    operation = result.get("path", "")
    if not operation:
        raise RuntimeError(f"Roblox não retornou uma operação de upload para {filename}: {result}")
    operation_url = "https://apis.roblox.com/assets/v1/" + operation
    for _ in range(45):
        status = http_json(operation_url, headers={"x-api-key": API_KEY})
        if status.get("done"):
            if status.get("error"):
                raise RuntimeError(f"Falha ao processar {filename}: {status['error']}")
            asset = status.get("response") or {}
            asset_path = asset.get("path", "")
            asset_id = asset.get("assetId")
            if not asset_id and asset_path.startswith("assets/"):
                asset_id = asset_path.rsplit("/", 1)[-1]
            if not asset_id:
                raise RuntimeError(f"Upload concluído sem Asset ID para {filename}: {status}")
            return str(asset_id)
        time.sleep(2)
    raise RuntimeError(f"Tempo esgotado aguardando processamento de {filename}.")

def main():
    if not API_KEY or not UNIVERSE_ID:
        raise RuntimeError("ROBLOX_API_KEY e ROBLOX_UNIVERSE_ID são obrigatórios.")
    key_info = inspect_api_key()
    if key_info.get("enabled") is False or key_info.get("expired") is True:
        raise RuntimeError("A chave Roblox está desativada ou expirada.")
    asset_scope = next((scope for scope in (key_info.get("scopes") or []) if scope.get("name") == "asset"), None)
    if not asset_scope or "write" not in (asset_scope.get("operations") or []):
        raise RuntimeError("A chave atual não possui o escopo asset:write. Ative Assets > Write na própria chave.")
    allowed_users = asset_scope.get("userIds") or []
    if allowed_users and "*" not in allowed_users and str(CREATOR_USER_ID) not in [str(value) for value in allowed_users]:
        raise RuntimeError(f"A chave não permite criar assets para o usuário {CREATOR_USER_ID}. Inclua esse criador nas permissões da chave.")
    current = existing_ids()
    missing = [key for key in ICONS if not current.get(key)]
    if missing:
        creator = get_creator()
        for key in missing:
            print(f"Enviando {ICONS[key]}...")
            current[key] = upload_one(key, ICONS[key], creator)
            print(f"{key}: {current[key]}")
    lines = [
        "-- IDs de imagens enviadas ao Roblox Open Cloud.",
        "-- Gerado automaticamente por tools/upload_roblox_icons.py.",
        "return {",
    ]
    for key in ICONS:
        lines.append(f'    {key} = "{current[key]}",')
    lines.append("}")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Módulo de ícones atualizado: {OUTPUT}")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERRO no upload de ícones: {exc}", file=sys.stderr)
        sys.exit(1)
