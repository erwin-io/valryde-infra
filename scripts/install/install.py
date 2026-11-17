"""Choose one platform stage. Defaults to plan-only; never installs on import."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT / 'scripts/validate'))
from configuration import load


def command(config, path, action):
    if config['platform'] == 'windows':
        stages = {'preflight':'install/Test-DeploymentPreflight.ps1',
                  'prerequisites':'install/Test-Prerequisites.ps1',
                  'package':'install/Get-TraccarPackage.ps1',
                  'postgresql':'install/Install-DevelopmentPostgreSQL.ps1',
                  'traccar':'install/Install-DevelopmentTraccar.ps1',
                  'services':'services/Set-DevelopmentServiceMetadata.ps1'}
        if action not in stages:
            raise ValueError('Windows prerequisites are manual; see the installation guide')
        return ['powershell.exe','-NoProfile','-File',str(ROOT / 'platforms/windows' / stages[action])]
    stages = {'preflight':'preflight.sh','prerequisites':'packages.sh','postgresql':'postgresql.sh','traccar':'traccar.sh'}
    if action not in stages:
        raise ValueError('Linux package verification occurs inside the Traccar stage; service setup is integrated')
    return ['bash',str(ROOT / 'platforms/linux/install' / stages[action]),str(Path(path).resolve())]


if __name__ == '__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--config',required=True)
    parser.add_argument('--action',choices=['preflight','prerequisites','package','postgresql','traccar','services'],required=True)
    parser.add_argument('--execute',action='store_true')
    args=parser.parse_args()
    try:
        config=load(args.config,provisioning=True)
        cmd=command(config,args.config,args.action)
        if not args.execute:
            print(json.dumps({'mode':'PLAN_ONLY','command':cmd,'requiresApprovedHostAndPrivileges':True},indent=2))
        else:
            if (sys.platform == 'win32') != (config['platform'] == 'windows'):
                raise ValueError('Execution platform does not match the profile')
            raise SystemExit(subprocess.call(cmd,cwd=ROOT))
    except (ValueError,OSError) as error:
        parser.exit(1,str(error)+'\n')
