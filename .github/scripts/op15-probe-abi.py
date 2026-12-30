#!/usr/bin/env python3
"""Offline AArch64 module CRC comparison to the exact built kernel."""
import hashlib
import json
import struct
import sys
from pathlib import Path

p = Path(sys.argv[1])
symvers_files = [Path(path) for path in sys.argv[2:]]
assert symvers_files, "at least the exact kernel Module.symvers is required"
data = p.read_bytes()
assert data[:7] == b"\x7fELF\x02\x01\x01"
assert struct.unpack_from("<HH", data, 16) == (1, 183), "not ARM64 REL ELF"
header = struct.unpack_from("<16sHHIQQQIHHHHHH", data)
offset, entry_size, count, names_idx = header[6], header[11], header[12], header[13]
assert entry_size == 64 and 0 < count and names_idx < count
sections = [struct.unpack_from("<IIQQQQIIQQ", data, offset + i * entry_size) for i in range(count)]
assert all(s[4] + s[5] <= len(data) for s in sections if s[1] != 8)

def raw(i):
    s = sections[i]
    return data[s[4]:s[4] + s[5]]

def string_at(buf, at=0):
    return buf[at:].split(b"\0", 1)[0].decode("utf-8")

index = {string_at(raw(names_idx), s[0]): i for i, s in enumerate(sections)}

def section(name):
    return raw(index[name]) if name in index else b""

info = dict(x.decode().split("=", 1) for x in section(".modinfo").split(b"\0") if b"=" in x)
imports = {}

def add(name, crc):
    assert name not in imports or imports[name] == crc, name
    imports[name] = crc

basic = section("__versions")
assert len(basic) % 64 == 0
for i in range(0, len(basic), 64):
    name = string_at(basic[i + 8:i + 64])
    if name:
        add(name, struct.unpack_from("<Q", basic, i)[0] & 0xffffffff)

crcs = section("__version_ext_crcs")
names = section("__version_ext_names")
if crcs or names:
    names = names.rstrip(b"\0").split(b"\0")
    assert len(crcs) == 4 * len(names)
    for i, name in enumerate(names):
        add(name.decode(), struct.unpack_from("<I", crcs, 4 * i)[0])

candidate = {}
for symvers_file in symvers_files:
    for line in symvers_file.read_text().splitlines():
        crc, name, provider, *_ = line.split()
        assert name not in candidate, f"ambiguous export: {name} in {symvers_file}"
        candidate[name] = (int(crc, 16), provider)

refs = []
for name, crc in sorted(imports.items()):
    match = candidate.get(name)
    refs.append({
        "name": name,
        "module_crc": f"0x{crc:08x}",
        "kernel_crc": f"0x{match[0]:08x}" if match else None,
        "provider": match[1] if match else None,
        "status": "match" if match and match[0] == crc else "mismatch" if match else "missing",
    })

# Report unversioned strong undefined symbols separately. The build itself uses
# normal modpost; we do not suppress diagnostics or bypass version checking.
undef = set()
for i, s in enumerate(sections):
    if s[1] != 2:
        continue
    assert s[9] == 24
    strings = raw(s[6])
    for off in range(0, len(raw(i)), 24):
        name, binding, _, ndx, _, _ = struct.unpack_from("<IBBHQQ", raw(i), off)
        if ndx == 0 and binding >> 4 == 1:
            undef.add(string_at(strings, name))
unversioned = sorted(undef - imports.keys())
vermagic = info.get("vermagic", "")
ok = (
    vermagic.startswith("6.18.32-")
    and "modversions" in vermagic.split()
    and "module_layout" in imports
    and all(r["status"] == "match" for r in refs)
    and not unversioned
)
print(json.dumps({
    "file": p.name,
    "sha256": hashlib.sha256(data).hexdigest(),
    "vermagic": vermagic,
    "depends": info.get("depends", ""),
    "versioned_imports": len(imports),
    "symbol_tables": [str(f) for f in symvers_files],
    "unversioned_strong": unversioned,
    "all_candidate_crc_checks_pass": ok,
    "refs": refs,
    "limitation": "Offline static check only; no runtime, device or firmware compatibility claim.",
}, indent=2))
sys.exit(0 if ok else 1)
