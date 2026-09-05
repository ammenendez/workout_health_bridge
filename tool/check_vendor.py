"""Detect unaudited changes to the bundled dependency, including removed files."""
import hashlib
import json
from pathlib import Path
import sys
root = Path(__file__).resolve().parents[1]
manifest = json.loads((root/'third_party/UPSTREAM.json').read_text())
actual = {str(p.relative_to(root/'third_party/health')): hashlib.sha256(p.read_bytes()).hexdigest()
          for p in (root/'third_party/health').rglob('*') if p.is_file() and not any(x in p.parts for x in ['build', '.dart_tool', '.gradle'])}
if actual != manifest['patchedFilesSha256']:
    sys.exit('Bundled health differs from the audited manifest; review and regenerate the patch.')
print('Bundled health matches the audited manifest.')
