"""Isolated local synthetic Traccar verification; never prints credentials/cookies."""
import argparse
import base64
import ctypes
import datetime as dt
import hashlib
import http.cookiejar
import json
import os
from pathlib import Path
import socket
import struct
import time
import urllib.error
import urllib.parse
import urllib.request

WORKSPACE = Path(__file__).resolve().parents[2]
CONFIG = None
SECRET_PATH = None
BASE = 'http://127.0.0.1:8082'
REPORT = {'timestamp': dt.datetime.now(dt.timezone.utc).isoformat(), 'mode': 'DEVELOPMENT',
          'physicalGps': 'PHYSICAL_GPS_PENDING', 'checks': {}}


def secret_store(fields=None):
    def decode_selected(raw):
        values = json.loads(raw)
        return {key: values[key] for key in fields} if fields else values
    if os.name != 'nt':
        import stat
        path = Path(SECRET_PATH)
        meta = path.stat()
        if not path.is_absolute() or meta.st_uid != 0 or stat.S_IMODE(meta.st_mode) & 0o077 or path.is_symlink():
            raise RuntimeError('LINUX_SECRET_FILE_MUST_BE_ROOT_OWNED_0600')
        return decode_selected(path.read_text())
    from ctypes import wintypes
    class Blob(ctypes.Structure):
        _fields_ = [('size', wintypes.DWORD), ('data', ctypes.POINTER(ctypes.c_ubyte))]
    encrypted = (Path(SECRET_PATH) if SECRET_PATH else Path(os.environ['ProgramData']) / 'VALRYDE/secrets/development.dpapi').read_bytes()
    buffer = ctypes.create_string_buffer(encrypted)
    source = Blob(len(encrypted), ctypes.cast(buffer, ctypes.POINTER(ctypes.c_ubyte)))
    target = Blob()
    if not ctypes.windll.crypt32.CryptUnprotectData(ctypes.byref(source), None, None, None, None, 0, ctypes.byref(target)):
        raise RuntimeError('DPAPI_PRIVATE_STORE_UNAVAILABLE')
    try:
        return decode_selected(ctypes.string_at(target.data, target.size).decode('utf-8'))
    finally:
        ctypes.windll.kernel32.LocalFree.argtypes = [ctypes.c_void_p]
        ctypes.windll.kernel32.LocalFree(ctypes.cast(target.data, ctypes.c_void_p))


class Client:
    def __init__(self):
        self.cookies = http.cookiejar.CookieJar()
        self.http = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.cookies))

    def call(self, method, path, body=None, form=False):
        REPORT['lastRequest'] = method + ' ' + path.split('?')[0]
        headers = {'Accept': 'application/json'}
        data = None
        if body is not None:
            headers['Content-Type'] = 'application/x-www-form-urlencoded' if form else 'application/json'
            data = (urllib.parse.urlencode(body) if form else json.dumps(body)).encode()
        request = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
        with self.http.open(request, timeout=15) as response:
            raw = response.read()
            return json.loads(raw) if raw else None

    def login(self, email, password):
        user = self.call('POST', '/api/session', {'email': email, 'password': password}, form=True)
        if not any(cookie.name == 'JSESSIONID' for cookie in self.cookies):
            raise RuntimeError('SESSION_COOKIE_NOT_OBSERVED')
        return user

    def cookie_header(self):
        return '; '.join(cookie.name + '=' + cookie.value for cookie in self.cookies)


