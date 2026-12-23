#!/usr/bin/env python3
"""XML integrity of the place file plus a comparison of every class and property with the official Roblox API dump."""
import json, os, sys, urllib.request
import xml.etree.ElementTree as ET

PLACE = sys.argv[1] if len(sys.argv) > 1 else "Steal_A_Goober.rbxlx"
DUMP = "/tmp/tools/api-dump.json"
URL = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/API-Dump.json"
if not os.path.exists(DUMP):
    os.makedirs(os.path.dirname(DUMP), exist_ok=True)
    urllib.request.urlretrieve(URL, DUMP)

root = ET.parse(PLACE).getroot()
assert root.tag == "roblox" and root.get("version") == "4", "not a Roblox XML place"
items = list(root.iter("Item"))
refs = [i.get("referent") for i in items]
assert len(refs) == len(set(refs)), "duplicate referents"
known = set(refs)
links = [r for r in root.iter("Ref") if (r.text or "null") != "null"]
assert all(r.text in known for r in links), "broken Ref"

classes = {c["Name"]: c for c in json.load(open(DUMP))["Classes"]}
def properties(name):
    found = {}
    while name in classes:
        for m in classes[name]["Members"]:
            if m["MemberType"] == "Property":
                found.setdefault(m["Name"], m)
        name = classes[name]["Superclass"]
    return found

cache, unknown, unloadable = {}, {}, {}
for item in items:
    cls = item.get("class")
    assert cls in classes, "unknown class " + cls
    props = cache.setdefault(cls, properties(cls))
    for p in item.find("Properties"):
        n = p.get("name")
        if n not in props:
            unknown.setdefault(n, set()).add(cls)
        elif not props[n]["Serialization"]["CanLoad"]:
            unloadable.setdefault(n, set()).add(cls)
print(f"XML OK: {len(items)} instances, {len(links)} references, {len(cache)} classes, all classes exist in the API dump")
print("Serialized names that are not public API (checked by hand):", {k: sorted(v)[:3] for k, v in sorted(unknown.items())})
assert not unloadable, f"the engine ignores these properties: {unloadable}"
expected = {"AttributesSerialize", "Color3uint8", "NeedsPivotMigration", "Part0Internal", "Part1Internal", "shape", "size"}
assert set(unknown) <= expected, f"unexpected property names: {set(unknown) - expected}"
