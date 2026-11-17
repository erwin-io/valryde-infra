"""Repeatable offline source checks. Never invokes deployment/operations tools."""
import argparse
import ast
import datetime as dt
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--bash',help='A working Bash executable, e.g. Git Bash on Windows')
    parser.add_argument('--report',help='Sanitized offline report output')
    args=parser.parse_args()
    report={'timestamp':dt.datetime.now(dt.timezone.utc).isoformat(),'scope':'OFFLINE_SOURCE_ONLY','runtimeActions':False,'checks':{}}
    failed=False
    def execute(label,command):
        nonlocal failed
        result=subprocess.run(command,cwd=ROOT,capture_output=True,text=True)
        report['checks'][label]={'exitCode':result.returncode,'output':(result.stdout+result.stderr).strip()}
        failed=failed or result.returncode!=0
    files=[]
    for base in ['scripts','platforms','tests']:
        for path in (ROOT/base).rglob('*.py'):
            ast.parse(path.read_text(encoding='utf-8-sig'),filename=str(path));files.append(path)
    report['checks']['pythonAST']={'files':len(files),'result':'PASS'}
    configs=list((ROOT/'config').rglob('*.json'))
    for path in configs:
        json.loads(path.read_text(encoding='utf-8-sig'))
    report['checks']['jsonParsing']={'files':len(configs),'result':'PASS'}
    from configuration import load
    examples=list((ROOT/'config').rglob('*.example.json'))
    for path in examples:load(path)
    report['checks']['schemaProfiles']={'files':len(examples),'result':'PASS'}
    paths=[ROOT/'README.md',ROOT/'docs/deployment/WINDOWS_STANDARD_SETUP_GUIDE.md',
           ROOT/'docs/deployment/LINUX_VULTR_MIGRATION_HANDOFF.md',ROOT/'docs/integration/AGENT_B_TRACCAR_CONNECTIVITY_HANDOFF.md']
    paths.extend([ROOT/'docs/deployment/WINDOWS_MVP_VALIDATION_REPORT.md',
                  ROOT/'docs/integration/AGENT_B_WINDOWS_BRIDGE_VALIDATION_PLAN.md'])
    for directory in ['architecture','installation','operations','security','migration']:
        paths.extend((ROOT/'docs'/directory).rglob('*.md'))
    missing=[]
    for path in paths:
        for link in re.findall(r'\]\(([^)]+)\)',path.read_text(encoding='utf-8-sig')):
            if not re.match(r'https?://|#',link) and not (path.parent/link.split('#')[0]).exists():
                missing.append([str(path.relative_to(ROOT)),link])
    report['checks']['documentationLinks']={'files':len(paths),'missing':missing,'result':'FAIL' if missing else 'PASS'}
    failed=failed or bool(missing)
    execute('commonTests',[sys.executable,'-B','-m','unittest','discover','-s','tests/common','-p','test_*.py','-v'])
    if sys.platform=='win32':
        execute('windowsSyntax',['powershell.exe','-NoProfile','-File','tests/windows/Check-Syntax.ps1'])
        execute('windowsCompatibility',['powershell.exe','-NoProfile','-File','tests/windows/Check-Compatibility.ps1'])
        execute('windowsInstallGuards',['powershell.exe','-NoProfile','-File','tests/windows/Check-InstallGuards.ps1'])
    else:
        report['checks']['windowsSyntax']={'result':'NOT_RUN: Windows required'}
    if args.bash or sys.platform!='win32':
        execute('bashStatic',[args.bash or 'bash','tests/linux/check-static.sh'])
    else:
        report['checks']['bashStatic']={'result':'NOT_RUN: pass --bash'}
    snapshot=ROOT/'backups/workspace-migration/cross-platform-20261021-015049'
    if snapshot.exists():
        execute('preservation',[sys.executable,'-B','scripts/migration/verify_preservation.py',str(snapshot)])
    else:
        report['checks']['preservation']={'result':'NOT_RUN: original host snapshot not copied'}
    report['outcome']='FAIL' if failed else 'AVAILABLE_OFFLINE_CHECKS_PASSED'
    if args.report:
        Path(args.report).write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(report,indent=2))
    return 1 if failed else 0


if __name__=='__main__':
    raise SystemExit(main())
