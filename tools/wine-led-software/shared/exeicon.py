"""Extract the first icon group from a Windows PE file into a .ico file.
Usage: exeicon.py <file.exe> <out.ico>"""
import struct, sys

data = open(sys.argv[1], "rb").read()
pe = struct.unpack_from("<I", data, 0x3C)[0]
assert data[pe:pe + 4] == b"PE\0\0"
nsec = struct.unpack_from("<H", data, pe + 6)[0]
optsize = struct.unpack_from("<H", data, pe + 20)[0]
opt = pe + 24
magic = struct.unpack_from("<H", data, opt)[0]
ddir = opt + (96 if magic == 0x10B else 112)
rsrc_rva = struct.unpack_from("<I", data, ddir + 2 * 8)[0]
secs = []
for i in range(nsec):
    s = opt + optsize + i * 40
    vsize, va, rawsize, rawptr = struct.unpack_from("<IIII", data, s + 8)
    secs.append((va, max(vsize, rawsize), rawptr))

def off(rva):
    for va, size, raw in secs:
        if va <= rva < va + size:
            return rva - va + raw
    raise ValueError(hex(rva))

base = off(rsrc_rva)

def entries(dir_off):
    named, ids = struct.unpack_from("<HH", data, dir_off + 12)
    for i in range(named + ids):
        name, target = struct.unpack_from("<II", data, dir_off + 16 + i * 8)
        yield name, target

def first_leaf(target):
    while target & 0x80000000:
        target = next(entries(base + (target & 0x7FFFFFFF)))[1]
    rva, size = struct.unpack_from("<II", data, base + target)
    return data[off(rva):off(rva) + size]

types = {name: t for name, t in entries(base)}
icons = {name: first_leaf(t) for name, t in entries(base + (types[3] & 0x7FFFFFFF))}
group = first_leaf(next(entries(base + (types[14] & 0x7FFFFFFF)))[1])
count = struct.unpack_from("<HHH", group, 0)[2]
dirents, blobs, offset = [], [], 6 + 16 * count
for i in range(count):
    w, h, cc, r, planes, bpp, size, iid = struct.unpack_from("<BBBBHHIH", group, 6 + i * 14)
    blob = icons[iid]
    dirents.append(struct.pack("<BBBBHHII", w, h, cc, r, planes, bpp, len(blob), offset))
    blobs.append(blob)
    offset += len(blob)
with open(sys.argv[2], "wb") as f:
    f.write(struct.pack("<HHH", 0, 1, count) + b"".join(dirents) + b"".join(blobs))
print("icons:", count)
