"""Simulate payload deployment in an empty runner. Does not execute Windows code."""
from pathlib import Path
import tempfile, hashlib, zipfile, json, shutil, sys
with tempfile.TemporaryDirectory(prefix='CIA test ') as folder:
    root = Path(folder)
    with zipfile.ZipFile(sys.argv[1]) as archive:
        assert archive.testzip() is None
        archive.extractall(root)
    src = root / 'CIA Services'
    assert (src / 'INSTALL.cmd').is_file()
    manifest = json.loads((src / 'support/manifest.json').read_text(encoding='utf8'))
    files = manifest['files']
    runner = root / 'Jeux été' / 'VODKA'
    other = runner / 'scripts/other.luau'
    other.parent.mkdir(parents=True)
    other.write_text('unchanged')
    for f in files:
        dest = runner / f['path']
        assert dest.resolve().is_relative_to(runner) and not dest.exists()
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(src / 'payload' / f['path'], dest)
        data = dest.read_bytes()
        assert len(data)==f['bytes'] and hashlib.sha256(data).hexdigest().upper()==f['sha256']
    assert other.read_text()=='unchanged'
    print(manifest['release'],len(files),'payload files verified')