class PrivateSocket:
    def __init__(self, client):
        endpoint = urllib.parse.urlsplit(BASE)
        self.connection = socket.create_connection((endpoint.hostname, endpoint.port), timeout=8)
        key = base64.b64encode(os.urandom(16)).decode()
        request = ('GET /api/socket HTTP/1.1\r\nHost: ' + endpoint.netloc + '\r\nUpgrade: websocket\r\n'
                   'Connection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: ' + key +
                   '\r\nCookie: ' + client.cookie_header() + '\r\n\r\n')
        self.connection.sendall(request.encode())
        self.buffer = b''
        while b'\r\n\r\n' not in self.buffer:
            chunk = self.connection.recv(4096)
            if not chunk:
                raise RuntimeError('WEBSOCKET_CLOSED_DURING_HANDSHAKE')
            self.buffer += chunk
            if len(self.buffer) > 32768:
                raise RuntimeError('WEBSOCKET_HEADER_INVALID')
        header, self.buffer = self.buffer.split(b'\r\n\r\n', 1)
        accept = base64.b64encode(hashlib.sha1((key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest()).decode()
        if b' 101 ' not in header.split(b'\r\n')[0] or accept.lower().encode() not in header.lower():
            raise RuntimeError('AUTHENTICATED_WEBSOCKET_HANDSHAKE_FAILED')

    def exact(self, count):
        while len(self.buffer) < count:
            data = self.connection.recv(max(4096, count - len(self.buffer)))
            if not data:
                raise RuntimeError('WEBSOCKET_CLOSED')
            self.buffer += data
        result, self.buffer = self.buffer[:count], self.buffer[count:]
        return result

    def send_control(self, opcode, body=b''):
        mask = os.urandom(4)
        self.connection.sendall(bytes([0x80 | opcode, 0x80 | len(body)]) + mask +
                                bytes(value ^ mask[i % 4] for i, value in enumerate(body)))

    def message(self):
        message = b''
        while True:
            first, second = self.exact(2)
            length = second & 127
            if length == 126:
                length = struct.unpack('!H', self.exact(2))[0]
            elif length == 127:
                length = struct.unpack('!Q', self.exact(8))[0]
            if length > 8 * 1024 * 1024:
                raise RuntimeError('WEBSOCKET_FRAME_TOO_LARGE')
            mask = self.exact(4) if second & 128 else None
            body = self.exact(length)
            if mask:
                body = bytes(value ^ mask[i % 4] for i, value in enumerate(body))
            opcode = first & 15
            if opcode == 9:
                self.send_control(10, body)
                continue
            if opcode == 8:
                raise RuntimeError('WEBSOCKET_SERVER_CLOSE')
            message += body
            if first & 128:
                return json.loads(message.decode())

    def close(self):
        try:
            self.send_control(8)
        finally:
            self.connection.close()


def query(values):
    return urllib.parse.urlencode(values)


def connectivity_only(credentials):
    """Read existing fixtures only; the sole POST creates an ephemeral session."""
    client = Client()
    logged_in = False
    try:
        user = client.login(credentials['TraccarServiceEmail'], credentials['TraccarServicePassword'])
        logged_in = True
        flags = {key: bool(user.get(key)) for key in
                 ('administrator', 'readonly', 'deviceReadonly', 'limitCommands')}
        if flags != dict(administrator=False, readonly=True, deviceReadonly=True, limitCommands=True):
            raise RuntimeError('SERVICE_ACCOUNT_NOT_RESTRICTED')
        version = client.call('GET', '/api/server')['version']
        if version != '6.16.0':
            raise RuntimeError('UNEXPECTED_TRACCAR_VERSION')
        devices = client.call('GET', '/api/devices')
        if len(devices) != 2 or {d['uniqueId'] for d in devices} != {'VALRYDE-SIM-0001', 'VALRYDE-SIM-0002'}:
            raise RuntimeError('EXPECTED_SYNTHETIC_ONLY_FLEET_NOT_OBSERVED')
        positions = client.call('GET', '/api/positions')
        device_ids = {d['id'] for d in devices}
        if not positions or any(p['deviceId'] not in device_ids for p in positions):
            raise RuntimeError('LATEST_POSITION_SCOPE_MISMATCH')
        counts = []
        for device in devices:
            # Bound reads to one hour around its existing latest fix, without new telemetry.
            latest = next((p for p in positions if p['deviceId'] == device['id']), None)
            if latest is None:
                raise RuntimeError('LATEST_POSITION_MISSING')
            fix = dt.datetime.fromisoformat(latest['fixTime'].replace('Z', '+00:00'))
            window = query({'deviceId': device['id'], 'from': (fix-dt.timedelta(hours=1)).isoformat(),
                            'to': (fix+dt.timedelta(seconds=1)).isoformat()})
            history = client.call('GET', '/api/positions?' + window)
            events = client.call('GET', '/api/reports/events?' + window)
            counts.append({'deviceId': device['id'], 'historyRows': len(history), 'eventRows': len(events)})
        for unused in range(2):
            ws = PrivateSocket(client)
            ws.close()
        return {'version': version, 'flags': flags, 'devices': len(devices),
                'latestPositions': len(positions), 'historyAndEvents': counts,
                'authenticatedSocketHandshakes': 2, 'telemetryWrites': False,
                'freshPushAndKeepalive': 'NOT_TESTED'}
    finally:
        if logged_in:
            client.call('DELETE', '/api/session')


def main(phase):
    secrets = secret_store()
    admin = Client()
    version = admin.call('GET', '/api/server')['version']
    if version != '6.16.0':
        raise RuntimeError('UNEXPECTED_TRACCAR_VERSION')
    REPORT['version'] = version
    if phase == 'baseline':
        try:
            admin.login(secrets['TraccarAdminEmail'], secrets['TraccarAdminPassword'])
        except urllib.error.HTTPError as error:
            if error.code not in (400, 401):
                raise
            admin.call('POST', '/api/users', {'name': 'VALRYDE Local Development Admin',
                       'email': secrets['TraccarAdminEmail'], 'password': secrets['TraccarAdminPassword']})
    admin_user = admin.login(secrets['TraccarAdminEmail'], secrets['TraccarAdminPassword'])
    if not admin_user.get('administrator'):
        raise RuntimeError('FRESH_DEVELOPMENT_ADMIN_NOT_PRIVILEGED')
    devices = admin.call('GET', '/api/devices')
    if CONFIG and any(not d['uniqueId'].startswith('VALRYDE-SIM-') for d in devices):
        raise RuntimeError('SYNTHETIC_TEST_REQUIRES_ISOLATED_DEVELOPMENT_FLEET')
    fixtures = []
    for number in (1, 2):
        unique_id = 'VALRYDE-SIM-%04d' % number
        device = next((d for d in devices if d['uniqueId'] == unique_id), None)
        if device is None:
            if phase != 'baseline':
                raise RuntimeError('DEVICE_METADATA_NOT_PERSISTED')
            device = admin.call('POST', '/api/devices', {'name': 'SIMULATED DEVELOPMENT %d' % number,
                                 'uniqueId': unique_id, 'category': 'bus', 'attributes': {'valrydeSynthetic': True}})
        fixtures.append(device)
    users = admin.call('GET', '/api/users')
    service_user = next((u for u in users if u.get('email') == secrets['TraccarServiceEmail']), None)
    if service_user is None:
        if phase != 'baseline':
            raise RuntimeError('SERVICE_USER_NOT_PERSISTED')
        service_user = admin.call('POST', '/api/users', {'name': 'VALRYDE Development Bridge Read Only',
                                  'email': secrets['TraccarServiceEmail'], 'password': secrets['TraccarServicePassword'],
                                  'administrator': False, 'readonly': True, 'deviceReadonly': True,
                                  'limitCommands': True})
    if phase == 'baseline':
        for device in fixtures:
            admin.call('POST', '/api/permissions', {'userId': service_user['id'], 'deviceId': device['id']})
    service = Client()
    own_user = service.login(secrets['TraccarServiceEmail'], secrets['TraccarServicePassword'])
    if own_user.get('administrator') or not own_user.get('readonly'):
        raise RuntimeError('SERVICE_ACCOUNT_NOT_RESTRICTED')
    REPORT['checks']['sessionAndCookie'] = 'PASS'
    reconnect = PrivateSocket(service)
    reconnect.close()
    reconnect = PrivateSocket(service)
    reconnect.close()
    REPORT['checks']['basicSocketReconnect'] = 'PASS: two new authenticated handshakes'
    REPORT['checks']['restrictedFleetNegativeCase'] = 'NOT_TESTED: no unlinked fleet fixture'
    try:
        Client().call('GET', '/api/devices')
        raise RuntimeError('UNAUTHENTICATED_DEVICE_ACCESS_NOT_DENIED')
    except urllib.error.HTTPError as error:
        if error.code not in (401, 403):
            raise
        REPORT['checks']['unauthenticatedRESTDenied'] = error.code
    try:
        service.call('POST', '/api/devices', {'name': 'FORBIDDEN SYNTHETIC AUTH CHECK',
                     'uniqueId': 'VALRYDE-SIM-FORBIDDEN'})
        raise RuntimeError('READONLY_DEVICE_WRITE_NOT_DENIED')
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors='replace').lower()
        explicit_security_denial = 'permission' in detail and 'securityexception' in detail
        if error.code not in (401, 403) and not (error.code == 400 and explicit_security_denial):
            raise
        REPORT['checks']['readonlyDeviceWriteDenied'] = {
            'httpStatus': error.code, 'explicitPermissionSecurityException': explicit_security_denial}
    REPORT['checks']['serviceAccountFlags'] = {'administrator': False, 'readonly': True,
                                             'deviceReadonly': own_user.get('deviceReadonly'),
                                             'limitCommands': own_user.get('limitCommands')}
    visible = service.call('GET', '/api/devices')
    if not all(any(d['id'] == fixture['id'] for d in visible) for fixture in fixtures):
        raise RuntimeError('DEVICE_PERMISSION_NOT_VERIFIED')
    REPORT['checks']['devices'] = {'result': 'PASS', 'syntheticDeviceIds': [d['id'] for d in fixtures],
                                   'syntheticUniqueIds': [d['uniqueId'] for d in fixtures]}
    before = service.call('GET', '/api/positions')
    before_ids = {p['deviceId']: p['id'] for p in before}
    REPORT['checks']['positionIdsBeforeRun'] = before_ids
    if phase != 'baseline' and len(before) < 2:
        raise RuntimeError('LATEST_POSITION_NOT_PERSISTED_AFTER_RESTART')
    ws = PrivateSocket(service)
    REPORT['checks']['authenticatedSocketHandshake'] = 'PASS: HTTP 101 + valid accept header'
    targets = {}
    try:
        for step in (0, 1):
            for number, device in enumerate(fixtures):
                lat = 10.3157 + number * .0005 + step * .0001
                lon = 123.8854 + number * .0005 + step * .0001
                values = {'id': device['uniqueId'], 'lat': lat, 'lon': lon, 'timestamp': int(time.time()),
                          'speed': 0 if step == 0 else 10, 'bearing': 90, 'hdop': 1}
                with urllib.request.urlopen(('http://127.0.0.1:' + str(CONFIG['simulator']['port'] if CONFIG else 5055) + '/?') + query(values), timeout=8) as response:
                    if response.status != 200:
                        raise RuntimeError('OSMAND_HTTP_NOT_ACCEPTED')
                targets[device['id']] = lat
            time.sleep(1.2)
        observed = set()
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline and len(observed) < len(fixtures):
            try:
                message = ws.message()
            except socket.timeout:
                continue
            for position in message.get('positions', []):
                device_id = position.get('deviceId')
                if (device_id in targets and position['id'] > before_ids.get(device_id, 0)
                        and abs(position['latitude'] - targets[device_id]) < 0.000001):
                    observed.add(device_id)
        if len(observed) != 2:
            raise RuntimeError('SYNTHETIC_SOCKET_POSITION_NOT_OBSERVED')
        REPORT['checks']['socketPositionPush'] = {'result': 'PASS', 'syntheticDevicesObserved': len(observed)}
    finally:
        ws.close()
    for attempt in range(30):
        positions = service.call('GET', '/api/positions')
        fresh_latest = [p for p in positions if p['deviceId'] in targets
                        and p['id'] > before_ids.get(p['deviceId'], 0) and p['valid']
                        and abs(p['latitude']-targets[p['deviceId']]) < 0.000001]
        if len(fresh_latest) == 2:
            break
        time.sleep(.5)
    else:
        raise RuntimeError('FRESH_VALID_LATEST_POSITION_NOT_OBSERVED')
    REPORT['checks']['latestPositions'] = {'result': 'PASS', 'positionIds': [p['id'] for p in positions],
                                         'validSyntheticPositions': sum(bool(p['valid']) for p in positions)}
    now = dt.datetime.now(dt.timezone.utc)
    window = {'from': (now-dt.timedelta(hours=1)).isoformat(), 'to': (now+dt.timedelta(minutes=2)).isoformat()}
    history_counts = {}
    event_counts = {}
    for device in fixtures:
        parameters = dict(window, deviceId=device['id'])
        history = service.call('GET', '/api/positions?' + query(parameters))
        events = service.call('GET', '/api/reports/events?' + query(parameters))
        fresh_history = [p for p in history if p['id'] > before_ids.get(device['id'], 0)]
        if (len(fresh_history) < 2 or not any(p['speed'] == 0 for p in fresh_history)
                or not any(p['speed'] > 0 for p in fresh_history)):
            raise RuntimeError('STATIONARY_MOVING_HISTORY_NOT_OBSERVED')
        history_counts[str(device['id'])] = {'total': len(history), 'freshThisRun': len(fresh_history)}
        event_counts[str(device['id'])] = len(events)
    REPORT['checks']['history'] = {'result': 'PASS', 'counts': history_counts}
    REPORT['checks']['eventsJSON'] = {'result': 'PASS', 'counts': event_counts}
    REPORT['checks']['restartPersistence'] = 'CONTROLLER_ATTESTATION_REQUIRED' if phase == 'after-restart' else 'NOT_TESTED'
    REPORT['outcome'] = 'SIMULATOR_VERIFIED' if phase == 'baseline' else 'RESTART_SIMULATOR_VERIFIED'


def run_cli():
    global CONFIG, SECRET_PATH, BASE
    parser = argparse.ArgumentParser()
    parser.add_argument('--phase', choices=['baseline', 'after-restart'], default='baseline')
    parser.add_argument('--config')
    parser.add_argument('--secret-file')
    parser.add_argument('--report')
    parser.add_argument('--allow-synthetic-writes', action='store_true')
    parser.add_argument('--connectivity-only', action='store_true')
    args = parser.parse_args()
    if args.config:
        from configuration import load
        CONFIG = load(args.config, provisioning=True)
        BASE = 'http://127.0.0.1:' + str(CONFIG['traccar']['webPort'])
        SECRET_PATH = CONFIG[CONFIG['platform']]['secretFile']
        if not args.report:
            parser.error('--report outside the repository is required for configured runs')
        report_path = Path(args.report).resolve()
        if report_path == WORKSPACE or WORKSPACE in report_path.parents:
            parser.error('New machine reports must be outside the source repository')
    else:
        if args.report:
            report_path = Path(args.report).resolve()
        elif args.connectivity_only:
            parser.error('--report is required for read-only connectivity evidence; preserve historical simulator reports')
        else:
            report_path = WORKSPACE / 'docs/deployment' / ('TRACCAR_SIMULATOR_%s.json' % args.phase.replace('-', '_'))
    if args.connectivity_only and report_path.exists():
        parser.error('Read-only connectivity report already exists; choose a new evidence path')
    if args.secret_file:
        SECRET_PATH = args.secret_file
    if not args.connectivity_only and not args.allow_synthetic_writes:
        parser.error('Synthetic validation writes fixtures/positions; pass --allow-synthetic-writes explicitly')
    REPORT['phase'] = 'readonly' if args.connectivity_only else args.phase
    try:
        if args.connectivity_only:
            credentials = secret_store(('TraccarServiceEmail', 'TraccarServicePassword'))
            REPORT['checks']['readOnlyConnectivity'] = connectivity_only({key: credentials[key] for key in
                ('TraccarServiceEmail', 'TraccarServicePassword')})
            REPORT['outcome'] = 'CONNECTIVITY_VERIFIED'
        else:
            main(args.phase)
    except urllib.error.HTTPError as error:
        REPORT['outcome'] = 'FAIL'
        REPORT['error'] = {'type': 'HTTPError', 'status': error.code}
    except Exception as error:
        REPORT['outcome'] = 'FAIL'
        REPORT['error'] = {'type': type(error).__name__, 'code': str(error) if isinstance(error, RuntimeError) else 'DETAILS_WITHHELD'}
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(REPORT, indent=2), encoding='utf-8')
    print(json.dumps(REPORT, indent=2))
    return 1 if REPORT['outcome'] == 'FAIL' else 0


if __name__ == '__main__':
    raise SystemExit(run_cli())
