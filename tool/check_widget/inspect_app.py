#!/usr/bin/env python3
"""Looks inside a built app for everything the iPhone needs to list its widget.

Usage: inspect_app.py Runner.app [--signed]. With --signed, also checks what the
App Store signature allows. Prints no team id and no certificate.
"""
import json
import pathlib
import plistlib
import subprocess
import sys

app = pathlib.Path(sys.argv[1])
signed = "--signed" in sys.argv
part = app / "PlugIns/VerseWidgetExtension.appex"
problems = []


def check(good, text):
    print("ok     " if good else "PROBLEM", text)
    if not good:
        problems.append(text)


def run(*command):
    return subprocess.run(command, capture_output=True).stdout


def entitlements(bundle):
    data = run("codesign", "-d", "--entitlements", "-", "--xml", str(bundle))
    return plistlib.loads(data) if data.strip() else {}


def number(version):
    return tuple(int(x) for x in str(version).split("."))


for file in sorted(x for x in part.rglob("*") if x.is_file()):
    print(f"  {file.stat().st_size:>8} {file.relative_to(part)}")
main = plistlib.loads((app / "Info.plist").read_bytes())
info = plistlib.loads((part / "Info.plist").read_bytes())
print(json.dumps(info, indent=1, sort_keys=True, default=str))

bundle, group = main["CFBundleIdentifier"], "group." + main["CFBundleIdentifier"]
point = info.get("NSExtension", {})
check(point.get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension", "extension point")
check("NSExtensionPrincipalClass" not in point and "NSExtensionMainStoryboard" not in point, "no other start point")
check(info["CFBundleIdentifier"].startswith(bundle + "."), "id begins with the app's id")
check(info["CFBundlePackageType"] == "XPC!", "package type")
for key in ("CFBundleVersion", "CFBundleShortVersionString"):
    check(info[key] and info[key] == main[key], f"{key} {info[key]} is the app's")
check(number(info["MinimumOSVersion"]) <= number(main["MinimumOSVersion"]), f"iOS {info['MinimumOSVersion']} or later")
check(info["UIDeviceFamily"] == main["UIDeviceFamily"], "same devices as the app")

binary = part / info["CFBundleExecutable"]
print(run("vtool", "-show-build", str(binary)).decode())
print(run("otool", "-L", str(binary)).decode())
check("arm64" in run("lipo", "-archs", str(binary)).decode(), "runs on an iPhone")
check("WidgetKit" in run("otool", "-L", str(binary)).decode(), "uses WidgetKit")

metadata = part / "Metadata.appintents/extract.actionsdata"
check(metadata.exists(), "choices for Edit Widget are described")
if metadata.exists():
    data = json.loads(metadata.read_text())
    intent = data["actions"].get("VerseWidgetIntent", {})
    names = [x["name"] for x in intent.get("parameters", [])]
    check(sorted(names) == ["bible", "color", "interval", "topic"], f"choices {names}")
check((part / "verses.json").exists(), "verses")
check((part / "whole.jsonl").exists(), "verses of the whole Bible")

if signed:
    for item in (app, part):
        have = entitlements(item)
        full = have.get("application-identifier", "")
        id = plistlib.loads((item / "Info.plist").read_bytes())["CFBundleIdentifier"]
        print(item.name, sorted(have))
        check(full.partition(".")[2] == id and len(full) > len(id) + 1, f"{item.name}: application-identifier")
        check(have.get("com.apple.security.application-groups") == [group], f"{item.name}: shared group")
        check(not have.get("get-task-allow"), f"{item.name}: not a test signature")
        profile = item / "embedded.mobileprovision"
        check(profile.exists(), f"{item.name}: profile inside")
        if profile.exists():
            allowed = plistlib.loads(run("security", "cms", "-D", "-i", str(profile)))
            rights = allowed["Entitlements"]
            check(rights.get("application-identifier") == full, f"{item.name}: profile is for this id")
            check(group in rights.get("com.apple.security.application-groups", []), f"{item.name}: profile allows the group")
            check("ProvisionedDevices" not in allowed, f"{item.name}: profile is for the store")
            print("  profile until", allowed["ExpirationDate"])
        teams = run("sh", "-c", 'codesign -dv "$1" 2>&1 | grep -c "TeamIdentifier=not set"', "-", str(item))
        check(teams.strip() == b"0", f"{item.name}: signed by a team")
    same = {entitlements(x).get("application-identifier", "").split(".")[0] for x in (app, part)}
    check(len(same) == 1, "app and widget are from one team")

if problems:
    print("::error::The widget would not work: " + "; ".join(problems))
sys.exit(bool(problems))
