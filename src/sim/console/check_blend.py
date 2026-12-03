"""Composite Blend in the simulation: a run with it on against the same run with it off.

    python3 -I src/sim/console/check_blend.py OFF ON [BEFORE]

OFF and ON are two runs of tools/sim.sh, the same in all but --composite-blend, with --every 1.
In every frame both saved, each dot of ON has to be the mean of OFF's dot and the dot to its
left, rounded down, channel by channel, and the first dot of a line the mean of itself and black
(main.sv's blend, Kitrinx's cofi.sv's). The line buffer's own black (the bars beside a narrow
line, the dot after its last) is in OFF as well, so the rule holds over the whole frame.
BEFORE, a run of the commit before the setting on the same card, has to be OFF frame for frame:
with the setting off, nothing changed. The exit is 1 if anything doesn't hold.
"""
import struct
import sys
import zlib
from pathlib import Path


# compare.py's reader (that file runs its comparison when imported)
def load(p):
    d = p.read_bytes()
    i, idat = 8, []
    while i < len(d):
        n, t = struct.unpack('>I4s', d[i:i + 8])
        c = d[i + 8:i + 8 + n]
        i += 12 + n
        if t == b'IHDR':
            w, h, _, ctype = struct.unpack('>IIBB', c[:10])
        elif t == b'IDAT':
            idat.append(c)
    bpp = {2: 3, 6: 4}[ctype]
    raw, stride = zlib.decompress(b''.join(idat)), w * bpp
    rows, prev = [], bytearray(stride)
    for y in range(h):
        at = y * (stride + 1)
        f, row = raw[at], bytearray(raw[at + 1:at + 1 + stride])
        if f == 1:
            for x in range(bpp, stride):
                row[x] = (row[x] + row[x - bpp]) & 255
        elif f == 2:
            for x in range(stride):
                row[x] = (row[x] + prev[x]) & 255
        elif f == 3:
            for x in range(stride):
                row[x] = (row[x] + ((row[x - bpp] if x >= bpp else 0) + prev[x]) // 2) & 255
        elif f == 4:
            for x in range(stride):
                a, b, c = row[x - bpp] if x >= bpp else 0, prev[x], prev[x - bpp] if x >= bpp else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                row[x] = (row[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(row))
        prev = row
    return w, h, bpp, rows


def frames(d):
    return {l.split()[0]: l.split()[1:3] for l in open(Path(d) / 'frames.txt')}


def main():
    off, on = Path(sys.argv[1]), Path(sys.argv[2])
    before = Path(sys.argv[3]) if len(sys.argv) > 3 else None
    bad = []

    f_off, f_on = frames(off), frames(on)
    if f_off.keys() != f_on.keys():
        bad.append('the two runs have different frames')
    if any(f_off[n][0] != f_on[n][0] for n in f_off if n in f_on):
        bad.append('a frame of a different size with the blend on')

    if before:
        f_before = frames(before)
        same = sum(f_before.get(n) == f_off[n] for n in f_off)
        print(f'Off against the commit before: {same} of {len(f_off)} frames the same')
        if same != len(f_off) or f_before.keys() != f_off.keys():
            bad.append('the setting off changes the picture')

    checked = changed = wrong = 0
    sizes = set()
    for p in sorted(off.glob('f_*.png')):
        q = on / p.name
        if not q.exists():
            bad.append(f'{p.name} is not in {on}')
            continue
        w, h, bpp, rows_off = load(p)
        w2, h2, bpp2, rows_on = load(q)
        if (w, h, bpp) != (w2, h2, bpp2):
            bad.append(f'{p.name}: {w}x{h} off, {w2}x{h2} on')
            continue
        sizes.add(f'{w}x{h}')
        for y in range(h):
            a, b = rows_off[y], rows_on[y]
            for x in range(w):
                for c in range(3):
                    now = a[x * bpp + c]
                    last = a[(x - 1) * bpp + c] if x else 0
                    want = (now + last) >> 1
                    if b[x * bpp + c] != want:
                        wrong += 1
                        if wrong <= 5:
                            print(f'  {p.name} line {y} dot {x}: {b[x * bpp:x * bpp + 3].hex()}, wanted the mean of '
                                  f'{a[(x - 1) * bpp:x * bpp].hex() if x else "000000"} and {a[x * bpp:x * bpp + 3].hex()}')
                        break
                else:
                    checked += 1
                    changed += b[x * bpp:x * bpp + 3] != a[x * bpp:x * bpp + 3]
        if wrong:
            break
    print(f'{len(list(off.glob("f_*.png")))} frames ({", ".join(sorted(sizes))}): {checked} dots as the blend says, '
          f'{changed} of them changed by it, {wrong} not')
    if wrong or not checked or not changed:
        bad.append('the blend')
    print('Composite Blend: ' + ('FAILED: ' + '; '.join(bad) if bad else 'all good'))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
