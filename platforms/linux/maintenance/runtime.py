"""Privileged Ubuntu adapter; only explicit CLI actions touch runtime state.

Never imports/executes this on Windows to provision. Offline tests import pure
rendering functions only. Credentials are never included in stdout or exceptions.
"""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import stat
import subprocess
import sys
import time
import urllib.request
import zipfile
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'scripts/validate'))
from configuration import load


def sha256_file(path):
    digest = hashlib.sha256()
    with Path(path).open('rb') as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def run(command, text=None, env=None):
    result = subprocess.run(command, input=text, text=True, capture_output=True, env=env, check=False)
    if result.returncode:
        # PostgreSQL errors may echo SQL containing a password. Keep diagnostics
        # to the executable/status; privileged journal review is a separate action.
        raise RuntimeError(Path(command[0]).name + ' failed; exit ' + str(result.returncode))
    return result.stdout.strip()


def private_directory(path, mode=0o700):
    path = Path(path)
    for parent in [*reversed(path.parents), path]:
        if parent.exists() and parent.is_symlink():
            raise RuntimeError('Symlink in protected runtime path')
    path.mkdir(parents=True, exist_ok=True)
    if path.stat().st_uid != 0:
        raise RuntimeError('Protected directory must be root owned')
    path.chmod(mode)
    return path


def write_new(path, text, mode=0o600):
    descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, mode)
    with os.fdopen(descriptor, 'w') as output:
        output.write(text)


def read_secrets(config):
    path = Path(config['linux']['secretFile'])
    metadata = path.lstat()
    if not stat.S_ISREG(metadata.st_mode) or metadata.st_uid != 0 or stat.S_IMODE(metadata.st_mode) != 0o600:
        raise RuntimeError('Secret file must be a root-owned regular 0600 file')
    return json.loads(path.read_text())


def pg_command(c, executable='psql', database=None, admin=True):
    pg = c['postgresql']
    command = ['/usr/lib/postgresql/18/bin/' + executable, '-h', '127.0.0.1', '-p', str(pg['port']),
               '-U', pg['adminRole'] if admin else pg['role']]
    if database:
        command += ['-d', database]
    return command


def pg_env(c, admin=True):
    secret = read_secrets(c)
    return dict(os.environ, PGPASSWORD=secret['PgAdminPassword' if admin else 'PgServicePassword'], PGCONNECT_TIMEOUT='5')


def sql(c, query, database=None, admin=True):
    return run(pg_command(c, database=database or c['postgresql']['database'], admin=admin)
               + ['-X', '-A', '-t', '-v', 'ON_ERROR_STOP=1'], query, pg_env(c, admin))


def render_xml(c, password):
    pg, tc, sim = c['postgresql'], c['traccar'], c['simulator']
    values = {'database.driver':'org.postgresql.Driver',
              'database.url':f"jdbc:postgresql://127.0.0.1:{pg['port']}/{pg['database']}?sslmode=disable",
              'database.user':pg['role'], 'database.password':password, 'database.maxPoolSize':pg['poolSize'],
              'web.address':'127.0.0.1', 'web.port':tc['webPort'], 'protocols.enable':','.join(tc['protocols']),
              'osmand.address':'127.0.0.1', 'osmand.port':sim['port'],
              'server.nettyBossThreads':1, 'server.nettyThreads':2, 'server.statistics':''}
    return '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">\n<properties>\n' + ''.join(
        f'  <entry key="{key}">{escape(str(value))}</entry>\n' for key, value in values.items()) + '</properties>\n'


def identity(c):
    marker = json.loads(Path('/var/lib/valryde/installation.json').read_text())
    if marker['configurationSHA256'] != hashlib.sha256(json.dumps(c, sort_keys=True).encode()).hexdigest():
        raise RuntimeError('Profile differs from dedicated installation marker; review before operations')
    data = run(['pg_conftool', '18', 'valryde', 'show', 'data_directory'])
    if c['linux']['dataDirectory'] not in data:
        raise RuntimeError('Dedicated cluster data directory mismatch')
    unit = Path('/etc/systemd/system/traccar.service')
    if unit.exists() and (unit.is_symlink() or unit.stat().st_uid != 0 or
                          'User=valryde_traccar' not in unit.read_text() or
                          'WorkingDirectory=/opt/traccar' not in unit.read_text()):
        raise RuntimeError('Dedicated Traccar unit identity mismatch')


