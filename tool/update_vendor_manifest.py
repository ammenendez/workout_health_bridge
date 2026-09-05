"""Maintenance operation: compare the local fork with the exact upstream archive.

Run only after reviewing dependency changes. This writes the full patch and hash
manifest, never modifies the bundled source, and performs no git operations.
"""
import difflib
import hashlib
import io
import json
from pathlib import Path
import tarfile
import urllib.request
root = Path(__file__).resolve().parents[1]
url = 'https://pub.dev/api/archives/health-13.3.2.tar.gz'
archive = urllib.request.urlopen(url).read()
upstream = tarfile.open(fileobj=io.BytesIO(archive), mode='r:gz')
original = {member.name: upstream.extractfile(member).read()
            for member in upstream.getmembers() if member.isfile()}
patch = []
hashes = {}
for p in sorted((root/'third_party/health').rglob('*')):
    if not p.is_file() or any(part in p.parts for part in ['build', '.dart_tool', '.gradle']):
        continue
    name = str(p.relative_to(root/'third_party/health'))
    current = p.read_bytes()
    hashes[name] = hashlib.sha256(current).hexdigest()
    previous = original.get(name, b'')
    if previous != current:
        patch.extend(difflib.unified_diff(previous.decode().splitlines(True), current.decode().splitlines(True),
                     fromfile='a/third_party/health/'+name, tofile='b/third_party/health/'+name))
(root/'third_party/health.patch').write_text(''.join(patch))
(root/'third_party/UPSTREAM.json').write_text(json.dumps({
    'name': 'health', 'version': '13.3.2', 'archiveUrl': url,
    'archiveSha256': hashlib.sha256(archive).hexdigest(),
    'patchedFilesSha256': hashes}, indent=2)+'\n')
print('Complete upstream delta and vendor hashes updated. Review before release.')
