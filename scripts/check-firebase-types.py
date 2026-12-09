#!/usr/bin/env python3
"""Type-check the real adapter using the archived SDK headers, without linking Pods or contacting Firebase."""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
with tempfile.TemporaryDirectory(prefix="ZdravSouz-Firebase-") as temporary:
    base = Path(temporary)
    for name in ["FirebaseCore", "FirebaseAuth", "FirebaseDatabase", "FirebaseStorage", "FirebaseMessaging"]:
        framework = base / (name + ".framework")
        headers = framework / "Headers"
        modules = framework / "Modules"
        headers.mkdir(parents=True)
        modules.mkdir()
        for header in (ROOT / "Pods" / name).rglob("*.h"):
            if "Public" in header.parts and not (headers / header.name).exists():
                (headers / header.name).symlink_to(header)
        support = ROOT / "Pods/Target Support Files" / name
        for header in support.glob("*-umbrella.h"):
            (headers / header.name).symlink_to(header)
        (modules / "module.modulemap").write_text((support / (name + ".modulemap")).read_text())
    sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
    command = ["xcrun", "swiftc", "-typecheck", "-module-name", "ZdravSouz", "-swift-version", "5",
               "-sdk", sdk, "-target", "arm64-apple-ios15.0-simulator", "-module-cache-path", str(base / "cache"),
               "-F", str(base), "-I", str(ROOT / "Pods/Firebase/CoreOnly/Sources")]
    command += [str(path) for path in (ROOT / "ZdravSouz").rglob("*.swift")]
    subprocess.run(command, check=True)
print("Firebase adapter types OK against the archived public SDK headers (no linking/runtime test)")
