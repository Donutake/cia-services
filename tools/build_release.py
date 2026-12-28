#!/usr/bin/env python3
"""Refresh support/manifest.json and write dist/CIA-Services-<version>.zip."""
from pathlib import Path
import hashlib, json, re, zipfile

root = Path(__file__).resolve().parents[1]
src = root / "source" / "CIA Services"
service = (src / "payload/scripts/cia_services.luau").read_text(encoding="utf-8")
release = re.search(r'local RELEASE="([^"]+)"', service).group(1)
setup = (src / "support/CIA-Services-Installer.ps1").read_text(encoding="utf-8-sig")
readme = (src / "README.txt").read_text(encoding="utf-8").splitlines()[0]
if f"$Version='{release}'" not in setup or not readme.endswith(release):
    raise SystemExit(f"Version mismatch: service {release}, installer or README.txt differ")
confirm = set(re.findall(r"CONFIRM_RENT_\w+", service))
app = (src / "payload/scripts/phone_kit/apps/cia-services/app.js").read_text(encoding="utf-8")
if len(confirm) != 1 or confirm != set(re.findall(r"CONFIRM_RENT_\w+", app)):
    raise SystemExit("Rental confirmation differs between app.js and the service")

def entry(path):
    data = path.read_bytes()
    return {"sha256": hashlib.sha256(data).hexdigest().upper(), "bytes": len(data)}

target = src / "support/manifest.json"
manifest = json.loads(target.read_text(encoding="utf-8-sig"))
manifest["release"] = release
payload = src / "payload"
manifest["files"] = [{"path": p.relative_to(payload).as_posix(), **entry(p)}
                     for p in sorted(payload.rglob("*")) if p.is_file()]
manifest["mapOff"].update(entry(src / "support/map-off.luau"))
target.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

out = root / "dist" / ("CIA-Services-" + release.replace("-rc", "-RC") + ".zip")
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for p in sorted(src.rglob("*")):
        if p.is_file() and p.name != "last-target.txt":
            info = zipfile.ZipInfo("CIA Services/" + p.relative_to(src).as_posix(), (2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, p.read_bytes())
print(out.name, hashlib.sha256(out.read_bytes()).hexdigest())
