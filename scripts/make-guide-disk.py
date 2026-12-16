"""Regenerate the website’s optional Mac OS 8 guide after a release.

Install machfs==1.3 and update the text below. Run this script, commit the
resulting disk, then pin its commit in docs/reader.js before publishing the site.
"""
import hashlib
import pathlib
import struct

import machfs

guide = """Macy 1.0.0  •  Read Me

Install Macy on your Mac

This disk contains the guide only. Macy needs an Apple silicon Mac running macOS 14 or later.

1. On your Mac, download Macy from https://krizn.me/Macy/ and open the DMG.
2. Drag Macy into Applications, then eject the disk image.
3. In Applications, double-click Macy. Open Pets to pick a companion.

If macOS can’t verify Macy

This build is ad hoc signed. Apple hasn’t notarized it yet. Continue only if you trust the official release and have verified your copy is unchanged.

Stop if macOS says Macy is damaged, contains malware or will harm your Mac.

1. After trying to open Macy, dismiss the verification alert with Done or Cancel.
2. From the Apple menu, open System Settings, then Privacy & Security. Scroll down to Security.
3. Look for Macy. Choose Open Anyway and confirm with Open. If Open appears first, choose it and then Open Anyway. Authenticate on your Mac if prompted.

The option lasts about an hour after a blocked launch. If it’s missing, try opening Macy again. Work or school administrators may restrict this option.

Official release and SHA-256 checksum
https://github.com/bip-krishna/Macy/releases/tag/v1.0.0

Apple’s guide to app warnings
https://support.apple.com/en-us/102445
"""
volume = machfs.Volume()
volume.name = "Macy Guide"
doc = machfs.File()
doc.type, doc.creator = b'TEXT', b'ttxt'
doc.data = guide.replace('\n', '\r').encode('mac_roman')
# Use a fixed Mac-epoch timestamp for reproducible images.
volume.crdate = volume.mddate = doc.crdate = doc.mddate = 3880224000
name = 'Read Me'
volume[name] = doc
data = bytearray(volume.write(size=400*1024, bootable=False, desktopdb=False))
# The third Finder Info word selects the first folder to open on mount.
# Set the root CNID (2) in the primary and alternate master directory blocks.
for mdb in (1024, len(data)-1024):
    assert data[mdb:mdb+2] == b'BD'
    assert data[mdb+92:mdb+124] == bytes(32)
    struct.pack_into('>I', data, mdb+92+8, 2)
path = pathlib.Path(__file__).resolve().parents[1] / 'docs/assets/Macy-Guide.dsk'
path.write_bytes(data)
readback = path.read_bytes()
v = machfs.Volume()
v.read(readback)
assert list(v) == [name]
assert (v[name].type, v[name].creator) == (b'TEXT', b'ttxt')
assert bytes(v[name].data).decode('mac_roman').replace('\r', '\n') == guide
assert not v[name].rsrc and readback[:1024] == bytes(1024)
assert readback[1024:1536] == readback[-1024:-512]
assert struct.unpack_from('>8I', readback, 1024+92) == (0,0,2,0,0,0,0,0)
print(path.resolve(), len(readback), hashlib.sha256(readback).hexdigest())
print(name, v[name].type, v[name].creator, len(v[name].data), 'bytes verified')
