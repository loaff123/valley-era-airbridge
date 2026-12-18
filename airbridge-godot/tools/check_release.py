"""Inspect the Windows export without executing it or extracting the PCK."""
import hashlib
import json
import mmap
import re
import struct
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
EXE = PROJECT.parent / "Play-Airbridge-Godot" / "AirbridgeGodot.exe"
REPORT = PROJECT.parent / "qa/airbridge-godot/m4_pack_check.json"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def pe_info(data):
    pe, = struct.unpack_from("<I", data, 60)
    sig, arch, count, opt, magic = struct.unpack_from("<4sHH12xH2xH", data, pe)
    require(data[:2] == b"MZ" and sig == b"PE\0\0" and arch == 0x8664
            and magic == 0x20B, "Expected a Windows AMD64 PE32+ export")
    sections = {}
    for i in range(count):
        name, _, rva, size, ptr = struct.unpack_from("<8s4I", data, pe + 24 + opt + 40*i)
        sections[name.rstrip(b"\0")] = (rva, ptr, size)
    require(b"pck" in sections, "Missing PE pck section")
    rva, ptr, _ = sections[b".rsrc"]

    def children(offset):
        named, ids = struct.unpack_from("<HH", data, ptr + offset + 12)
        for i in range(named + ids):
            yield struct.unpack_from("<II", data, ptr + offset + 16 + 8*i)

    # RT_GROUP_ICON -> resource ID -> language -> grouped icon directory.
    icons = []
    for kind, group in children(0):
        if kind != 14:
            continue
        for _, ident in children(group & 0x7FFFFFFF):
            for _, entry in children(ident & 0x7FFFFFFF):
                location, = struct.unpack_from("<I", data, ptr + entry)
                base = ptr + location - rva
                n, = struct.unpack_from("<H", data, base + 4)
                icons.extend(data[base + 6 + 14*i] or 256 for i in range(n))
    return {"architecture": "AMD64", "pe_format": "PE32+", "icon_widths": sorted(set(icons))}


def inspect(data, result):
    result.update(pe_info(data))
    length, end = struct.unpack_from("<Q4s", data, len(data) - 12)
    start = len(data) - 12 - length
    require(end == b"GDPC" and start > 0 and data[start:start+4] == end, "Missing embedded PCK")
    version, major, minor, patch, flags, base, directory = struct.unpack_from("<5IQQ", data, start + 4)
    result.update(pck_offset=start, pck_bytes=length, format=version, flags=flags,
                  godot=f"{major}.{minor}.{patch}")
    require((major, minor, patch) == (4, 7, 2) and version >= 3, "Unexpected pack version")
    require(not flags & 1, "Encrypted directory")
    pos = start + directory
    count, = struct.unpack_from("<I", data, pos)
    pos += 4
    files = {}
    for _ in range(count):
        size, = struct.unpack_from("<I", data, pos)
        pos += 4
        name = data[pos:pos+size].rstrip(b"\0").decode().removeprefix("res://")
        pos += size
        offset, length, digest, _ = struct.unpack_from("<QQ16sI", data, pos)
        pos += 36
        offset += base + (start if flags & 2 else 0)
        require(start <= offset <= offset + length <= start + directory, f"Bounds error: {name}")
        actual = hashlib.md5(data[offset:offset+length], usedforsecurity=False).digest()
        require(actual == digest, f"Entry digest mismatch: {name}")
        files[name] = (offset, length)
    require(len(files) == count, "Duplicate names")
    banned = {"tests", "tools", "docs", "saves", "qa"}
    result["verified_entries"] = count
    result["excluded_found"] = sorted(k for k in files if banned.intersection(k.lower().split("/")[:-1]))
    result["asset_counts"] = {}
    missing = []
    for ext, expected in (("glb", 28), ("wav", 16), ("ttf", 2), ("png", 47), ("svg", 1),
                          ("gdshader", 5), ("gdshaderinc", 1)):
        found = 0
        for src in (PROJECT / "assets").rglob("*." + ext):
            key = src.relative_to(PROJECT).as_posix()
            if key in files and files[key][1]:
                found += 1
                continue
            # Confirm each source mapping resolves to non-empty imported data in this PCK.
            offset, length = files.get(key + ".import", files.get(key + ".remap", (0, 0)))
            paths = re.findall(rb'^path[^=]*="res://([^"]+)"', data[offset:offset+length], re.M)
            if paths and all(files.get(p.decode(), (0, 0))[1] for p in paths):
                found += 1
            else:
                missing.append(key)
        result["asset_counts"][ext] = found
        if found != expected:
            missing.append(f"{ext}: expected {expected}, found {found}")
    result["missing"] = missing
    require("project.binary" in files and result["icon_widths"] and not missing
            and not result["excluded_found"], "Invalid distribution contents")


if __name__ == "__main__":
    report = {"ok": False, "exe": EXE.name}
    try:
        with EXE.open("rb") as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as binary:
            report.update(bytes=len(binary), sha256=hashlib.sha256(binary).hexdigest())
            inspect(binary, report)
        report["ok"] = True
    except (OSError, ValueError, KeyError, IndexError, struct.error) as error:
        report["error"] = str(error)
    REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(json.dumps(report, ensure_ascii=False))
    raise SystemExit(0 if report["ok"] else 1)
