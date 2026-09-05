"""Static regression guard; complements review and real-device log inspection."""
from pathlib import Path
import re
import sys
root = Path(__file__).resolve().parents[1]
issues = []
for directory in ['lib', 'android/src/main', 'ios/Classes', 'third_party/health/lib', 'third_party/health/android/src/main', 'third_party/health/ios']:
    for p in (root / directory).rglob('*'):
        if p.suffix not in {'.dart', '.kt', '.swift'}:
            continue
        for number, line in enumerate(p.read_text().splitlines(), 1):
            if re.search(r'^\s*(?:debugPrint|print|println|NSLog|Log\.[diwev])\s*\(', line) or 'printStackTrace(' in line:
                issues.append(f'{p.relative_to(root)}:{number}: logging call')
        if directory in ['lib', 'android/src/main', 'ios/Classes']:
            if re.search(r'\b(?:HttpClient|URLSession|OkHttpClient|Dio)\b', p.read_text()):
                issues.append(f'{p.relative_to(root)}: network client')
if issues:
    sys.exit('\n'.join(issues))
print('No logging calls or network clients found in audited paths.')
