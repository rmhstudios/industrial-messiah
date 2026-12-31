#!/usr/bin/env python3
"""dmg.py IN OUT.dmg : packs a raw disk image as macOS does (UDZO): pieces of 256 KB, each deflated for itself, then a list of them, then 512 bytes that say where it is.
A Mac opens it only if those say that it is one volume (kind 2) and the list calls it number 0, and it stumbles over the short form for an empty piece. So every piece is deflated.
Made here because Macs at GitHub are often not to be had, and a release must not wait for one. Whether a real one opens it: `disk` in .github/workflows/build.yml."""
import hashlib, plistlib, struct, sys, zlib
from concurrent.futures import ThreadPoolExecutor
from itertools import islice

SECTOR, PIECE = 512, 512   # bytes, sectors
DEFLATED, END, VOLUME = 0x80000005, 0xFFFFFFFF, 2


def check(crc: int) -> bytes:   # type 2 is a CRC-32, of 32 bits, in a field for 1024
    return struct.pack(">II", 2, 32) + struct.pack(">I", crc) + bytes(124)


def pack(raw: str, to: str) -> None:
    runs, at, sector, crc, sent = [], 0, 0, 0, 0
    with open(raw, "rb") as i, open(to, "wb") as o, ThreadPoolExecutor() as many:   # zlib lets the others work meanwhile
        def pieces():
            while b := i.read(PIECE * SECTOR):
                yield b + bytes(-len(b) % SECTOR)
        p = pieces()
        while batch := list(islice(p, 64)):
            for b, z in zip(batch, many.map(lambda x: zlib.compress(x, 9), batch)):
                crc = zlib.crc32(b, crc); n = len(b) // SECTOR
                runs.append(struct.pack(">IIQQQQ", DEFLATED, 0, sector, n, at, len(z)))
                o.write(z); sent = zlib.crc32(z, sent); at += len(z); sector += n
        runs.append(struct.pack(">IIQQQQ", END, 0, sector, 0, at, 0))
        disk = b"mish" + struct.pack(">IQQQII", 1, 0, sector, 0, PIECE + 8, 0) + bytes(24) + check(crc) + struct.pack(">I", len(runs)) + b"".join(runs)
        name = "whole disk (unknown partition : 0)"
        xml = plistlib.dumps({"resource-fork": {"blkx": [{"Attributes": "0x0050", "CFName": name, "Data": disk, "ID": "0", "Name": name}], "plst": []}})
        o.write(xml)
        o.write(b"koly" + struct.pack(">IIIQQQQQII", 4, 512, 1, 0, 0, at, 0, 0, 0, 1) + hashlib.md5(disk).digest() + check(sent) + struct.pack(">QQ", at, len(xml)) + bytes(120)
                + check(zlib.crc32(struct.pack(">I", crc))) + struct.pack(">IQ", VOLUME, sector) + bytes(12))


if __name__ == "__main__":
    pack(*sys.argv[1:3])
