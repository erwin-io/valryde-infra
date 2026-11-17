"""Read-only version discovery from PGDG Ubuntu noble amd64 metadata.

This HTTPS index is discovery, not package signature verification. Actual installs
must use apt's signed repository metadata and the reviewed signing key.
"""
import lzma
import urllib.request
if __name__ == '__main__':
    url='https://apt.postgresql.org/pub/repos/apt/dists/noble-pgdg/main/binary-amd64/Packages.xz'
    with urllib.request.urlopen(url,timeout=30) as response:
        text=lzma.decompress(response.read()).decode()
    for paragraph in text.split('\n\n'):
        fields=dict(line.split(': ',1) for line in paragraph.splitlines() if ': ' in line and not line.startswith(' '))
        if fields.get('Package')=='postgresql-18':
            print(fields.get('Version'))
