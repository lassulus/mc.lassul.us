#!/usr/bin/env python3
"""Regenerate pack.lock.json from the published CurseForge manifest.

Usage: update.py [CURSEFORGE_FILE_ID]   (default: latest pack release)

No API key: file metadata comes from the curseforge.com website API, jars from
the CurseForge CDN. Jars whose exact bytes (sha1) are also published on
Modrinth are fetched from the Modrinth CDN and take their client/server side
from the Modrinth project; the rest use the CurseForge Client/Server tags.
Zips are data packs if they contain data/, otherwise resource packs.
"""

import base64
import hashlib
import io
import json
import re
import sys
import urllib.parse
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

PROJECT = 1677862  # curseforge.com/minecraft/modpacks/airships-and-axploration
LOCK = Path(__file__).with_name("pack.lock.json")
UA = {"User-Agent": "github.com/lassulus/mc.lassul.us update.py"}

# Corrections where the published side metadata is wrong, keyed by CurseForge project id.
SIDE_OVERRIDES = {
    1056763: "both",  # New Classic Battle Towers: world gen, tagged Client-only on CurseForge
    849519: "client",  # e4mc: opens a public tunnel for LAN-world sharing, useless on a dedicated server
}


def get(url, data=None):
    headers = dict(UA)
    if data is not None:
        data = json.dumps(data).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def get_json(url, data=None):
    return json.loads(get(url, data))


def cf_file(project, file_id):
    return get_json(f"https://www.curseforge.com/api/v1/mods/{project}/files/{file_id}")["data"]


def cf_url(file_id, file_name):
    return f"https://mediafilez.forgecdn.net/files/{file_id // 1000}/{file_id % 1000}/{urllib.parse.quote(file_name)}"


def sri(data):
    return "sha256-" + base64.b64encode(hashlib.sha256(data).digest()).decode()


def kind(file_name, data):
    if file_name.endswith(".jar"):
        return "mod"
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        return "datapack" if any(n.startswith("data/") for n in z.namelist()) else "resourcepack"


def fetch_mod(entry):
    meta = cf_file(entry["projectID"], entry["fileID"])
    url = cf_url(entry["fileID"], meta["fileName"])
    data = get(url)
    print(f"  {meta['fileName']}", file=sys.stderr)
    return {
        "cf": (entry["projectID"], entry["fileID"]),
        "file": meta["fileName"],
        "type": kind(meta["fileName"], data),
        "url": url,
        "hash": sri(data),
        "sha1": hashlib.sha1(data).hexdigest(),
        "tags": set(meta["gameVersions"]),
    }


def side(mod, mr_project):
    if mod["type"] != "mod":
        return "both"
    if mod["cf"][0] in SIDE_OVERRIDES:
        return SIDE_OVERRIDES[mod["cf"][0]]
    if mr_project:
        if mr_project["server_side"] == "unsupported":
            return "client"
        if mr_project["client_side"] == "unsupported":
            return "server"
        return "both"
    if "Client" in mod["tags"] and "Server" not in mod["tags"]:
        return "client"
    if "Server" in mod["tags"] and "Client" not in mod["tags"]:
        return "server"
    return "both"


def main():
    if len(sys.argv) > 1:
        pack_id = int(sys.argv[1])
    else:
        files = get_json(
            f"https://www.curseforge.com/api/v1/mods/{PROJECT}/files?pageSize=1&sort=dateCreated&sortDescending=true"
        )
        pack_id = files["data"][0]["id"]
    pack_meta = cf_file(PROJECT, pack_id)
    pack_url = cf_url(pack_id, pack_meta["fileName"])
    print(f"pack {pack_meta['fileName']}", file=sys.stderr)
    pack_zip = get(pack_url)
    with zipfile.ZipFile(io.BytesIO(pack_zip)) as z:
        manifest = json.loads(z.read("manifest.json"))
    (loader,) = [l["id"] for l in manifest["minecraft"]["modLoaders"] if l.get("primary")]
    assert loader.startswith("neoforge-"), loader

    with ThreadPoolExecutor(8) as pool:
        mods = list(pool.map(fetch_mod, [f for f in manifest["files"] if f.get("required", True)]))

    found = get_json(
        "https://api.modrinth.com/v2/version_files",
        {"hashes": [m["sha1"] for m in mods], "algorithm": "sha1"},
    )
    project_ids = sorted({v["project_id"] for v in found.values()})
    projects = {}
    for i in range(0, len(project_ids), 100):
        ids = urllib.parse.quote(json.dumps(project_ids[i : i + 100]))
        for p in get_json(f"https://api.modrinth.com/v2/projects?ids={ids}"):
            projects[p["id"]] = p

    out = []
    for m in mods:
        version = found.get(m["sha1"])
        project = projects[version["project_id"]] if version else None
        url = m["url"]
        if version:
            (mr_file,) = [f for f in version["files"] if f["hashes"]["sha1"] == m["sha1"]]
            url = mr_file["url"]
        out.append(
            {
                "file": m["file"],
                "type": m["type"],
                "side": side(m, project),
                "url": url,
                "hash": m["hash"],
                "curseforge": {"project": m["cf"][0], "file": m["cf"][1]},
            }
        )
    out.sort(key=lambda m: m["file"].lower())

    lock = {
        "name": manifest["name"],
        "version": manifest["version"],
        "minecraft": manifest["minecraft"]["version"],
        "neoforge": loader.removeprefix("neoforge-"),
        "pack": {"url": pack_url, "hash": sri(pack_zip)},
        "mods": out,
    }
    LOCK.write_text(json.dumps(lock, indent=2) + "\n")
    sides = {s: sum(m["side"] == s for m in out) for s in ("both", "client", "server")}
    print(f"{len(out)} mods {sides}, {sum(1 for m in mods if m['sha1'] in found)} via Modrinth", file=sys.stderr)


if __name__ == "__main__":
    main()
