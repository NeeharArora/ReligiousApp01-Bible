#!/usr/bin/env python3
"""Prints the id of an iPhone simulator with the newest iOS that begins with the given number.

A second word asks for another iPhone than the plain one: newest_iphone.py 26 "Pro Max"
"""
import json
import re
import subprocess
import sys

kind = "".join(f" {word}" for word in sys.argv[2:])

found = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
phones = [
    ([int(x) for x in version[1].split("-")], phone["udid"])
    for runtime, list_ in found.items()
    if (version := re.search(r"iOS-([\d-]+)$", runtime)) and version[1].split("-")[0] == sys.argv[1]
    for phone in list_
    if re.fullmatch(r"iPhone \d+" + kind, phone["name"])
]
if not phones:
    sys.exit(f"No iPhone with iOS {sys.argv[1]} here")
print(max(phones)[1])