def configure_postgresql(c):
    pg = c['postgresql']
    secret_dir = private_directory('/etc/valryde/secrets')
    record = {'PgAdminUser':pg['adminRole'], 'PgAdminPassword':secrets.token_urlsafe(32),
              'PgServiceUser':pg['role'], 'PgServicePassword':secrets.token_urlsafe(32),
              'TraccarAdminEmail':'local-admin@valryde.invalid', 'TraccarAdminPassword':secrets.token_urlsafe(32),
              'TraccarServiceEmail':'tracking-bridge@valryde.invalid', 'TraccarServicePassword':secrets.token_urlsafe(32)}
    write_new(secret_dir / 'development.json', json.dumps(record))
    runtime = private_directory('/var/lib/valryde')
    private_directory(runtime / 'evidence')
    write_new(runtime / 'installation.json', json.dumps({'configurationSHA256':hashlib.sha256(json.dumps(c,sort_keys=True).encode()).hexdigest(), 'stage':'dedicated-cluster-configured'}))
    configuration = Path(c['linux']['configurationDirectory'])
    backup = private_directory(secret_dir / 'initial-postgresql-config')
    for name in ['postgresql.conf', 'pg_hba.conf']:
        shutil.copyfile(configuration / name, backup / name)
        (backup / name).chmod(0o600)
    with (configuration / 'postgresql.conf').open('a') as output:
        output.write(f"\n# VALRYDE private DEVELOPMENT cluster\nlisten_addresses='127.0.0.1'\nport={pg['port']}\npassword_encryption='scram-sha-256'\nshared_buffers='{pg['sharedBuffersMiB']}MB'\nmax_connections={pg['maxConnections']}\nwork_mem='4MB'\nmaintenance_work_mem='32MB'\nmax_wal_size='256MB'\nmin_wal_size='32MB'\nlog_statement='none'\n")
    # Peer is restricted to the postgres OS user for this new cluster only.
    # Every TCP login uses SCRAM. No persistent trust rule is installed.
    (configuration / 'pg_hba.conf').write_text(f"local all postgres peer\nlocal all all reject\nhost {pg['database']} {pg['role']} 127.0.0.1/32 scram-sha-256\nhost all {pg['adminRole']} 127.0.0.1/32 scram-sha-256\nhost all all 0.0.0.0/0 reject\nhost all all ::0/0 reject\n")


def bootstrap_database(c):
    pg, credential = c['postgresql'], read_secrets(c)
    query = (f"SET password_encryption='scram-sha-256';\nCREATE ROLE {pg['adminRole']} LOGIN SUPERUSER PASSWORD '{credential['PgAdminPassword']}';\n"
             f"CREATE ROLE {pg['role']} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT {pg['roleConnectionLimit']} PASSWORD '{credential['PgServicePassword']}';\n"
             f"CREATE DATABASE {pg['database']} OWNER {pg['role']};\nREVOKE ALL ON DATABASE {pg['database']} FROM PUBLIC;\n")
    run(['runuser','-u','postgres','--','/usr/lib/postgresql/18/bin/psql','-X','-q','-v','ON_ERROR_STOP=1',
         '-h','/var/run/postgresql','-p',str(pg['port']),'-d','postgres'],query)


def download_traccar(c, stage):
    stage = Path(stage)
    if stage.parent != Path('/var/tmp') or not stage.name.startswith('valryde-traccar.'):
        raise RuntimeError('Unexpected staging path')
    manifest = json.loads((ROOT / 'config/shared/versions.json').read_text())
    asset = manifest['assets']['linux']
    release = json.load(urllib.request.urlopen('https://api.github.com/repos/traccar/traccar/releases/tags/v' + c['traccar']['version'], timeout=30))
    remote = next(a for a in release['assets'] if a['name'] == asset['name'])
    url = 'https://github.com/traccar/traccar/releases/download/v' + c['traccar']['version'] + '/' + asset['name']
    if remote.get('digest') != 'sha256:' + asset['sha256'] or remote['browser_download_url'] != url:
        raise RuntimeError('Official release digest/origin differs from reviewed manifest')
    archive = stage / asset['name']
    run(['curl','--proto','=https','--tlsv1.2','--fail','--location','--silent','--show-error',url,'-o',str(archive)])
    if sha256_file(archive) != asset['sha256']:
        raise RuntimeError('Downloaded package SHA256 mismatch')
    with zipfile.ZipFile(archive) as compressed:
        info = compressed.getinfo('traccar.run')
        if info.file_size > 1024**3:
            raise RuntimeError('Unexpected installer size')
        with (stage / 'traccar.run').open('xb') as output:
            output.write(compressed.read(info))
    evidence(c, 'package', {'officialDigestMatched':True,'version':c['traccar']['version'],'sha256':asset['sha256']})


