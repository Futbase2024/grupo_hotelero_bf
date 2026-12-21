"""Lee versionName y versionCode del AndroidManifest.xml de un AAB.

En el AAB el manifiesto va en formato protobuf (XmlNode de aapt2), que aapt2
no sabe volcar fuera de un APK. Este lector recorre el protobuf sin esquema y
busca los atributos XmlAttribute (name = campo 2, value = campo 3).

Uso: python3 aab_manifest_version.py base/manifest/AndroidManifest.xml
Salida: "<versionName> <versionCode>"
"""
import sys


def _varint(buf, i):
    result = shift = 0
    while True:
        byte = buf[i]
        i += 1
        result |= (byte & 0x7F) << shift
        shift += 7
        if byte < 0x80:
            return result, i


def _fields(buf):
    i, out = 0, []
    while i < len(buf):
        key, i = _varint(buf, i)
        number, wire = key >> 3, key & 7
        if number == 0:
            raise ValueError
        if wire == 0:
            value, i = _varint(buf, i)
        elif wire == 1:
            value, i = buf[i:i + 8], i + 8
        elif wire == 5:
            value, i = buf[i:i + 4], i + 4
        elif wire == 2:
            length, i = _varint(buf, i)
            value, i = buf[i:i + length], i + length
            if i > len(buf):
                raise ValueError
        else:
            raise ValueError
        out.append((number, wire, value))
    return out


def _walk(buf, found, depth=0):
    if depth > 40:
        return
    try:
        fields = _fields(buf)
    except (ValueError, IndexError):
        return
    strings = {}
    for number, wire, value in fields:
        if wire == 2:
            strings.setdefault(number, value)
    try:
        name = strings.get(2, b'').decode()
        value = strings.get(3, b'').decode()
        if name in ('versionName', 'versionCode') and value:
            found.setdefault(name, value)
    except UnicodeDecodeError:
        pass
    for _, wire, value in fields:
        if wire == 2 and value:
            _walk(value, found, depth + 1)


def main():
    with open(sys.argv[1], 'rb') as handle:
        found = {}
        _walk(handle.read(), found)
    print(found.get('versionName', ''), found.get('versionCode', ''))


if __name__ == '__main__':
    main()
