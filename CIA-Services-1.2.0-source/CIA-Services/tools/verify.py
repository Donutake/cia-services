#!/usr/bin/env python3
"""Offline verification. No game natives or installer are executed."""
from pathlib import Path
import hashlib, json, os, re, shutil, subprocess, sys, tempfile, zipfile

root = Path(__file__).resolve().parents[1]
src = root / "source" / "CIA Services"
payload = src / "payload"
# VISE is not redistributed here. Point VISE_DIR at a VISE 1.2.0 checkout (or at
# the references folder of the handoff) to run the static validation.
vise = Path(os.environ.get("VISE_DIR") or root / "references" / "VISE-1.2.0")
first = lambda *names: next((vise / n for n in names if (vise / n).exists()), None)
validator_py = first("scripts/validate-luau-scripts.py", "tools/validate-luau-scripts.py")
game_ui = first("scripts/lib/game_ui.luau", "bundle/game_ui.luau")
service = payload / "scripts" / "cia_services.luau"
errors = []

def run(label, args):
    print("\n" + label, flush=True)
    try:
        subprocess.run([str(x) for x in args], cwd=root, check=True)
    except (OSError, subprocess.CalledProcessError) as e:
        errors.append(label + ": " + str(e))

def digest(data):
    return hashlib.sha256(data).hexdigest().upper()

manifest = json.loads((src / "support/manifest.json").read_text(encoding="utf-8-sig"))
release = manifest["release"]
print("CIA Services " + release + " — offline verification")
try:
    expected = {p["path"] for p in manifest["files"]}
    actual = {p.relative_to(payload).as_posix() for p in payload.rglob("*") if p.is_file()}
    assert actual == expected, "Manifest file list mismatch"
    for entry in manifest["files"]:
        data = (payload / entry["path"]).read_bytes()
        assert len(data) == entry["bytes"] and digest(data) == entry["sha256"].upper(), entry["path"]
    off = (src / "support/map-off.luau").read_bytes()
    assert len(off) == manifest["mapOff"]["bytes"] and digest(off) == manifest["mapOff"]["sha256"].upper()
    print(f"PASS manifest: {len(expected)} payload files + map-off")
    archive = root / "dist" / ("CIA-Services-" + release.replace("-rc", "-RC") + ".zip")
    if archive.exists():
        with zipfile.ZipFile(archive) as z:
            assert z.testzip() is None, "ZIP CRC mismatch"
            files = {f.filename for f in z.infolist() if not f.is_dir()}
            disk = {"CIA Services/"+p.relative_to(src).as_posix():p for p in src.rglob("*") if p.is_file()}
            assert files == set(disk), "ZIP/source file list mismatch"
            for name, p in disk.items():
                assert z.read(name) == p.read_bytes(), name
        print("PASS release ZIP identical to source; SHA256 " + digest(archive.read_bytes()))
    else:
        print("SKIP release ZIP (not present for this version)")
except (AssertionError, OSError, KeyError, zipfile.BadZipFile) as e:
    errors.append("Manifest / ZIP: " + str(e))

lua = next((shutil.which(x) for x in ("texlua","lua5.4","lua5.3","lua") if shutil.which(x)), None)
node = shutil.which("node")
if lua:
    run("Backend simulator", [lua, root/"tests/test_service.lua"])
else:
    errors.append("Lua / texlua not installed")
if node:
    run("Frontend simulator", [node, root/"tests/test_ui.cjs"])
    for p in (payload/"scripts/phone_kit/apps/cia-services").glob("*.js"):
        run("JS syntax " + p.name, [node, "--check", p])
else:
    errors.append("Node.js not installed")

if not (validator_py and game_ui):
    print("\nSKIP VISE static validation (set VISE_DIR to a VISE 1.2.0 checkout)")
else:
  with tempfile.TemporaryDirectory(prefix="cia-vise-check-") as tmp:
    stage = Path(tmp)
    files = []
    for p in sorted((payload/"scripts").rglob("*.luau")):
        dest = stage / p.relative_to(payload)
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(p,dest)
        files.append(dest)
    shutil.copyfile(game_ui, stage/"scripts/lib/game_ui.luau")
    for lib in ("prompt_hub.luau", "prompt_helpers.luau"):
        shutil.copyfile(first("scripts/lib/" + lib, "bundle/" + lib), stage/"scripts/lib"/lib)
    validator = [sys.executable, validator_py, "--natives",
                 vise/"profiles/natives.1.0.2.1.json", "--patches",
                 vise/"docs/ragetools-pr-patches.json", "--strict", "--check"]
    run("VISE 1.2.0 strict validation (mod scripts)", validator + files)

    sigs = re.findall(r'\["([A-Z_]+::[A-Z_0-9]+)"\]\s*=\s*"([^"]+)"', service.read_text(encoding="utf-8"))
    values = {"h":"handle","b":"false","u32":"0","i32":"0","i64":"0","u64":"model",
              "f32":"0.0","v3":"0.0, 0.0, 0.0","buf":"buffer.create(16)"}
    try:
        assert sigs and len(sigs) == len(dict(sigs)), "Empty or duplicate signature table"
        lines = ["-- Static projection of sig; do not execute.", "local function audit(handle, model)"]
        for name, sig in sigs:
            inputs = sig.split("->")[0]
            args = [values[t] for t in inputs.split(",") if t]
            lines.append(f'  vise.native.call("{name}", "{sig}"' + (", " + ", ".join(args) if args else "") + ")")
        lines.append("end")
        audit = stage/"abi_audit.luau"
        audit.write_text("\n".join(lines)+"\n", encoding="utf-8")
        run(f"Static ABI projection ({len(sigs)} signatures; never executed)", validator + [audit])
        # The extraction reads the player's GPS point. Nothing may set, move or clear it.
        read_only = {"MAP::IS_WAYPOINT_ACTIVE", "MAP::_GET_WAYPOINT_COORDS"}
        waypoint = [n for n,s in sigs if ("WAYPOINT" in n or "ROUTE" in n) and n not in read_only]
        assert not waypoint, "No native that changes the player waypoint / route may be listed"
        print("PASS signature table: player waypoint read only, never set, moved or cleared")
    except (AssertionError, KeyError) as e:
        errors.append("ABI audit: " + str(e))

if errors:
    print("\nFAILED / INCOMPLETE:")
    for e in errors:
        print(" - " + e)
    sys.exit(1)
print("\nPASS offline verification — no Windows installer or real game runtime tested.")