def configure_traccar(c):
    import pwd
    if Path('/etc/systemd/system/traccar.service').exists():
        raise RuntimeError('Existing Traccar unit; refusing configuration overwrite')
    root = Path(c['linux']['traccarRoot'])
    account = pwd.getpwnam(c['linux']['traccarUser'])
    secret = read_secrets(c)
    original = root / 'conf/traccar.xml'
    shutil.copyfile(original, '/etc/valryde/secrets/traccar-original.xml')
    Path('/etc/valryde/secrets/traccar-original.xml').chmod(0o600)
    original.write_text(render_xml(c, secret['PgServicePassword']))
    os.chown(original, 0, account.pw_gid)
    original.chmod(0o640)
    for name in ['logs','data','override']:
        directory = root / name
        if directory.is_symlink():
            raise RuntimeError('Unexpected writable-directory symlink')
        directory.mkdir(exist_ok=True)
        os.chown(directory, account.pw_uid, account.pw_gid)
        directory.chmod(0o750)
    template = (ROOT / 'platforms/linux/systemd/traccar.service.in').read_text()
    for key, value in [('INITIAL',c['traccar']['heapInitialMiB']),('MAXIMUM',c['traccar']['heapMaximumMiB']),('PROCESSORS',c['traccar']['processors'])]:
        template = template.replace('@'+key+'@',str(value))
    write_new('/etc/systemd/system/traccar.service',template,0o644)


def health_database(c):
    result = sql(c,'SELECT current_database(),current_user,inet_server_addr(),inet_server_port();',admin=False)
    pg = c['postgresql']
    if result != f"{pg['database']}|{pg['role']}|127.0.0.1|{pg['port']}":
        raise RuntimeError('Dedicated database identity/authentication mismatch')
    return {'authentication':'PASS','identity':result}


def wait_api(c):
    for _ in range(c['health']['retries']):
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{c['traccar']['webPort']}/api/server",timeout=c['health']['timeoutSeconds']) as response:
                if json.load(response)['version'] == c['traccar']['version']:
                    return
        except (OSError, ValueError):
            pass
        time.sleep(2)
    raise RuntimeError('Private API did not become ready with the expected version')


def health(c):
    identity(c)
    database = health_database(c)
    tables = int(sql(c,"SELECT count(*) FROM information_schema.tables WHERE table_schema='public';",admin=False))
    if tables < 10:
        raise RuntimeError('Traccar schema unavailable')
    for unit in [c['linux']['postgresqlUnit'],c['linux']['traccarUnit']]:
        run(['systemctl','is-active','--quiet',unit])
    for port in [c['postgresql']['port'],c['traccar']['webPort'],c['simulator']['port']]:
        listeners = run(['ss','-H','-ltn','sport = :'+str(port)]).splitlines()
        if not listeners or any(line.split()[3] != '127.0.0.1:'+str(port) for line in listeners):
            raise RuntimeError('Listener missing or outside approved loopback address')
    wait_api(c)
    result = {'database':database,'publicSchemaTables':tables,'services':'Running','listeners':'loopback-only','authenticatedSocket':'SEPARATE_CHECK_REQUIRED'}
    evidence(c,'health',result)
    return result


