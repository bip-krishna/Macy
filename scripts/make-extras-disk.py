"""Pack Macy's offline extras into an HFS floppy for the optional Mac OS 8 guest.

Requires machfs==1.3. Run with Python 3 from any directory.
The disk contains original Macy content. The emulator supplies guest applications.
"""
from pathlib import Path
from struct import pack_into, unpack_from

import machfs


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "docs" / "extras"
DISK = ROOT / "docs" / "assets" / "Macy-Extras.dsk"
TIMESTAMP = 3880224000
FILES = {
    "home.htm": (b"TEXT", b"MOSS"),
    "guest.htm": (b"TEXT", b"MOSS"),
    "meadow.htm": (b"TEXT", b"MOSS"),
    "postcard.htm": (b"TEXT", b"MOSS"),
    "macy.gif": (b"GIFf", b"MOSS"),
}
NOTE = """Macy Extras
============

Use Netscape's File > Open File (or Open Page) and pick home.htm
on this disk. Everything on the homepage works inside the Mac.

Try Calculator and Stickies in the Apple menu. Open this note
in SimpleText. Explore the guestbook or follow the paw prints
on the homepage to see where I've been napping.

See you in the meadow,
Macy
"""


LETTER = """August 10, 1997

Dear future Macy,

Today I heard my first modem. It sounded like a cat singing
through a very small door.

I have 319 kilobytes and a spot by the windmill. I think that
is enough. If the people in your time have bigger disks,
remind them to leave room for something they love.

Your friend in 1997,
Macy

P.S. Click the tiny postage stamp at the bottom of home.htm.
"""


def text_document(text):
    return b"TEXT", b"ttxt", text.replace("\n", "\r").encode("ascii")


def build():
    volume = machfs.Volume()
    volume.name = "Macy Extras"
    volume.crdate = volume.mddate = TIMESTAMP

    entries = {}
    for name, codes in FILES.items():
        content = (SOURCE / name).read_bytes()
        if name.endswith(".htm"):
            content.decode("ascii")
            content = content.replace(b"\n", b"\r")
        entries[name] = (*codes, content)

    entries["A note from Macy"] = text_document(NOTE)
    entries["Outbox", "A letter from 1997"] = text_document(LETTER)
    for name, (kind, creator, content) in entries.items():
        file = machfs.File()
        file.type, file.creator, file.data = kind, creator, content
        file.crdate = file.mddate = TIMESTAMP
        if isinstance(name, tuple):
            folder, filename = name
            if folder not in volume:
                directory = machfs.Folder()
                directory.crdate = directory.mddate = TIMESTAMP
                volume[folder] = directory
            volume[folder][filename] = file
        else:
            volume[name] = file

    data = bytearray(volume.write(size=400 * 1024, bootable=False, desktopdb=False))
    # Finder opens the root folder (CNID 2) when the guest mounts the disk.
    for block in (1024, len(data) - 1024):
        assert data[block:block + 2] == b"BD"
        assert data[block + 92:block + 124] == bytes(32)
        pack_into(">I", data, block + 100, 2)

    verified = machfs.Volume()
    verified.read(bytes(data))
    assert unpack_from(">28p", data, 1060) == (b"Macy Extras",)
    assert set(verified) == {name for name in entries if isinstance(name, str)} | {"Outbox"}
    assert list(verified["Outbox"]) == ["A letter from 1997"]
    for name, entry in entries.items():
        file = verified[name[0]][name[1]] if isinstance(name, tuple) else verified[name]
        assert (file.type, file.creator, bytes(file.data)) == entry
    assert unpack_from(">I", data, 1124) == (2,)
    assert data[1024:1536] == data[-1024:-512]
    DISK.write_bytes(data)
    print(f"{DISK.name} verified with {len(entries)} files")


if __name__ == "__main__":
    build()
