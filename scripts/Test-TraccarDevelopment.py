"""Compatibility entry point: retains the legacy synthetic-write behavior."""
from pathlib import Path
import runpy
import sys
shared = Path(__file__).resolve().parent / 'validate'
sys.path.insert(0, str(shared))
if __name__ == '__main__':
    if '--allow-synthetic-writes' not in sys.argv:
        sys.argv.append('--allow-synthetic-writes')
    runpy.run_path(str(shared / 'traccar_e2e.py'), run_name='__main__')
