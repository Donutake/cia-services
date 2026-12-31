"""Offline cross-check of the two supplied package trees. No plugins executed."""
from hashlib import sha256
from pathlib import Path
import json
import sys
import zipfile

src = Path(__file__).resolve().parents[1] / "source/CIA Services/support"
lock = json.loads((src / "dependency-lock.json").read_text())
for name, marker, archive in zip(("VISE", "Phone Kit"), ("Install-VISE.cmd", "mod.json"), sys.argv[1:], strict=True):
    path = Path(archive)
    if path.is_dir():
        roots = list(path.rglob(marker))
        assert len(roots) == 1
        root = roots[0].parent
        files = {f.relative_to(root).as_posix(): sha256(f.read_bytes()).hexdigest()
                 for f in root.rglob("*") if f.is_file()}
    else:
        with zipfile.ZipFile(path) as z:
            names = [e.filename for e in z.infolist() if not e.is_dir()]
            assert len(set(n.lower() for n in names)) == len(names)
            root, = [n[:-len(marker)] for n in names if Path(n).name == marker]
            files = {n[len(root):]: sha256(z.read(n)).hexdigest() for n in names if n.startswith(root)}
    assert all(files.get(k) == v for k,v in lock[name].items()), name
    print(name, len(lock[name]), 'files verified')
