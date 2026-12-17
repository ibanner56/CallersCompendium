#!/usr/bin/env python3
"""Check and flatten store screenshots, with no third-party packages.

    python3 tools/store-screenshots/png_rgb.py info FILE...     # size, colour type, lowest alpha
    python3 tools/store-screenshots/png_rgb.py flatten FILE...  # rewrite RGBA as RGB, in place

App Store Connect refuses screenshots with an alpha channel, and both
simulator and emulator captures are RGBA. `flatten` drops the channel and
refuses (AssertionError, file untouched) any image with a pixel whose alpha
is below 255, since dropping it would change how that pixel looks. Handles
8-bit, non-interlaced RGB and RGBA PNGs, which is what `simctl io screenshot`
and `adb exec-out screencap -p` write; anything else fails the assertion on
the header.
"""
import struct
import sys
import zlib

SIGNATURE = b'\x89PNG\r\n\x1a\n'


def read(path):
    data = open(path, 'rb').read()
    assert data[:8] == SIGNATURE, path + ' is not a PNG'
    i, idat, meta = 8, b'', None
    while i < len(data):
        n, = struct.unpack('>I', data[i:i + 4])
        kind, body = data[i + 4:i + 8], data[i + 8:i + 8 + n]
        i += 12 + n
        if kind == b'IHDR':
            meta = struct.unpack('>IIBBBBB', body)
        elif kind == b'IDAT':
            idat += body
    w, h, depth, colour, _, _, interlace = meta
    assert depth == 8 and interlace == 0 and colour in (2, 6), '%s: unsupported PNG %r' % (path, meta)
    bpp = 3 if colour == 2 else 4
    raw, stride = zlib.decompress(idat), w * bpp
    rows, prev, p = [], bytearray(stride), 0
    for _ in range(h):
        f, line = raw[p], bytearray(raw[p + 1:p + 1 + stride])
        p += 1 + stride
        for x in range(stride):
            a = line[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line
    return w, h, colour, bpp, rows


def write_rgb(path, w, h, bpp, rows):
    out = bytearray()
    for r in rows:
        out.append(0)
        out += r if bpp == 3 else b''.join(r[x * 4:x * 4 + 3] for x in range(w))

    def chunk(kind, body):
        return struct.pack('>I', len(body)) + kind + body + struct.pack('>I', zlib.crc32(kind + body) & 0xffffffff)

    with open(path, 'wb') as f:
        f.write(SIGNATURE + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(bytes(out), 9)) + chunk(b'IEND', b''))


def min_alpha(bpp, rows):
    return min(min(r[3::4]) for r in rows) if bpp == 4 else 255


def main(argv):
    if len(argv) < 3 or argv[1] not in ('info', 'flatten'):
        print(__doc__)
        return 2
    for path in argv[2:]:
        w, h, colour, bpp, rows = read(path)
        if argv[1] == 'info':
            print(path, w, h, 'RGBA' if bpp == 4 else 'RGB', 'minalpha=%d' % min_alpha(bpp, rows))
        else:
            assert min_alpha(bpp, rows) == 255, path + ' has transparency; not flattened'
            write_rgb(path, w, h, bpp, rows)
            print('flattened', path)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
