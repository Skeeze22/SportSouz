#!/usr/bin/env python3
"""Check MVC boundaries and storyboard wiring without running iOS or Firebase."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "ZdravSouz"
errors = []
classes = {}
for path in APP.rglob("*.swift"):
    source = path.read_text()
    if re.search(r"\b(?:DemoBackend|TestBackend|DemoNotifications|TestNotifications)\b|\.testing\(", source):
        errors.append(f"{path.relative_to(ROOT)}: test fixtures must not belong to application sources")
    relative = path.relative_to(APP)
    if relative.parts[0] not in {"Model", "View", "Controller"}:
        errors.append(f"{relative}: Swift sources must belong to Model, View or Controller")
    if "Services" not in relative.parts and relative.as_posix() != "Controller/Application/AppBootstrap.swift":
        for forbidden in ("import Firebase", "UserDefaults", "DatabaseReference", "DataSnapshot", "NSDictionary"):
            if forbidden in source:
                errors.append(f"{path.relative_to(ROOT)}: UI/domain depends on {forbidden}")
    if relative.parts[:2] in {("Model", "Core"), ("Model", "Calendar")} and re.search(r"import (UIKit|Firebase)", source):
        errors.append(f"{path.relative_to(ROOT)}: core must compile independently")
    for name, parent in re.findall(r"\bclass\s+(\w+)\s*:\s*(\w+)", source):
        outlets = set(re.findall(r"@IBOutlet\s+(?:weak\s+)?var\s+(\w+)", source))
        actions = set(re.findall(r"@IBAction\s+func\s+(\w+)", source))
        required = set(re.findall(r"@IBOutlet\s+(?:weak\s+)?var\s+(\w+)\s*:\s*\w+!", source))
        classes[name] = (parent, outlets, actions, required)

def members(name, kind):
    result = set()
    seen = set()
    while name in classes and name not in seen:
        seen.add(name)
        parent, outlets, actions, required = classes[name]
        result |= outlets if kind == "outlet" else (required if kind == "required" else actions)
        name = parent
    return result

root = ET.parse(APP / "Base.lproj/Main.storyboard").getroot()
objects = {node.get("id"): node for node in root.iter() if node.get("id")}
if len(objects) != sum(1 for node in root.iter() if node.get("id")):
    errors.append("Storyboard IDs must be unique")
for scene in root.findall('./scenes/scene'):
    local_ids = {n.get("id") for n in scene.iter() if n.get("id")}
    for action in scene.findall('.//action'):
        if action.get("destination") not in local_ids:
            errors.append(f"Cross-scene action: {action.get('selector')}")
for node in root.iter():
    for attribute in ("destination", "firstItem", "secondItem", "reference"):
        target = node.get(attribute)
        if target is not None and target not in objects:
            errors.append(f"Dangling storyboard {attribute}: {target}")
    name = node.get("customClass")
    if name and not name.startswith("UI") and name not in classes:
        errors.append(f"Unknown custom class: {name}")
    if node.tag == "action":
        target = objects.get(node.get("destination"))
        owner = target.get("customClass") if target is not None else None
        action = node.get("selector", "").split(":")[0]
        if owner in classes and action not in members(owner, "action"):
            errors.append(f"Unknown action {owner}.{action}")
    if node.tag == "segue" and node.get("customClass") == "customSegue":
        errors.append("Legacy window-mutating transition is still in use")
    if node.tag == "segue" and node.get("identifier"):
        if node.get("identifier").isdigit() or node.get("identifier") == "gagaga":
            errors.append("Opaque segue identifier: " + node.get("identifier"))
    if name in classes:
        wired = {outlet.get("property") for outlet in node.findall("./connections/outlet")}
        missing = members(name, "required") - wired
        if missing:
            errors.append(f"Unconnected required outlets {name}: {sorted(missing)}")
        for outlet in node.findall("./connections/outlet"):
            if outlet.get("property") not in members(name, "outlet"):
                errors.append(f"Unknown outlet {name}.{outlet.get('property')}")

expected = {
    "mainScreenViewController": {"enterPhone"},
    "enterTelephoneViewController": {"verifyPhone"},
    "enterCodeViewController": {"completeRegistration"},
    "profileViewController": {"editProfile"},
    "calendarViewController": {"todayTraining", "selectedDayTraining"},
    "TrainingListViewController": {"exerciseInstructions", "trainingDetails"},
    "ProfileFormViewController": set(),
    "RedactProfileViewController": set(),
    "trainingFullViewController": set(),
}
for node in root.iter():
    name = node.get("customClass")
    if name in expected:
        actual = {x.get("identifier") for x in node.findall("./connections/segue") if x.get("identifier")}
        if actual != expected[name]:
            errors.append(f"Unexpected routes for {name}: {actual}")

controllers = {
    node.get("id"): node
    for scene in root.findall("./scenes/scene")
    for node in scene.findall("./objects/*")
    if node.tag in {"viewController", "tabBarController", "navigationController", "tableViewController"}
}
by_identifier = {node.get("storyboardIdentifier"): key for key, node in controllers.items() if node.get("storyboardIdentifier")}
source_text = "\n".join(path.read_text() for path in APP.rglob("*.swift"))
programmatic = set(re.findall(r'installScreen\("([^"]+)"\)', source_text))
programmatic |= set(re.findall(r'instantiateViewController\(withIdentifier:\s*"([^"]+)"', source_text))
pending = [root.get("initialViewController")] + [by_identifier[name] for name in programmatic if name in by_identifier]
reachable = set()
while pending:
    key = pending.pop()
    if key in reachable or key not in controllers:
        continue
    reachable.add(key)
    pending += [node.get("destination") for node in controllers[key].findall(".//segue")]
for key in controllers.keys() - reachable:
    errors.append(f"Unreachable storyboard screen: {controllers[key].get('customClass') or key}")

if errors:
    raise SystemExit("\n".join(errors))
print(f"MVC boundaries and storyboard wiring OK ({len(objects)} objects; inherited outlets/actions checked)")
