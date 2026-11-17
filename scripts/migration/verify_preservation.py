"""Offline comparison against the pre-restructure manifest; never deletes files."""
import argparse
import hashlib
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('snapshot',help='Snapshot directory containing before.json and originals/')
    args=parser.parse_args()
    snapshot=Path(args.snapshot).resolve()
    records=json.loads((snapshot/'before.json').read_text(encoding='utf-8-sig'))
    result={'originalFiles':len(records),'snapshotMismatches':[],'currentMissing':[],'currentChanged':[],'historicalJsonChanges':[]}
    for item in records:
        relative=Path(item['Path'].replace('\\','/'))
        old=snapshot/'originals'/relative
        if not old.is_file() or hashlib.sha256(old.read_bytes()).hexdigest().upper()!=item['SHA256']:
            result['snapshotMismatches'].append(relative.as_posix())
        current=ROOT/relative
        if not current.is_file():
            result['currentMissing'].append(relative.as_posix())
        elif hashlib.sha256(current.read_bytes()).hexdigest().upper()!=item['SHA256']:
            result['currentChanged'].append(relative.as_posix())
            if relative.as_posix().startswith('docs/deployment/') and relative.suffix=='.json':
                result['historicalJsonChanges'].append(relative.as_posix())
    print(json.dumps(result,indent=2))
    raise SystemExit(1 if result['snapshotMismatches'] or result['currentMissing'] or result['historicalJsonChanges'] else 0)
