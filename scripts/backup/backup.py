"""Portable backup entry point. Explicit --execute required for runtime writes."""
import argparse
import json
from pathlib import Path
import subprocess
import sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts/validate'))
from configuration import load
if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--config',required=True)
    parser.add_argument('--execute',action='store_true')
    args=parser.parse_args()
    try:
        config=load(args.config,provisioning=True)
        cmd=(['powershell.exe','-NoProfile','-File',str(ROOT/'platforms/windows/backup/Backup-Database.ps1')]
             if config['platform']=='windows' else ['bash',str(ROOT/'platforms/linux/backup/backup.sh'),str(Path(args.config).resolve())])
        if args.execute:
            if (sys.platform=='win32') != (config['platform']=='windows'):
                raise ValueError('Execution platform mismatch')
            raise SystemExit(subprocess.call(cmd,cwd=ROOT))
        print(json.dumps({'mode':'PLAN_ONLY','command':cmd}))
    except (ValueError,OSError) as error:
        parser.exit(1,str(error)+'\n')