def evidence(c, name, result):
    directory = private_directory('/var/lib/valryde/evidence')
    record = {'timestamp':dt.datetime.now(dt.timezone.utc).isoformat(),'environment':c['environment'],**result}
    # Timestamped evidence never replaces the original host's records.
    path = directory / (name+'-'+dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')+'.json')
    write_new(path,json.dumps(record,indent=2))


def backup(c):
    identity(c)
    directory = private_directory(c['backup']['directory'])
    size = int(sql(c,'SELECT pg_database_size(current_database());'))
    if shutil.disk_usage(directory).free < 20*1024**3 + size*2:
        raise RuntimeError('Backup growth plus 20GiB free reserve unavailable')
    path = directory / ('traccar-'+dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')+'.dump')
    if path.exists():
        raise RuntimeError('Backup output exists')
    run(pg_command(c,'pg_dump',c['postgresql']['database'])+['-Fc','-f',str(path)],env=pg_env(c))
    path.chmod(0o600)
    run(['/usr/lib/postgresql/18/bin/pg_restore','--list',str(path)])
    digest = sha256_file(path)
    write_new(str(path)+'.sha256',digest+'\n')
    evidence(c,'backup',{'path':str(path),'bytes':path.stat().st_size,'sha256':digest,'retentionDeletion':False,'offHostCopy':'NOT_CONFIGURED'})
    return {'path':str(path),'sha256':digest,'archiveTOC':'PASS'}


def restore_check(c, archive, target):
    identity(c)
    if not re.fullmatch(r'valryde_restore_[a-z0-9_]{1,30}',target) or target == c['postgresql']['database']:
        raise RuntimeError('Unused valryde_restore_NAME target is required; live restore forbidden')
    archive = Path(archive)
    if archive.is_symlink() or not archive.is_file() or archive.parent != Path(c['backup']['directory']):
        raise RuntimeError('Use a protected dump in the configured backup directory')
    if archive.stat().st_uid != 0 or stat.S_IMODE(archive.stat().st_mode) & 0o077:
        raise RuntimeError('Dump must be root-owned and private')
    expected = Path(str(archive)+'.sha256').read_text().strip()
    if sha256_file(archive) != expected:
        raise RuntimeError('Backup digest mismatch')
    estimate = max(int(sql(c,'SELECT pg_database_size(current_database());'))*3, archive.stat().st_size*20)
    if shutil.disk_usage(c['linux']['dataDirectory']).free < estimate + 20*1024**3:
        raise RuntimeError('Restore growth/WAL estimate plus 20GiB reserve unavailable')
    run(['/usr/lib/postgresql/18/bin/pg_restore','--list',str(archive)])
    if sql(c,f"SELECT count(*) FROM pg_database WHERE datname='{target}';",database='postgres') != '0':
        raise RuntimeError('Restore target already exists; no overwrite/drop allowed')
    role = c['postgresql']['role']
    sql(c,f'CREATE DATABASE {target} OWNER {role} TEMPLATE template0;',database='postgres')
    sql(c,f'REVOKE ALL ON DATABASE {target} FROM PUBLIC;',database='postgres')
    run(pg_command(c,'pg_restore',target)+['--no-owner','--no-privileges','--role='+role,'--single-transaction',str(archive)],env=pg_env(c))
    tables = int(sql(c,"SELECT count(*) FROM information_schema.tables WHERE table_schema='public';",database=target))
    if tables < 10:
        raise RuntimeError('Restored schema incomplete')
    counts = sql(c,'SELECT (SELECT count(*) FROM tc_devices),(SELECT count(*) FROM tc_positions);',database=target)
    result = {'target':target,'tables':tables,'deviceAndPositionCounts':counts,'originalDatabaseOverwritten':False,'targetRetained':True,'snapshotComparison':'COMPARE_WITH_RECORDED_BACKUP_WINDOW_COUNTS'}
    evidence(c,'restore',result)
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('config')
    parser.add_argument('action',choices=['configure-postgresql','bootstrap-database','download-traccar','configure-traccar','identity','health-database','wait-api','health','backup','restore-check'])
    parser.add_argument('arguments',nargs='*')
    args = parser.parse_args()
    try:
        c = load(args.config,provisioning=True)
        if sys.platform != 'linux' or os.geteuid() != 0 or c['platform'] != 'linux':
            raise RuntimeError('Ubuntu root execution required')
        release = dict(line.strip().split('=',1) for line in Path('/etc/os-release').read_text().splitlines() if '=' in line)
        if release.get('ID','').strip('"') != 'ubuntu' or release.get('VERSION_ID','').strip('"') != '24.04' or os.uname().machine != 'x86_64':
            raise RuntimeError('Ubuntu 24.04 x86_64 required')
        actions = {'configure-postgresql':configure_postgresql,'bootstrap-database':bootstrap_database,
                   'download-traccar':download_traccar,'configure-traccar':configure_traccar,
                   'identity':identity,'health-database':health_database,'wait-api':wait_api,
                   'health':health,'backup':backup,'restore-check':restore_check}
        if args.action != 'configure-postgresql':
            identity(c)
        result = actions[args.action](c,*args.arguments)
        print(json.dumps(result or {'action':args.action,'result':'PASS'}))
    except Exception as error:
        # Sanitized error types/status only; never echo full SQL, config or a secret.
        print(json.dumps({'outcome':'FAILED','stage':args.action,'error':str(error) if isinstance(error,RuntimeError) else type(error).__name__}),file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
