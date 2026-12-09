#!/usr/bin/env python3
"""Validate the UI migration's resources and localization without running Firebase."""
from pathlib import Path
import json
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'ZdravSouz'
removed = {'button orange', 'white button', 'yellow button back', 'white button back', 'white bacground', 'prim', 'back', 'next', 'Back bar', 'info', 'refresher'}
errors = []
for path in APP.rglob('*.storyboard'):
    tree = ET.parse(path).getroot()
    ids = {node.get('id') for node in tree.iter() if node.get('id')}
    for node in tree.iter():
        if node.get('image') in removed or (node.tag == 'image' and node.get('name') in removed):
            errors.append(f'{path.name}: replaced image {node.get("image") or node.get("name")}')
        for attr in ['firstItem', 'secondItem', 'destination']:
            if node.get(attr) and node.get(attr) not in ids:
                errors.append(f'{path.name}: dangling {attr} {node.get(attr)}')
        if node.tag == 'textField' and node.get('placeholder', '') != node.get('placeholder', '').strip():
            errors.append(f'{path.name}: padded placeholder {node.get("id")}')
        if node.tag == 'tableView' and node.get('allowsSelection') == 'NO':
            errors.append(f'{path.name}: calendar rows cannot be opened')
        if node.tag == 'barButtonItem' and not any(node.get(key) for key in ['title', 'image', 'systemItem']):
            errors.append(f'{path.name}: empty navigation button {node.get("id")}')
        if node.get('customClass') == 'PrimaryButton':
            state = node.find('./state[@key="normal"]')
            if state is None or not state.get('title') or state.get('image'):
                errors.append(f'PrimaryButton {node.get("id")} needs a real title')
for name in removed:
    if (APP / 'Assets.xcassets' / (name + '.imageset')).exists():
        errors.append(f'Unremoved decoration asset: {name}')
catalog = (APP / 'ru-RU.lproj/Localizable.strings').read_text()
keys = {json.loads(m[0]) for m in re.finditer(r'"(?:[^"\\]|\\.)*"(?=\s*=)', catalog)}
for path in APP.rglob('*.swift'):
    source = path.read_text()
    for name in removed:
        if re.search(r'UIImage\(named:\s*"' + re.escape(name) + '"', source):
            errors.append(f'{path.name}: replaced image {name}')
    for line in source.splitlines():
        if line.lstrip().startswith('//'):
            continue
        for match in re.finditer(r'"(?:[^"\\]|\\.)*"', line):
            text = match[0][1:-1]
            if re.search('[А-Яа-яЁё]', text) and '\\(' not in text and text not in keys:
                errors.append(f'{path.name}: missing Russian source key {text}')
if errors:
    raise SystemExit('\n'.join(errors))
print(f'UI resources and localization OK (11 replaced image sets; {len(keys)} source keys)')
