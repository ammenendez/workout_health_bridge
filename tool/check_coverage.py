"""Enforce coverage for the complete Dart library (native code is separate)."""
from pathlib import Path
import sys
root = Path(__file__).resolve().parents[1]
report = root / 'coverage/lcov.info'
if not report.exists():
    sys.exit('Run flutter test --coverage first')
found, covered, total = set(), 0, 0
for record in report.read_text().split('end_of_record'):
    lines = record.splitlines()
    source = next((line[3:] for line in lines if line.startswith('SF:')), '')
    if not source.startswith('lib/'):
        continue
    found.add(source)
    counts = [int(line.split(',')[1]) for line in lines if line.startswith('DA:')]
    total += len(counts)
    covered += sum(count > 0 for count in counts)
missing = {str(p.relative_to(root)) for p in (root / 'lib/src').rglob('*.dart')} - found
if missing:
    sys.exit('Files missing from coverage: ' + ', '.join(sorted(missing)))
percentage = 100 * covered / total if total else 0
print(f'Dart library coverage: {covered}/{total} lines ({percentage:.2f}%). Minimum: 90%.')
if percentage < 90:
    sys.exit(1)
