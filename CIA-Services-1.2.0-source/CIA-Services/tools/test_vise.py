#!/usr/bin/env python3
"""Run tests/vise in VISE's own offline runner (vise-mod-test), in both creation modes.

Build the runner from a VISE checkout first:
  cmake -S <vise> -B <build> -DCMAKE_BUILD_TYPE=Release -DVISE_BUILD_LUAU_PLUGIN=ON
  cmake --build <build> --target vise_mod_test --parallel
"""
from pathlib import Path
import argparse, json, subprocess, sys, tempfile

# VISE 1.2.0 registers these in game, but its test runner does not list them.
TRACKED = {
    "VISE::_CREATE_VEHICLE_TRACKED": "0x5649534554525631",
    "VISE::_CREATE_RESULT": "0x5649534554525231",
    "VISE::_CREATE_RELEASE": "0x5649534554525831",
}
root = Path(__file__).resolve().parents[1]
ap = argparse.ArgumentParser()
ap.add_argument("--vise", required=True, type=Path, help="VISE source checkout")
ap.add_argument("--runner", required=True, type=Path, help="vise-mod-test program")
ap.add_argument("--mode", choices=["classic", "tracked", "both"], default="both")
ap.add_argument("--verbose", action="store_true")
a = ap.parse_args()
base = json.loads((a.vise / "profiles/natives.1.0.2.1.json").read_text(encoding="utf-8-sig"))
failed = False
with tempfile.TemporaryDirectory(prefix="cia-vise-test-") as tmp:
    for mode in (["classic", "tracked"] if a.mode == "both" else [a.mode]):
        natives = dict(base)
        if mode == "tracked":
            natives["natives"] = base["natives"] + [
                {"name": n, "hash": h, "rva": "0x1"} for n, h in TRACKED.items()]
        path = Path(tmp) / f"natives-{mode}.json"
        path.write_text(json.dumps(natives), encoding="utf-8")
        print(f"\n{mode}", flush=True)
        cmd = [str(a.runner.resolve()), str(root / "source/CIA Services/payload/scripts"),
               "--tests", str(root / "tests/vise"), "--lib", str(a.vise.resolve() / "scripts/lib"),
               "--natives", str(path)] + (["--verbose"] if a.verbose else [])
        failed |= subprocess.run(cmd).returncode != 0
sys.exit(1 if failed else 0)
