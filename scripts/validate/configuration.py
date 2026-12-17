"""Offline configuration validation. No network, secret reads or runtime mutations.

The schema deliberately uses only the explicitly implemented JSON Schema keywords.
Unknown keywords fail the validator's self-check, rather than being silently ignored.
"""
import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
KEYWORDS = {'$schema', '$id', 'title', 'type', 'const', 'enum', 'properties',
            'additionalProperties', 'required', 'items', 'minimum', 'maximum',
            'minLength', 'pattern', 'minItems', 'maxItems'}


def validate_node(value, rule, path='$'):
    if set(rule) - KEYWORDS:
        raise ValueError('Unsupported schema keyword at ' + path)
    kinds = {'object': lambda x: isinstance(x, dict), 'array': lambda x: isinstance(x, list),
             'string': lambda x: isinstance(x, str), 'integer': lambda x: type(x) is int,
             'boolean': lambda x: type(x) is bool, 'null': lambda x: x is None}
    types = rule.get('type', [])
    if isinstance(types, str):
        types = [types]
    if types and not any(kinds[t](value) for t in types):
        raise ValueError('Invalid type at ' + path)
    if 'const' in rule and (value != rule['const'] or type(value) is not type(rule['const'])):
        raise ValueError('Unexpected fixed value at ' + path)
    if 'enum' in rule and value not in rule['enum']:
        raise ValueError('Unexpected choice at ' + path)
    if isinstance(value, dict):
        properties = rule.get('properties', {})
        if set(rule.get('required', [])) - set(value):
            raise ValueError('Missing configuration fields at ' + path)
        if rule.get('additionalProperties') is False and set(value) - set(properties):
            raise ValueError('Unknown fields (possibly secrets) at ' + path)
        for key in value:
            if key in properties:
                validate_node(value[key], properties[key], path + '.' + key)
    if isinstance(value, list):
        if len(value) < rule.get('minItems', 0) or len(value) > rule.get('maxItems', float('inf')):
            raise ValueError('Invalid array size at ' + path)
        for item in value:
            validate_node(item, rule['items'], path + '[]')
    if isinstance(value, str):
        if len(value) < rule.get('minLength', 0) or ('pattern' in rule and not re.fullmatch(rule['pattern'], value)):
            raise ValueError('Invalid string at ' + path)
    if type(value) is int and not rule.get('minimum', -float('inf')) <= value <= rule.get('maximum', float('inf')):
        raise ValueError('Numeric limit at ' + path)


def load(path, provisioning=False):
    config = json.loads(Path(path).read_text(encoding='utf-8-sig'))
    validate_node(config, json.loads((ROOT / 'config/shared/deployment.schema.json').read_text()))
    pg, tc, sim = config['postgresql'], config['traccar'], config['simulator']
    if len({pg['port'], tc['webPort'], sim['port']}) != 3:
        raise ValueError('Listener ports must be distinct')
    if len({pg['database'], pg['role'], pg['adminRole']}) != 3:
        raise ValueError('Database, service and administrator names must be distinct')
    if pg['poolSize'] > pg['roleConnectionLimit'] or pg['roleConnectionLimit'] >= pg['maxConnections']:
        raise ValueError('Database connection budgets conflict')
    if tc['heapInitialMiB'] > tc['heapMaximumMiB']:
        raise ValueError('Initial heap exceeds maximum')
    if (config['platform'] == 'windows') != (config['osProfile'] == 'windows-11-x64'):
        raise ValueError('Platform and OS profile disagree')
    if config['platform'] == 'linux':
        expected = {'runtimeRoot':'/var/lib/valryde', 'traccarRoot':'/opt/traccar',
                    'dataDirectory':'/var/lib/postgresql/18/valryde',
                    'configurationDirectory':'/etc/postgresql/18/valryde',
                    'postgresqlUnit':'postgresql@18-valryde.service', 'traccarUnit':'traccar.service',
                    'postgresqlUser':'postgres', 'traccarUser':'valryde_traccar',
                    'secretFile':'/etc/valryde/secrets/development.json'}
        if config['linux'] != expected or pg['cluster'] != 'valryde':
            raise ValueError('Linux adapter v1 requires reviewed standard paths/units/identities')
        if config['backup']['directory'] != '/var/backups/valryde':
            raise ValueError('Linux backup output must use protected /var/backups/valryde')
    if provisioning and (not config['deploymentEnabled'] or config['purpose'] != 'development'):
        raise ValueError('Production template is non-executable; separate production review required')
    if provisioning and not sim['enabled']:
        raise ValueError('Adapter v1 requires the local development simulator profile')
    if provisioning and config['platform'] == 'windows':
        baseline = json.loads((ROOT / 'config/windows/development.example.json').read_text())
        for key in baseline:
            if key != 'environment' and baseline[key] != config[key]:
                raise ValueError('Windows compatibility adapter requires the verified baseline: ' + key)
    return config


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('config')
    parser.add_argument('--provisioning', action='store_true')
    parser.add_argument('--get')
    args = parser.parse_args()
    try:
        result = load(args.config, args.provisioning)
        if args.get:
            for key in args.get.split('.'):
                result = result[key]
            print(json.dumps(result) if isinstance(result, (dict, list, bool)) or result is None else result)
        else:
            print('CONFIGURATION_VALID')
    except (ValueError, KeyError, OSError) as error:
        parser.exit(1, 'Configuration rejected: ' + str(error) + '\n')
